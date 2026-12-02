import Foundation
import CryptoKit
import Security

// MARK: - Chiffrement de Bout en Bout Cenelis PrivateRTE pour Viple ChatMe (`cenelis.privaterte.v1`) — Zéro Clé Cenelis

public struct ChatMePrivateRteRegisterResponse: Codable, Sendable {
    public struct ClaimedPreKey: Codable, Sendable {
        public let key_id: String
        public let public_key_x963: String
        public let private_scalar_d: String
    }

    public let ok: Bool
    public let keyId: String?
    public let canUsePrivateRte: Bool?
    public let claimedPreKeys: [ClaimedPreKey]?
}

public struct ChatMePrivateRteKeysResponse: Codable, Sendable {
    public struct RecipientKey: Codable, Sendable {
        public let key_id: String
        public let owner_email: String
        public let public_key_x963: String
    }

    public let ok: Bool
    public let keys: [RecipientKey]?
    public let error: String?
}

@MainActor
public final class ChatMePrivateRteCrypto {
    public static let shared = ChatMePrivateRteCrypto()

    private let keyringKey = "cenelis.chatme.privaterte.keyring.v1"
    private var registeredUserId: Int? = nil
    private var decryptedCache: [String: String] = [:]

    private struct StoredKeyring: Codable {
        var primaryPrivateRawBase64: String
        var primaryPublicX963Base64: String
        var primaryKeyId: String?
        var keysByKeyId: [String: String]
    }

    private init() {}

    private func loadOrCreateKeyring() -> StoredKeyring {
        if let data = UserDefaults.standard.data(forKey: keyringKey),
           let decoded = try? JSONDecoder().decode(StoredKeyring.self, from: data) {
            return decoded
        }
        let priv = P256.KeyAgreement.PrivateKey()
        let created = StoredKeyring(
            primaryPrivateRawBase64: priv.rawRepresentation.base64EncodedString(),
            primaryPublicX963Base64: priv.publicKey.x963Representation.base64EncodedString(),
            primaryKeyId: nil,
            keysByKeyId: [:]
        )
        saveKeyring(created)
        return created
    }

    private func saveKeyring(_ kr: StoredKeyring) {
        if let data = try? JSONEncoder().encode(kr) {
            UserDefaults.standard.set(data, forKey: keyringKey)
        }
    }

    public func ensureDeviceKeyRegistered(userId: Int) async {
        guard userId > 0 else { return }
        var kr = loadOrCreateKeyring()
        if registeredUserId == userId, let kid = kr.primaryKeyId, kr.keysByKeyId[kid] != nil {
            return
        }

        do {
            let res: ChatMePrivateRteRegisterResponse = try await ChatMeAPIClient.shared.postJSON("/privaterte/keys", body: [
                "deviceId": ChatMeDeviceIdentity.resolvedDeviceId(),
                "publicKeyX963": kr.primaryPublicX963Base64
            ])
            if res.ok, let kid = res.keyId {
                kr.primaryKeyId = kid
                kr.keysByKeyId[kid] = kr.primaryPrivateRawBase64
                if let claimed = res.claimedPreKeys {
                    for pk in claimed {
                        if let dData = Data(base64Encoded: pk.private_scalar_d), dData.count == 32 {
                            kr.keysByKeyId[pk.key_id] = pk.private_scalar_d
                        }
                    }
                }
                saveKeyring(kr)
                registeredUserId = userId
            }
        } catch {}
    }

    public func sealChatMessage(
        userId: Int,
        senderEmail: String,
        conversationId: Int,
        plainText: String
    ) async throws -> [String: Any] {
        await ensureDeviceKeyRegistered(userId: userId)

        let res: ChatMePrivateRteKeysResponse = try await ChatMeAPIClient.shared.getJSON("/privaterte/recipient-keys", queryItems: [
            URLQueryItem(name: "conversationId", value: "\(conversationId)")
        ])
        guard res.ok, let rcptKeys = res.keys, !rcptKeys.isEmpty else {
            throw NSError(domain: "ChatMePrivateRTE", code: 403, userInfo: [
                NSLocalizedDescriptionKey: res.error ?? "Impossible de récupérer les clés publiques Cenelis PrivateRTE."
            ])
        }

        let prteId = "prte-cm-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        let dekKey = SymmetricKey(size: .bits256)
        let dekData = dekKey.withUnsafeBytes { Data($0) }
        var saltBytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, saltBytes.count, &saltBytes)
        let hkdfSalt = Data(saltBytes)

        let ephPriv = P256.KeyAgreement.PrivateKey()
        let ephPubX963B64 = ephPriv.publicKey.x963Representation.base64EncodedString()

