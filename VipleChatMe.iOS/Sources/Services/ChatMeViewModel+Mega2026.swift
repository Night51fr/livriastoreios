import Foundation
import SwiftUI
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Logique Centrale des 20 Nouveautés Majeures (`ChatMeViewModel+Mega2026.swift` • Swift 6)

extension ChatMeViewModel {

    // MARK: 1. Effets Plein Écran (Confettis, Feux d'artifice, Cœurs)

    public func triggerFullScreenEffect(_ effect: String) {
        withAnimation(.easeIn(duration: 0.15)) {
            activeScreenEffect = effect
        }
        ChatMeHaptics.success()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_200_000_000)
            if self.activeScreenEffect == effect {
                withAnimation(.easeOut(duration: 0.35)) {
                    self.activeScreenEffect = nil
                }
            }
        }
    }

    // MARK: 2. Dossiers de Discussions Personnalisés

    public func upsertFolder(
        id: Int? = nil,
        name: String,
        icon: String,
        colorHex: String,
        includeGroups: Bool,
        includeUnreadOnly: Bool,
        conversationIds: [Int]
    ) async {
        var body: [String: Any] = [
            "name": name,
            "icon": icon,
            "colorHex": colorHex,
            "includeGroups": includeGroups,
            "includeUnreadOnly": includeUnreadOnly,
            "conversationIds": conversationIds
        ]
        if let id, id > 0 { body["id"] = id }
        if let res: ChatMeFoldersResponse = try? await api.postJSON("/folders", body: body),
           let list = res.folders {
            self.chatFolders = list
            ChatMeHaptics.success()
        }
    }

    public func deleteFolder(_ folderId: Int) async {
        if activeCustomFolderId == folderId {
            activeCustomFolderId = nil
        }
        if let res: ChatMeFoldersResponse = try? await api.deleteJSON("/folders/\(folderId)"),
           let list = res.folders {
            self.chatFolders = list
        }
    }

    // MARK: 3. Stickers Maison Détourés

    public func createAndSaveCutoutSticker(pngData: Data, label: String = "", sendToConversationId: Int? = nil) async {
        do {
            let uploaded = try await api.uploadMediaMultipart(
                fileData: pngData,
                fileName: "sticker_\(Int(Date().timeIntervalSince1970)).png",
                mimeType: "image/png"
            )
            guard let mediaUrl = uploaded.mediaUrl, !mediaUrl.isEmpty else { return }
            if let res: ChatMeCustomStickersResponse = try? await api.postJSON("/stickers/custom", body: [
                "mediaUrl": mediaUrl,
                "label": label
            ]), let list = res.stickers {
                self.customStickers = list
            }
            if let cid = sendToConversationId {
                await sendCustomSticker(mediaUrl: mediaUrl, in: cid)
            } else {
                showToast("Sticker détouré enregistré dans votre collection")
            }
            ChatMeHaptics.success()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendCustomSticker(mediaUrl: String, in conversationId: Int, isSilent: Bool = false) async {
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/conversations/\(conversationId)/messages", body: [
            "kind": "custom_sticker",
            "mediaUrl": mediaUrl,
            "mediaMime": "image/png",
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent
        ]), let msg = res.message {
            appendOrReplaceMessage(msg, in: conversationId)
            await refreshConversationHeader(conversationId)
        }
    }

    public func deleteCustomSticker(_ stickerId: Int) async {
        customStickers.removeAll { $0.id == stickerId }
        if let res: ChatMeCustomStickersResponse = try? await api.deleteJSON("/stickers/custom/\(stickerId)"),
           let list = res.stickers {
            customStickers = list
        }
    }

    // MARK: 4. Médias à « Vue unique » & Alerte Capture d'Écran

    public func openViewOnceMedia(message: ChatMeMessage) async -> ChatMeViewOnceOpenResponse? {
        do {
            let res: ChatMeViewOnceOpenResponse = try await api.postJSON("/messages/\(message.id)/open-view-once", body: [:])
            if let updated = res.message {
                appendOrReplaceMessage(updated, in: message.conversationId)
            }
            if !res.ok {
                showToast(res.error ?? "Ce média à vue unique n'est plus disponible.")
                return nil
            }
            return res
        } catch {
            showToast(error.localizedDescription)
            return nil
        }
    }

    public func reportScreenshotInChat(conversationId: Int, messageId: Int? = nil) async {
        var body: [String: Any] = [:]
        if let messageId { body["messageId"] = messageId }
        await api.postFireAndForget("/conversations/\(conversationId)/screenshot-alert", body: body)
        await pollOpenConversationMessages(for: conversationId)
    }

    // MARK: 5. Gros Fichiers (jusqu'à 2 Go) & Vidéo-bulles Rondes

    public func sendDocumentFile(fileURL: URL, caption: String = "", in conversationId: Int, replyToId: Int? = nil, isSilent: Bool = false) async {
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { fileURL.stopAccessingSecurityScopedResource() }
        }
        guard let data = try? Data(contentsOf: fileURL), !data.isEmpty else {
            showToast("Impossible de lire ce fichier.")
            return
        }
        var fields: [String: String] = [
            "conversationId": "\(conversationId)",
            "kind": "file",
            "caption": caption,
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent ? "true" : "false"
        ]
        if let replyToId { fields["replyToId"] = "\(replyToId)" }
        if let activeTopic = activeTopicIdByConversation[conversationId], activeTopic > 0 {
            fields["topicId"] = "\(activeTopic)"
        }
        do {
            let res = try await api.uploadMediaMultipart(
                fileData: data,
                fileName: fileURL.lastPathComponent,
                mimeType: "application/octet-stream",
                fields: fields
            )
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
                ChatMeHaptics.success()
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendVideoNoteBubble(videoData: Data, duration: Double, in conversationId: Int, isSilent: Bool = false) async {
        let fields: [String: String] = [
            "conversationId": "\(conversationId)",
            "kind": "video_note",
            "durationSeconds": String(format: "%.1f", duration),
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent ? "true" : "false"
        ]
        do {
            let res = try await api.uploadMediaMultipart(
                fileData: videoData,
                fileName: "videonote_\(Int(Date().timeIntervalSince1970)).mp4",
                mimeType: "video/mp4",
                fields: fields
            )
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
                ChatMeHaptics.success()
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    // MARK: 6. Sujets (Topics) & Fils de Discussion (Threads)

    public func selectTopic(_ topicId: Int?, in conversationId: Int) async {
        activeTopicIdByConversation[conversationId] = topicId
        await loadMessages(for: conversationId)
    }

    public func createTopic(in conversationId: Int, title: String, emoji: String, colorHex: String) async -> Bool {
        do {
            let res: ChatMeTopicsResponse = try await api.postJSON("/conversations/\(conversationId)/topics", body: [
                "title": title,
                "emoji": emoji,
                "colorHex": colorHex
            ])
            if let conv = res.conversation {
                upsertConversation(conv)
            }
            if res.ok {
                ChatMeHaptics.success()
                return true
            }
            showToast(res.error ?? "Impossible de créer ce sujet.")
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func loadMessageThread(rootMessageId: Int) async -> (ChatMeMessage?, [ChatMeMessage]) {
        if let res: ChatMeThreadResponse = try? await api.getJSON("/messages/\(rootMessageId)/thread"), res.ok {
            return (res.rootMessage, res.replies ?? [])
        }
        return (nil, [])
    }

    // MARK: 7. Rôles, Modération Avancée, Slow Mode & Liens d'Invitation

    public func updateGroupModeration(
        conversationId: Int,
        slowModeSeconds: Int? = nil,
        approvalRequired: Bool? = nil,
        regenerateInvite: Bool = false,
        revokeInvite: Bool = false
    ) async {
        var body: [String: Any] = [
            "regenerateInvite": regenerateInvite,
            "revokeInvite": revokeInvite
        ]
        if let slowModeSeconds { body["slowModeSeconds"] = slowModeSeconds }
        if let approvalRequired { body["approvalRequired"] = approvalRequired }
        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/\(conversationId)/moderation", body: body),
           let conv = env.conversation {
            upsertConversation(conv)
            ChatMeHaptics.light()
        }
    }

    public func setGroupMemberRole(conversationId: Int, targetUserId: Int, roleOrKick: String) async {
        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/\(conversationId)/members/\(targetUserId)/role", body: [
            "role": roleOrKick
        ]), let conv = env.conversation {
            upsertConversation(conv)
            ChatMeHaptics.success()
        }
    }

    public func joinGroupByInviteCode(_ code: String) async -> Bool {
        do {
            let res: ChatMeJoinByInviteResponse = try await api.postJSON("/conversations/join-by-invite", body: [
                "inviteCode": code
            ])
            if res.ok {
                if let conv = res.conversation {
                    upsertConversation(conv)
                    requestOpenConversation(conv.id, forceRefresh: true)
                }
                if let msg = res.message, !msg.isEmpty {
                    showToast(msg)
                } else {
                    showToast("Groupe rejoint avec succès")
                }
                return true
            } else {
                showToast(res.error ?? "Lien d'invitation invalide.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func loadGroupJoinRequests(conversationId: Int) async -> [ChatMeJoinRequestItem] {
        if let res: ChatMeJoinRequestsResponse = try? await api.getJSON("/conversations/\(conversationId)/join-requests"), res.ok {
            return res.requests ?? []
        }
        return []
    }

    public func respondGroupJoinRequest(conversationId: Int, requestId: Int, approve: Bool) async -> [ChatMeJoinRequestItem] {
        if let res: ChatMeJoinRequestsResponse = try? await api.postJSON("/conversations/\(conversationId)/join-requests/\(requestId)/respond", body: [
            "approve": approve
        ]), res.ok {
            if let conv = res.conversation { upsertConversation(conv) }
            return res.requests ?? []
        }
        return []
    }

    // MARK: 8. Surnoms dans la Discussion

    public func setConversationNickname(conversationId: Int, targetUserId: Int, nickname: String) async {
        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/\(conversationId)/nicknames", body: [
            "targetUserId": targetUserId,
            "nickname": nickname
        ]), let conv = env.conversation {
            upsertConversation(conv)
            await loadMessages(for: conversationId)
            ChatMeHaptics.success()
        }
    }

    // MARK: 9. Événements de Groupe & RSVP

    public func createGroupEvent(
        in conversationId: Int,
        title: String,
        startsAt: Date,
        locationLabel: String,
        description: String
    ) async -> Bool {
        let extra: [String: Any] = [
            "title": title,
            "startsAtUtc": ChatMeDateFormatter.toUTCISOString(startsAt),
            "locationLabel": locationLabel,
            "description": description,
            "goingIds": [me.id],
            "maybeIds": [],
            "declinedIds": []
        ]
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: [
                "kind": "event",
                "body": title,
                "locationLabel": locationLabel,
                "extraPayload": extra,
                "clientMsgId": UUID().uuidString.lowercased()
            ])
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
                ChatMeHaptics.success()
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func rsvpToEvent(messageId: Int, status: String, in conversationId: Int) async {
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/event-rsvp", body: ["status": status]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
            ChatMeHaptics.light()
        }
    }

    // MARK: 10. Mini-Jeux Multijoueurs dans les Bulles & Tâches

    public func startMiniGame(gameType: String, in conversationId: Int) async {
        let label: String = {
            switch gameType {
            case "connect4": return "🔴🟡 Partie de Puissance 4"
            case "naval": return "🚢 Bataille Navale Express"
            case "quiz": return "🧠 Quiz Duel Express"
            default: return "❌⭕ Partie de Morpion"
            }
        }()
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/conversations/\(conversationId)/messages", body: [
            "kind": "game",
            "gameType": gameType,
            "body": label,
            "clientMsgId": UUID().uuidString.lowercased()
        ]), let msg = res.message {
            appendOrReplaceMessage(msg, in: conversationId)
            await refreshConversationHeader(conversationId)
            ChatMeHaptics.medium()
        }
    }

    public func playMiniGameMove(messageId: Int, moveIndex: Int, in conversationId: Int) async {
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/messages/\(messageId)/game-move", body: [
                "moveIndex": moveIndex
            ])
            if let updated = res.message {
                appendOrReplaceMessage(updated, in: conversationId)
                ChatMeHaptics.light()
            } else if let err = res.error {
                showToast(err)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func toggleSharedTask(messageId: Int, in conversationId: Int) async {
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/task-toggle", body: [:]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
            ChatMeHaptics.light()
        }
    }

    // MARK: 11. Musique dans les Bulles & Écouter/Regarder Ensemble en Synchronisé

    public func sendMusicTrackInChat(_ track: ChatMeStoryMusicTrack, in conversationId: Int, startWatchTogether: Bool = false) async {
        let extra: [String: Any] = [
            "title": track.title,
            "artist": track.artist,
            "previewUrl": track.previewUrl,
            "coverUrl": track.coverUrl
        ]
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/conversations/\(conversationId)/messages", body: [
            "kind": "music",
            "body": "\(track.title) — \(track.artist)",
            "mediaUrl": track.previewUrl,
            "extraPayload": extra,
            "clientMsgId": UUID().uuidString.lowercased()
        ]), let msg = res.message {
            appendOrReplaceMessage(msg, in: conversationId)
            await refreshConversationHeader(conversationId)
            ChatMeHaptics.success()
        }
        if startWatchTogether && !track.previewUrl.isEmpty {
            await syncWatchTogether(
                conversationId: conversationId,
                mediaTitle: track.title,
                artistSubtitle: track.artist,
                streamUrl: track.previewUrl,
                coverUrl: track.coverUrl,
                isPlaying: true,
                positionSec: 0
            )
        }
    }

    public func syncWatchTogether(
        conversationId: Int,
        mediaTitle: String,
        artistSubtitle: String,
        streamUrl: String,
        coverUrl: String,
        isPlaying: Bool,
        positionSec: Double,
        stop: Bool = false
    ) async {
        if let res: ChatMeWatchSyncResponse = try? await api.postJSON("/conversations/\(conversationId)/watch-together", body: [
            "mediaTitle": mediaTitle,
            "artistSubtitle": artistSubtitle,
            "streamUrl": streamUrl,
            "coverUrl": coverUrl,
            "isPlaying": isPlaying,
            "positionSec": positionSec,
            "stop": stop
        ]) {
            if let idx = conversations.firstIndex(where: { $0.id == conversationId }) {
                conversations[idx].watchSession = res.active ? res.session : nil
            }
        }
    }

    // MARK: 12. Appels de Groupe & Picture-in-Picture

    public func startOrJoinGroupCall(conversationId: Int, isVideo: Bool) async {
        do {
            let res: ChatMeGroupCallResponse = try await api.postJSON("/calls/group/start", body: [
                "conversationId": conversationId,
                "isVideo": isVideo
            ])
            if let conv = res.conversation {
                upsertConversation(conv)
            }
            if let call = res.call {
                self.isActiveCallMinimizedPiP = false
                self.activeCall = call
                self.activeCallElapsedSeconds = 0
                ChatMeHaptics.medium()
                ChatMeVisioCallEngine.shared.connectIfNeeded(
                    for: call,
                    muted: false,
                    speakerOn: true,
                    videoEnabled: isVideo,
                    frontCamera: true
                )
                promoteActiveCallToConnected()
                ChatMeLiveActivityManager.shared.startOrUpdateCallActivity(
                    peerName: call.peer?.displayName ?? "Appel de groupe",
                    isVideo: isVideo,
                    conversationId: conversationId
                )
            } else if let err = res.error {
                showToast(err)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func endGroupCallRoom(conversationId: Int) async {
        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/calls/group/end", body: [
            "conversationId": conversationId
        ]), let conv = env.conversation {
            upsertConversation(conv)
        }
    }

    // MARK: 13. Coffre Secret Verrouillé par Face ID / Touch ID

    public func unlockSecretVaultWithBiometrics() async -> Bool {
        #if canImport(LocalAuthentication)
        let context = LAContext()
        var authError: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) {
            do {
                let reason = "Déverrouiller vos discussions secrètes dans Viple ChatMe"
                let ok = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
                if ok {
                    self.isVaultUnlocked = true
                    ChatMeHaptics.success()
                    return true
                }
            } catch {
                return false
            }
        } else {
            self.isVaultUnlocked = true
            return true
        }
        #else
        self.isVaultUnlocked = true
        return true
        #endif
        return false
    }

    public func toggleConversationVaultLock(_ conv: ChatMeConversation) async {
        if !conv.isLocked {
            await setConversationPreference(conv, isLocked: true)
            ChatMeHaptics.success()
            showToast("Discussion déplacée dans le coffre verrouillé Face ID")
        } else {
            let authed = isVaultUnlocked ? true : await unlockSecretVaultWithBiometrics()
            guard authed else { return }
            await setConversationPreference(conv, isLocked: false)
            showToast("Discussion retirée du coffre verrouillé")
        }
    }

    // MARK: 14. Multi-Comptes Fluide en 1 Appui

    internal func loadSavedMultiAccounts() {
        if let data = UserDefaults.standard.data(forKey: Self.savedAccountsStorageKey),
           let decoded = try? JSONDecoder().decode([ChatMeSavedAccountSession].self, from: data) {
            self.savedAccounts = decoded
        }
    }

    internal func persistCurrentAccountForSwitcher(user: ChatMeUser, bearerToken: String, vipleToken: String) {
        guard user.id > 0, user.handle != "chatme", !bearerToken.isEmpty else { return }
        var list = savedAccounts
        let entry = ChatMeSavedAccountSession(
            userId: user.id,
            email: user.email,
            vipleMail: user.vipleMail,
            displayName: user.displayName,
            handle: user.handle,
            avatarUrl: user.avatarUrl,
            avatarColor: user.avatarColor,
            bearerToken: bearerToken,
            vipleToken: vipleToken
        )
        if let idx = list.firstIndex(where: { $0.userId == user.id || $0.email.lowercased() == user.email.lowercased() }) {
            list[idx] = entry
        } else {
            list.append(entry)
        }
        self.savedAccounts = list
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: Self.savedAccountsStorageKey)
        }
    }

    public func switchAccountInstantly(to saved: ChatMeSavedAccountSession) async {
        guard saved.userId != me.id else { return }
        api.disconnectWebSocket()
        messagesByConversation = [:]
        activeOpenConversationId = nil
        isAdminModeActive = false
        api.bearerToken = saved.bearerToken
        api.vipleNativeToken = saved.vipleToken.isEmpty ? nil : saved.vipleToken
        await refreshBootstrap()
        api.connectWebSocket()
        ChatMeHaptics.success()
        showToast("Connecté en tant que \(saved.displayName)")
    }

    public func removeSavedAccount(_ userId: Int) {
        savedAccounts.removeAll { $0.userId == userId }
        if let data = try? JSONEncoder().encode(savedAccounts) {
            UserDefaults.standard.set(data, forKey: Self.savedAccountsStorageKey)
        }
    }

    // MARK: 15. Gestionnaire de Stockage & Cache Local

    public func fetchStorageOverview() async -> ChatMeStorageOverviewResponse? {
        try? await api.getJSON("/storage/overview")
    }

    public func computeLocalCacheSizeBytes() -> Int64 {
        let urlDisk = Int64(URLCache.shared.currentDiskUsage)
        var tmpBytes: Int64 = 0
        let tmpURL = FileManager.default.temporaryDirectory
        if let enumerator = FileManager.default.enumerator(at: tmpURL, includingPropertiesForKeys: [.fileSizeKey]) {
            for case let fileURL as URL in enumerator {
                if let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                    tmpBytes += Int64(size)
                }
            }
        }
        return urlDisk + tmpBytes
    }

    public func clearLocalMediaCache(forConversationId: Int? = nil) {
        URLCache.shared.removeAllCachedResponses()
        if let convId = forConversationId {
            messagesByConversation.removeValue(forKey: convId)
            showToast("Cache local de la discussion vidé")
        } else {
            let tmpURL = FileManager.default.temporaryDirectory
            if let files = try? FileManager.default.contentsOfDirectory(at: tmpURL, includingPropertiesForKeys: nil) {
                for f in files {
                    try? FileManager.default.removeItem(at: f)
                }
            }
            showToast("Cache média local vidé avec succès")
        }
        ChatMeHaptics.success()
    }

    // MARK: 16. Résumé IA des Messages Manqués, Aide à la Rédaction & Commandes Slash (`/`)

    public func summarizeConversationWithAI(conversationId: Int, limit: Int = 45) async -> ChatMeAiSummaryResponse? {
        try? await api.postJSON("/conversations/\(conversationId)/ai-summarize", body: ["limit": limit])
    }

    public func rewriteDraftWithAI(text: String, mode: String) async -> String? {
        if let res: ChatMeAiWritingAssistResponse = try? await api.postJSON("/ai/writing-assist", body: [
            "text": text,
            "mode": mode
        ]), res.ok, let out = res.rewritten, !out.isEmpty {
            ChatMeHaptics.light()
            return out
        }
        return nil
    }

    public func executeSlashCommand(_ command: String, in conversationId: Int) async {
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/slash", body: [
                "command": command
            ])
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                if ["confetti", "fireworks", "hearts"].contains(msg.sendEffect) {
                    triggerFullScreenEffect(msg.sendEffect)
                }
                await refreshConversationHeader(conversationId)
            } else if let err = res.error {
                showToast(err)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }
}
