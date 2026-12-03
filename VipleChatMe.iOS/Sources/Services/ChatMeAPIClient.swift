import Foundation
import CryptoKit
import AuthenticationServices
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Client Réseau REST + Multipart + WebSocket Temps Réel + Viple ID (`ChatMeAPIClient.swift` • Swift 6)

public struct ChatMeRealtimeFrame: Sendable {
    public let type: String
    public let rawDataJSON: Data
}

@MainActor
public final class ChatMeAPIClient {
    public static let shared = ChatMeAPIClient()

    public let baseOrigin = "https://chatme.viplenetwork.com"
    public let baseAPI = "https://chatme.viplenetwork.com/api/mobile/v1"
    public let wsBaseURL = "wss://chatme.viplenetwork.com/ws/chatme"
    public let visioRelayBaseURL = "wss://chatme.viplenetwork.com/ws/visio"
    public let vipleOIDCAuthorizeURL = "https://idv3.viplenetwork.com/connect/authorize"
    public let livriaBaseAPI = "https://livria.store/api/mobile/v1"

    public let session: URLSession
    public let backgroundSession: URLSession
    private let decoder: JSONDecoder
    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveLoopTask: Task<Void, Never>?
    private var pingTimerTask: Task<Void, Never>?
    private var activeOIDCSession: ASWebAuthenticationSession?
    private let oidcAnchorProvider = ChatMeOIDCPresentationContextProvider()

    public var onRealtimeFrame: (@MainActor (ChatMeRealtimeFrame) -> Void)?

    private static let bearerKey = "viple.chatme.auth.bearerToken.v1"
    private static let vipleNativeKey = "viple.chatme.auth.vipleNativeToken.v1"

    public var bearerToken: String? {
        get { UserDefaults.standard.string(forKey: Self.bearerKey) }
        set {
            if let v = newValue, !v.isEmpty {
                UserDefaults.standard.set(v, forKey: Self.bearerKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.bearerKey)
            }
        }
    }

    public var vipleNativeToken: String? {
        get { UserDefaults.standard.string(forKey: Self.vipleNativeKey) }
        set {
            if let v = newValue, !v.isEmpty {
                UserDefaults.standard.set(v, forKey: Self.vipleNativeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.vipleNativeKey)
            }
        }
    }

    public init() {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 22
        cfg.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: cfg)

        let bgCfg = URLSessionConfiguration.ephemeral
        bgCfg.timeoutIntervalForRequest = 7
        bgCfg.timeoutIntervalForResource = 10
        bgCfg.waitsForConnectivity = false
        self.backgroundSession = URLSession(configuration: bgCfg)