        var wrappedKeys: [[String: Any]] = []
        for rk in rcptKeys {
            guard let pubData = Data(base64Encoded: rk.public_key_x963) else { continue }
            let rcptPub = try P256.KeyAgreement.PublicKey(x963Representation: pubData)
            let sharedSecret = try ephPriv.sharedSecretFromKeyAgreement(with: rcptPub)
            let wrapKey = sharedSecret.hkdfDerivedSymmetricKey(
                using: SHA256.self,
                salt: hkdfSalt,
                sharedInfo: Data("Cenelis.PrivateRTE.v1.Wrap|\(rk.key_id)".utf8),
                outputByteCount: 32
            )
            let wrapAad = Data("Cenelis.PrivateRTE.v1.WrapAAD|\(prteId)|\(rk.key_id)".utf8)
            let sealedDek = try AES.GCM.seal(dekData, using: wrapKey, authenticating: wrapAad)
            wrappedKeys.append([
                "key_id": rk.key_id,
                "wrap_iv": Data(sealedDek.nonce).base64EncodedString(),
                "wrapped_dek": sealedDek.ciphertext.base64EncodedString(),
                "wrap_tag": sealedDek.tag.base64EncodedString()
            ])
        }

        let subjAad = Data("Cenelis.PrivateRTE.v1.Part|\(prteId)|subject".utf8)
        let subjSealed = try AES.GCM.seal(
            Self.padPadme512(Data("ChatMe #\(conversationId)".utf8)),
            using: dekKey,
            authenticating: subjAad
        )

        let bodyAad = Data("Cenelis.PrivateRTE.v1.Part|\(prteId)|body".utf8)
        let bodySealed = try AES.GCM.seal(
            Self.padPadme512(Data(plainText.utf8)),
            using: dekKey,
            authenticating: bodyAad
        )

        let bodyIvData = Data(bodySealed.nonce)
        let keyCommitment = Self.computeKeyCommitment(
            dek: dekKey,
            iv: bodyIvData,
            aad: bodyAad,
            ciphertext: bodySealed.ciphertext,
            tag: bodySealed.tag
        )

        return [
            "version": "cenelis.privaterte.v1",
            "prte_id": prteId,
            "sender": senderEmail.lowercased(),
            "recipient": "chatme-conv-\(conversationId)@viplenetwork.com",
            "timestamp_unix": Int64(Date().timeIntervalSince1970),
            "ephemeral_p256_pub": ephPubX963B64,
            "hkdf_salt": hkdfSalt.base64EncodedString(),
            "pad_scheme": "PADME-512-v3",
            "key_commitment": keyCommitment,
            "ratchet_session_id": "",
            "ratchet_msg_index": 0,
            "prev_container_hash": "GENESIS",
            "wrapped_keys": wrappedKeys,
            "encrypted_subject": [
                "part_id": "subject",
                "content_type": "text/plain; charset=utf-8",
                "iv": Data(subjSealed.nonce).base64EncodedString(),
                "ciphertext": subjSealed.ciphertext.base64EncodedString(),
                "auth_tag": subjSealed.tag.base64EncodedString()
            ],
            "encrypted_body": [
                "part_id": "body",
                "content_type": "text/plain; charset=utf-8",
                "iv": bodyIvData.base64EncodedString(),
                "ciphertext": bodySealed.ciphertext.base64EncodedString(),
                "auth_tag": bodySealed.tag.base64EncodedString()
            ],
            "attachments": []
        ]
    }

    public func hydrateMessage(_ msg: inout ChatMeMessage) {
        guard msg.isPrivateRte,
              let rawJson = msg.privateRteEnvelopeJson,
              !rawJson.isEmpty else { return }
        if let plain = decryptChatEnvelope(rawJson) {
            msg.body = plain
        }
    }

    public func decryptChatEnvelope(_ rawJson: String) -> String? {
        guard let jsonData = rawJson.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any],
              let prteId = obj["prte_id"] as? String else { return nil }

        if let cached = decryptedCache[prteId] { return cached }

        guard let ephB64 = obj["ephemeral_p256_pub"] as? String,
              let ephData = Data(base64Encoded: ephB64),
              let ephPub = try? P256.KeyAgreement.PublicKey(x963Representation: ephData),
              let saltB64 = obj["hkdf_salt"] as? String,
              let hkdfSalt = Data(base64Encoded: saltB64),
              let expectedKc = obj["key_commitment"] as? String,
              let wrappedList = obj["wrapped_keys"] as? [[String: Any]],
              let encBody = obj["encrypted_body"] as? [String: Any] else { return nil }

        let kr = loadOrCreateKeyring()
        var dekKey: SymmetricKey? = nil

        for slot in wrappedList {
            guard let kid = slot["key_id"] as? String,
                  let privB64 = kr.keysByKeyId[kid] ?? (kid == kr.primaryKeyId ? kr.primaryPrivateRawBase64 : nil),
                  let privRaw = Data(base64Encoded: privB64),
                  let privKey = try? P256.KeyAgreement.PrivateKey(rawRepresentation: privRaw),
                  let wIvB64 = slot["wrap_iv"] as? String, let wIv = Data(base64Encoded: wIvB64),
                  let wCtB64 = slot["wrapped_dek"] as? String, let wCt = Data(base64Encoded: wCtB64),
                  let wTagB64 = slot["wrap_tag"] as? String, let wTag = Data(base64Encoded: wTagB64),
                  let nonce = try? AES.GCM.Nonce(data: wIv),
                  let box = try? AES.GCM.SealedBox(nonce: nonce, ciphertext: wCt, tag: wTag) else { continue }

            if let shared = try? privKey.sharedSecretFromKeyAgreement(with: ephPub) {
                let wrapKey = shared.hkdfDerivedSymmetricKey(
                    using: SHA256.self,
                    salt: hkdfSalt,
                    sharedInfo: Data("Cenelis.PrivateRTE.v1.Wrap|\(kid)".utf8),
                    outputByteCount: 32
                )
                let wrapAad = Data("Cenelis.PrivateRTE.v1.WrapAAD|\(prteId)|\(kid)".utf8)
                if let unwrapped = try? AES.GCM.open(box, using: wrapKey, authenticating: wrapAad) {
                    dekKey = SymmetricKey(data: unwrapped)
                    break
                }
            }
        }

        guard let dek = dekKey,
              let bIvB64 = encBody["iv"] as? String, let bIv = Data(base64Encoded: bIvB64),
              let bCtB64 = encBody["ciphertext"] as? String, let bCt = Data(base64Encoded: bCtB64),
              let bTagB64 = encBody["auth_tag"] as? String, let bTag = Data(base64Encoded: bTagB64) else { return nil }

        let bodyAad = Data("Cenelis.PrivateRTE.v1.Part|\(prteId)|body".utf8)
        let actualKc = Self.computeKeyCommitment(dek: dek, iv: bIv, aad: bodyAad, ciphertext: bCt, tag: bTag)
        guard actualKc == expectedKc else { return nil }

        guard let bNonce = try? AES.GCM.Nonce(data: bIv),
              let bBox = try? AES.GCM.SealedBox(nonce: bNonce, ciphertext: bCt, tag: bTag),
              let bPadded = try? AES.GCM.open(bBox, using: dek, authenticating: bodyAad),
              let bUnpadded = Self.unpadPadme512(bPadded),
              let text = String(data: bUnpadded, encoding: .utf8) else { return nil }

        decryptedCache[prteId] = text
        return text
    }

    public static func padPadme512(_ plain: Data) -> Data {
        let total = plain.count + 1
        let paddedLen: Int
        if total <= 512 {
            paddedLen = 512
        } else {
            let e = Int(log2(Double(total)))
            let s = Int(log2(Double(max(1, e)))) + 1
            let lastBits = max(0, e - s)
            let mask = (1 << lastBits) - 1
            let padmeLen = (total + mask) & ~mask
            paddedLen = max(512, ((padmeLen + 63) / 64) * 64)
        }
        var buf = Data(count: paddedLen)
        buf.replaceSubrange(0..<plain.count, with: plain)
        buf[plain.count] = 0x80
        return buf
    }

    public static func unpadPadme512(_ padded: Data) -> Data? {
        guard padded.count >= 512, padded.count % 64 == 0 else { return nil }
        var idx = padded.count - 1
        while idx >= 0 && padded[idx] == 0x00 { idx -= 1 }
        guard idx >= 0, padded[idx] == 0x80 else { return nil }
        return padded.prefix(idx)
    }

    public static func computeKeyCommitment(dek: SymmetricKey, iv: Data, aad: Data, ciphertext: Data, tag: Data) -> String {
        let kcKey = HKDF<SHA256>.deriveKey(
            inputKeyMaterial: dek,
            salt: iv,
            info: Data("Cenelis.PrivateRTE.v1.KeyCommit".utf8),
            outputByteCount: 32
        )
        var msg = Data("KCv1|".utf8)
        msg.append(iv)
        msg.append(tag)
        msg.append(Data(SHA256.hash(data: aad)))
        msg.append(Data(SHA256.hash(data: ciphertext)))
        let mac = HMAC<SHA256>.authenticationCode(for: msg, using: kcKey)
        return Data(mac).base64EncodedString()
    }
}