        self.decoder = JSONDecoder()
    }

    // MARK: - En-têtes Officiels `X-Viple-*`

    public func applyHeaders(to req: inout URLRequest) {
        let devId = ChatMeDeviceIdentity.resolvedDeviceId()
        let hwCode = ChatMeDeviceIdentity.httpHeaderSafe(ChatMeDeviceIdentity.hardwareModelCode())
        let hwName = ChatMeDeviceIdentity.httpHeaderSafe(ChatMeDeviceIdentity.commercialModelName())
        let osVer = ChatMeDeviceIdentity.httpHeaderSafe(ChatMeDeviceIdentity.osVersionString())

        req.setValue(ChatMeDeviceIdentity.appHeaderName, forHTTPHeaderField: "X-Viple-App-Name")
        req.setValue(ChatMeDeviceIdentity.clientMarketingVersion, forHTTPHeaderField: "X-Viple-Client-Version")
        req.setValue(UUID().uuidString.lowercased(), forHTTPHeaderField: "X-Viple-Request-Id")
        req.setValue(devId, forHTTPHeaderField: "X-Viple-Device-Id")
        req.setValue(devId, forHTTPHeaderField: "X-Viple-Vendor-Id")
        req.setValue(hwCode, forHTTPHeaderField: "X-Viple-Hardware-Model")
        req.setValue(hwName, forHTTPHeaderField: "X-Viple-Model-Name")
        req.setValue(osVer, forHTTPHeaderField: "X-Viple-OS-Version")

        if let token = bearerToken, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.setValue(
            "VipleChatMe-iOS/\(ChatMeDeviceIdentity.clientMarketingVersion) (com.viplenetwork.chatme; \(hwName); \(osVer))",
            forHTTPHeaderField: "User-Agent"
        )
    }

    public func resolveMediaURL(_ rawPath: String) -> URL? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        if trimmed.hasPrefix("/") {
            return URL(string: "\(baseOrigin)\(trimmed)")
        }
        return URL(string: "\(baseOrigin)/\(trimmed)")
    }

    // MARK: - Primitives HTTP Génériques

    public func getJSON<T: Decodable>(_ path: String, queryItems: [URLQueryItem] = []) async throws -> T {
        let raw = path.hasPrefix("http") ? path : "\(baseAPI)\(path)"
        guard var comps = URLComponents(string: raw) else {
            throw URLError(.badURL)
        }
        if !queryItems.isEmpty {
            comps.queryItems = (comps.queryItems ?? []) + queryItems
        }
        guard let url = comps.url else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        applyHeaders(to: &req)

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode < 500, let decoded = try? decoder.decode(T.self, from: data) {
                return decoded
            }
            throw NSError(domain: "VipleChatMeAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: Self.extractError(from: data, status: http.statusCode)
            ])
        }
        return try decoder.decode(T.self, from: data)
    }

    public func postJSON<T: Decodable>(_ path: String, body: [String: Any]) async throws -> T {
        let raw = path.hasPrefix("http") ? path : "\(baseAPI)\(path)"
        guard let url = URL(string: raw) else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        applyHeaders(to: &req)
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode < 500, let decoded = try? decoder.decode(T.self, from: data) {
                return decoded
            }
            throw NSError(domain: "VipleChatMeAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: Self.extractError(from: data, status: http.statusCode)
            ])
        }
        return try decoder.decode(T.self, from: data)
    }

    public func deleteJSON<T: Decodable>(_ path: String) async throws -> T {
        let raw = path.hasPrefix("http") ? path : "\(baseAPI)\(path)"
        guard let url = URL(string: raw) else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        applyHeaders(to: &req)

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            if http.statusCode < 500, let decoded = try? decoder.decode(T.self, from: data) {
                return decoded
            }
            throw NSError(domain: "VipleChatMeAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: Self.extractError(from: data, status: http.statusCode)
            ])
        }
        return try decoder.decode(T.self, from: data)
    }

    public func postFireAndForget(_ path: String, body: [String: Any] = [:]) async {
        let raw = path.hasPrefix("http") ? path : "\(baseAPI)\(path)"
        guard let url = URL(string: raw) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        applyHeaders(to: &req)
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        _ = try? await session.data(for: req)
    }

    public func downloadRawData(from url: URL) async throws -> Data {
        var req = URLRequest(url: url)
        let host = (url.host ?? "").lowercased()
        let isInternalHost = host.hasSuffix("viplenetwork.com")
            || host.hasSuffix("cenelis.com")
            || host.hasSuffix("viple.digital")
            || host.hasSuffix("livria.store")
        if isInternalHost {
            applyHeaders(to: &req)
        } else {
            req.setValue(
                "VipleChatMe-iOS/\(ChatMeDeviceIdentity.clientMarketingVersion) (Cenelis; iOS)",
                forHTTPHeaderField: "User-Agent"
            )
            req.setValue("image/gif,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")
        }
        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard !data.isEmpty, data.count <= 18_000_000 else {
            throw URLError(.cannotDecodeContentData)
        }
        return data
    }

    // MARK: - Upload Multipart (Photos, Vidéos, GIFs, Vocaux .m4a & Avatar)

    public func uploadMediaMultipart(
        endpointPath: String = "/media/upload",
        fileData: Data,
        fileName: String,
        mimeType: String,
        fields: [String: String] = [:]
    ) async throws -> ChatMeSingleMessageResponse {
        guard let url = URL(string: "\(baseAPI)\(endpointPath)") else {
            throw URLError(.badURL)
        }
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        applyHeaders(to: &req)

        var body = Data()
        for (key, value) in fields {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n".utf8))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(fileData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        req.httpBody = body

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "VipleChatMeAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: Self.extractError(from: data, status: http.statusCode)
            ])
        }
        return try decoder.decode(ChatMeSingleMessageResponse.self, from: data)
    }

    public func uploadProfileAvatar(imageData: Data) async throws -> ChatMeAuthResponse {
        guard let url = URL(string: "\(baseAPI)/profile/avatar") else {
            throw URLError(.badURL)
        }
        let boundary = "Boundary-\(UUID().uuidString)"
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        applyHeaders(to: &req)

        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data("Content-Disposition: form-data; name=\"file\"; filename=\"avatar.jpg\"\r\n".utf8))
        body.append(Data("Content-Type: image/jpeg\r\n\r\n".utf8))
        body.append(imageData)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        req.httpBody = body

        let (data, resp) = try await session.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "VipleChatMeAPI", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: Self.extractError(from: data, status: http.statusCode)
            ])
        }
        return try decoder.decode(ChatMeAuthResponse.self, from: data)
    }

    // MARK: - Connexion & Autorisation Certifiée ChatMe sur `idv3.viplenetwork.com`

    public func signInWithVipleLiveIDOIDC(
        handoffTicket: String? = nil,
        authorizeEndpointOverride: String? = nil
    ) async throws -> ChatMeAuthResponse {
        let codeVerifier = Self.generatePKCEVerifier()
        let codeChallenge = Self.computePKCEChallengeS256(for: codeVerifier)
        let state = UUID().uuidString.lowercased()
        let redirectURI = "viplechatme://oauth/callback"

        let targetAuthURL = authorizeEndpointOverride ?? vipleOIDCAuthorizeURL
        guard var comps = URLComponents(string: targetAuthURL) else {
            throw URLError(.badURL)
        }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "client_id", value: "viplechatme-ios"),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: "openid profile email livria"),
            URLQueryItem(name: "code_challenge", value: codeChallenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "stay_idv3", value: "1")
        ]
        if let handoffTicket, !handoffTicket.isEmpty {
            items.append(URLQueryItem(name: "handoff_ticket", value: handoffTicket))
        }
        comps.queryItems = items
        guard let authURL = comps.url else {
            throw URLError(.badURL)
        }

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let webSession = ASWebAuthenticationSession(
                url: authURL,
                callbackURLScheme: "viplechatme"
            ) { url, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if let url {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(throwing: URLError(.cancelled))
                }
            }
            webSession.presentationContextProvider = oidcAnchorProvider
            webSession.prefersEphemeralWebBrowserSession = false
            self.activeOIDCSession = webSession
            webSession.start()
        }
        self.activeOIDCSession = nil

        guard let cbComps = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false) else {
            throw URLError(.badServerResponse)
        }
        if let errName = cbComps.queryItems?.first(where: { $0.name == "error" })?.value {
            if errName == "access_denied" {
                throw NSError(domain: "VipleChatMeAuth", code: 403, userInfo: [
                    NSLocalizedDescriptionKey: "Vous avez refusé l'accès aux informations de votre compte Viple ID."
                ])
            }
        }
        guard let code = cbComps.queryItems?.first(where: { $0.name == "code" })?.value,
              !code.isEmpty else {
            throw NSError(domain: "VipleChatMeAuth", code: 400, userInfo: [
                NSLocalizedDescriptionKey: "Autorisation Viple ID interrompue."
            ])
        }

        let res: ChatMeAuthResponse = try await postJSON("/auth/oidc", body: [
            "code": code,
            "codeVerifier": codeVerifier,
            "redirectUri": redirectURI
        ])
        if let token = res.token, !token.isEmpty {
            self.bearerToken = token
        }
        return res
    }

    private static func generatePKCEVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        for idx in bytes.indices {
            bytes[idx] = UInt8.random(in: 0...255)
        }
        return base64URLEncode(Data(bytes))
    }

    private static func computePKCEChallengeS256(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URLEncode(Data(digest))
    }

    private static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    // MARK: - Découverte Session Viple sur l'iPhone

    public func discoverCrossAppAccount() async -> ChatMeCrossAppAccount? {
        for suiteName in [ChatMeDeviceIdentity.sharedSuiteName, ChatMeDeviceIdentity.secondaryLivriaSuiteName] {
            if let suite = UserDefaults(suiteName: suiteName) {
                let ssoTok = suite.string(forKey: "viple.shared.ssoToken") ?? ""
                if let data = suite.data(forKey: "viple.crossapp.shared.account.v1"),
                   var decoded = try? decoder.decode(ChatMeCrossAppAccount.self, from: data),
                   !decoded.email.isEmpty {
                    if decoded.vipleToken.isEmpty { decoded.vipleToken = ssoTok }
                    return decoded
                }
                if let activeEmail = suite.string(forKey: "viple.shared.activeEmail"), !activeEmail.isEmpty {
                    return ChatMeCrossAppAccount(
                        userId: suite.integer(forKey: "viple.shared.activeUserId"),
                        email: activeEmail,
                        displayName: activeEmail.split(separator: "@").first.map(String.init) ?? activeEmail,
                        cid: suite.string(forKey: "viple.shared.activeCid") ?? "",
                        avatarUrl: "",
                        sourceApp: "Viple ID",
                        vipleToken: ssoTok
                    )
                }
            }
        }

        let devId = ChatMeDeviceIdentity.resolvedDeviceId()
        if let localDiscover: ChatMeSSODiscoverResponse = try? await getJSON("/sso/discover", queryItems: [
            URLQueryItem(name: "deviceId", value: devId)
        ]), localDiscover.hasDetectedAccount, let acc = localDiscover.account {
            return acc
        }

        if let livriaDiscover: ChatMeSSODiscoverResponse = try? await getJSON("\(livriaBaseAPI)/sso/discover", queryItems: [
            URLQueryItem(name: "currentApp", value: "VipleChatMe"),
            URLQueryItem(name: "deviceId", value: devId),
            URLQueryItem(name: "vendorId", value: devId)
        ]), livriaDiscover.hasDetectedAccount, let acc = livriaDiscover.account {
            return acc
        }

        return nil
    }

    public func persistCrossAppSession(user: ChatMeUser, vipleToken: String?) {
        guard let suite = UserDefaults(suiteName: ChatMeDeviceIdentity.sharedSuiteName) else { return }
        let dict: [String: Any] = [
            "userId": user.id,
            "email": user.email,
            "displayName": user.displayName,
            "cid": user.cid,
            "avatarUrl": user.avatarUrl,
            "sourceApp": "Viple ChatMe"
        ]
        if let data = try? JSONSerialization.data(withJSONObject: dict) {
            suite.set(data, forKey: "viple.crossapp.shared.account.v1")
        }
        suite.set(user.email, forKey: "viple.shared.activeEmail")
        suite.set(user.id, forKey: "viple.shared.activeUserId")
        if !user.cid.isEmpty {
            suite.set(user.cid, forKey: "viple.shared.activeCid")
        }
        if let vipleToken, !vipleToken.isEmpty {
            suite.set(vipleToken, forKey: "viple.shared.ssoToken")
        }
    }

    // MARK: - WebSocket Temps Réel (`wss://chatme.viplenetwork.com/ws/chatme`)

    private var isAppForegroundActive: Bool {
        #if canImport(UIKit)
        return UIApplication.shared.applicationState != .background
        #else
        return true
        #endif
    }

    public func ensureWebSocketConnected() {
        guard isAppForegroundActive, let token = bearerToken, !token.isEmpty else { return }
        if let ws = webSocketTask, ws.state == .running {
            return
        }
        connectWebSocket()
    }

    public func connectWebSocket() {
        guard isAppForegroundActive else {
            disconnectWebSocket(abruptForBackground: true)
            return
        }
        disconnectWebSocket(abruptForBackground: true)
        guard let token = bearerToken, !token.isEmpty,
              var comps = URLComponents(string: wsBaseURL) else {
            return
        }
        comps.queryItems = [URLQueryItem(name: "token", value: token)]
        guard let url = comps.url else { return }

        var req = URLRequest(url: url)
        applyHeaders(to: &req)
        let task = session.webSocketTask(with: req)
        self.webSocketTask = task
        task.resume()

        receiveLoopTask = Task { @MainActor [weak self] in
            await self?.runWebSocketReceiveLoop(for: task)
        }
        pingTimerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 24_000_000_000)
                guard !Task.isCancelled,
                      let self,
                      self.isAppForegroundActive,
                      let ws = self.webSocketTask,
                      ws === task,
                      ws.state == .running else { break }
                try? await ws.send(.string("{\"type\":\"ping\"}"))
            }
        }
    }

    public func disconnectWebSocket(abruptForBackground: Bool = false) {
        receiveLoopTask?.cancel()
        receiveLoopTask = nil
        pingTimerTask?.cancel()
        pingTimerTask = nil
        if let ws = webSocketTask {
            webSocketTask = nil
            if abruptForBackground || !isAppForegroundActive || ws.state != .running {
                (ws as URLSessionTask).cancel()
            } else {
                ws.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    private func runWebSocketReceiveLoop(for task: URLSessionWebSocketTask) async {
        while !Task.isCancelled, self.webSocketTask === task, isAppForegroundActive {
            do {
                let message = try await task.receive()
                let rawData: Data?
                switch message {
                case .string(let text):
                    rawData = Data(text.utf8)
                case .data(let d):
                    rawData = d
                @unknown default:
                    rawData = nil
                }
                if let rawData,
                   let obj = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any],
                   let type = obj["type"] as? String {
                    let subData: Data
                    if let nested = obj["data"], JSONSerialization.isValidJSONObject(nested),
                       let encoded = try? JSONSerialization.data(withJSONObject: nested) {
                        subData = encoded
                    } else {
                        subData = Data("{}".utf8)
                    }
                    self.onRealtimeFrame?(ChatMeRealtimeFrame(type: type, rawDataJSON: subData))
                }
            } catch {
                guard !Task.isCancelled, self.webSocketTask === task, isAppForegroundActive else { break }
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if !Task.isCancelled, self.bearerToken != nil, self.webSocketTask === task, isAppForegroundActive {
                    self.connectWebSocket()
                }
                break
            }
        }
    }

    private static func extractError(from data: Data, status: Int) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let e = obj["error"] as? String, !e.isEmpty { return e }
            if let m = obj["message"] as? String, !m.isEmpty { return m }
        }
        return status >= 500
            ? "Le service ChatMe est momentanément indisponible (\(status))."
            : "Action impossible (\(status))."
    }
}

private final class ChatMeOIDCPresentationContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    @MainActor
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if canImport(UIKit)
        for scene in UIApplication.shared.connectedScenes {
            if let windowScene = scene as? UIWindowScene {
                if let keyWin = windowScene.windows.first(where: { $0.isKeyWindow }) {
                    return keyWin
                }
                if let firstWin = windowScene.windows.first {
                    return firstWin
                }
                return ASPresentationAnchor(windowScene: windowScene)
            }
        }
        #endif
        return ASPresentationAnchor()
    }
}
