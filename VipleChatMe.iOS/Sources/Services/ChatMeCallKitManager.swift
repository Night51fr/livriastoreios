import Foundation
@preconcurrency import CallKit
@preconcurrency import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Intégration Native iOS CallKit + PushKit VoIP (`ChatMeCallKitManager.swift` • Swift 6)
// Affiche le vrai écran d'appel plein écran iOS même lorsque l'iPhone est verrouillé (comme Snapchat / WhatsApp / FaceTime).

@MainActor
public final class ChatMeCallKitManager: NSObject {
    public static let shared = ChatMeCallKitManager()

    public var onAnswerCallFromSystem: (@MainActor (String) -> Void)?
    public var onEndOrDeclineCallFromSystem: (@MainActor (String, Bool) -> Void)?
    public var onMuteToggledFromSystem: (@MainActor (String, Bool) -> Void)?
    public var onAudioSessionActivated: (@MainActor () -> Void)?

    private let provider: CXProvider
    private let callController = CXCallController()
    private var uuidByCallId: [String: UUID] = [:]
    private var callIdByUuid: [UUID: String] = [:]
    private var incomingPendingAnswerCallIds: Set<String> = []
    private var callKitRingingCallIds: Set<String> = []
    private var ringingMonitorTasks: [String: Task<Void, Never>] = [:]

    private override init() {
        let config = CXProviderConfiguration()
        config.supportsVideo = true
        config.maximumCallGroups = 1
        config.maximumCallsPerCallGroup = 1
        config.includesCallsInRecents = true
        config.supportedHandleTypes = [.generic, .emailAddress]
        #if canImport(UIKit)
        if let appIcon = UIImage(named: "EcoIconVipleChatMe") ?? UIImage(named: "AppIcon"),
           let png = appIcon.pngData() {
            config.iconTemplateImageData = png
        }
        #endif
        self.provider = CXProvider(configuration: config)
        super.init()
        self.provider.setDelegate(self, queue: .main)
    }

    public func isCallKitHandlingRingtone(for callId: String) -> Bool {
        callKitRingingCallIds.contains(callId)
    }

    /// Appelé de manière synchrone dès la réception d'un Push VoIP PushKit (écran verrouillé ou app fermée).
    /// Respecte l'obligation stricte d'Apple d'appeler `reportNewIncomingCall` avant la fin du callback PushKit.
    public func reportIncomingVoipPush(
        payload: [AnyHashable: Any],
        completion: @escaping @Sendable () -> Void
    ) {
        let rawCallId = (payload["callId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let callId = rawCallId.isEmpty ? UUID().uuidString : rawCallId
        let convId = (payload["conversationId"] as? Int)
            ?? (payload["conversationId"] as? String).flatMap(Int.init)
            ?? 0
        let callerId = (payload["callerId"] as? Int)
            ?? (payload["callerId"] as? String).flatMap(Int.init)
            ?? 0
        let callerName = (payload["callerName"] as? String) ?? "Contact ChatMe"
        let callerHandle = (payload["callerHandle"] as? String) ?? ""
        let callerAvatar = (payload["callerAvatarUrl"] as? String) ?? ""
        let isVideo = (payload["isVideo"] as? Bool)
            ?? ((payload["isVideo"] as? Int) == 1)
            ?? ((payload["isVideo"] as? String) == "true")
        let roomCode = (payload["visioRoomCode"] as? String) ?? ""
        let relayUrl = (payload["visioRelayWsUrl"] as? String)
            ?? (roomCode.isEmpty ? "" : "wss://chatme.viplenetwork.com/ws/visio?room=\(roomCode)&mode=\(isVideo ? "video" : "audio")")

        let callerUser = ChatMeUser(
            id: callerId,
            handle: callerHandle,
            displayName: callerName,
            avatarUrl: callerAvatar,
            isOnline: true,
            usesChatMe: true
        )

        let callRecord = ChatMeCallRecord(
            id: callId,
            conversationId: convId,
            peer: callerUser,
            caller: callerUser,
            callee: ChatMeViewModel.shared.me,
            isOutgoing: false,
            isVideo: isVideo,
            status: "ringing",
            visioRoomCode: roomCode,
            visioRelayWsUrl: relayUrl,
            startedAtUtc: ISO8601DateFormatter().string(from: Date()),
            durationSeconds: 0
        )

        if ChatMeViewModel.shared.activeCall == nil || ChatMeViewModel.shared.activeCall?.id == callId {
            ChatMeViewModel.shared.activeCall = callRecord
        }

        if let existingUuid = uuidByCallId[callId] {
            let upd = CXCallUpdate()
            upd.localizedCallerName = callerName
            upd.hasVideo = isVideo
            provider.reportCall(with: existingUuid, updated: upd)
            completion()
            return
        }

        let uuid = UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId
        incomingPendingAnswerCallIds.insert(callId)
        callKitRingingCallIds.insert(callId)

        let handleStr = !callerHandle.isEmpty ? "@\(callerHandle)" : callerName
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .generic, value: handleStr)
        update.localizedCallerName = callerName
        update.hasVideo = isVideo
        update.supportsGrouping = false
        update.supportsUngrouping = false
        update.supportsHolding = false
        update.supportsDTMF = false

        provider.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
            completion()
            Task { @MainActor in
                if error != nil {
                    self?.callKitRingingCallIds.remove(callId)
                    if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                        ChatMeCallTonePlayer.shared.playIncomingRingtone()
                    }
                } else {
                    self?.startRingingStateWatcher(callId: callId)
                }
            }
        }
    }

    /// Signale un appel entrant au système iOS (affiche l'écran natif d'appel + vraie sonnerie iPhone).
    public func reportIncomingCall(_ call: ChatMeCallRecord) {
        let callId = call.id
        guard !callId.isEmpty else { return }
        if uuidByCallId[callId] != nil { return }

        let uuid = UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId
        incomingPendingAnswerCallIds.insert(callId)

        let peer = call.peer ?? call.caller
        let displayName = peer?.displayName.isEmpty == false ? peer!.displayName : "Contact ChatMe"
        let handleValue = (peer?.handle.isEmpty == false ? "@\(peer!.handle)" : (peer?.email ?? displayName))

        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .generic, value: handleValue)
        update.localizedCallerName = displayName
        update.hasVideo = call.isVideo
        update.supportsGrouping = false
        update.supportsUngrouping = false
        update.supportsHolding = false
        update.supportsDTMF = false

        callKitRingingCallIds.insert(callId)
        provider.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
            Task { @MainActor in
                if error != nil {
                    self?.callKitRingingCallIds.remove(callId)
                    if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                        ChatMeCallTonePlayer.shared.playIncomingRingtone()
                    }
                } else {
                    self?.startRingingStateWatcher(callId: callId)
                }
            }
        }
    }

    /// Surveille en arrière-plan pendant la sonnerie si l'appelant raccroche avant réponse afin de couper CallKit immédiatement.
    private func startRingingStateWatcher(callId: String) {
        ringingMonitorTasks[callId]?.cancel()
        ringingMonitorTasks[callId] = Task { @MainActor [weak self] in
            ChatMeAPIClient.shared.ensureWebSocketConnected()
            for _ in 0..<32 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled, let self else { return }
                guard self.callKitRingingCallIds.contains(callId) else { return }

                if let res: ChatMeStartCallResponse = try? await ChatMeAPIClient.shared.getJSON("/calls/active", queryItems: [
                    URLQueryItem(name: "callId", value: callId)
                ]), res.ok {
                    if res.call == nil {
                        self.endCall(callId: callId, remoteEnded: true)
                        if ChatMeViewModel.shared.activeCall?.id == callId {
                            ChatMeViewModel.shared.activeCall = nil
                        }
                        return
                    }
                }
            }
        }
    }

    /// Déclare un appel sortant à CallKit afin que l'audio reste prioritaire et actif écran verrouillé.
    public func reportOutgoingCall(_ call: ChatMeCallRecord) {
        let callId = call.id
        guard !callId.isEmpty else { return }
        if uuidByCallId[callId] != nil { return }

        let uuid = UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId

        let peer = call.peer ?? call.callee
        let displayName = peer?.displayName.isEmpty == false ? peer!.displayName : "Contact ChatMe"
        let handleValue = (peer?.handle.isEmpty == false ? "@\(peer!.handle)" : (peer?.email ?? displayName))

        let handle = CXHandle(type: .generic, value: handleValue)
        let startAction = CXStartCallAction(call: uuid, handle: handle)
        startAction.isVideo = call.isVideo
        startAction.contactIdentifier = displayName

        let tx = CXTransaction(action: startAction)
        callController.request(tx) { [weak self] error in
            if error == nil {
                Task { @MainActor in
                    let upd = CXCallUpdate()
                    upd.localizedCallerName = displayName
                    upd.hasVideo = call.isVideo
                    self?.provider.reportCall(with: uuid, updated: upd)
                    self?.provider.reportOutgoingCall(with: uuid, startedConnectingAt: Date())
                }
            }
        }
    }

    /// Synchronise l'état « connecté » côté CallKit (quand le correspondant décroche ou que l'utilisateur accepte dans l'app).
    public func markCallConnected(callId: String, isOutgoing: Bool) {
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        guard let uuid = uuidByCallId[callId] else { return }
        if isOutgoing {
            provider.reportOutgoingCall(with: uuid, connectedAt: Date())
        } else {
            let answerAction = CXAnswerCallAction(call: uuid)
            callController.request(CXTransaction(action: answerAction)) { _ in }
        }
    }

    /// Termine ou annule un appel côté CallKit (arrête immédiatement la sonnerie système).
    public func endCall(callId: String, remoteEnded: Bool = false) {
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        guard let uuid = uuidByCallId.removeValue(forKey: callId) else { return }
        callIdByUuid.removeValue(forKey: uuid)

        if remoteEnded {
            provider.reportCall(with: uuid, endedAt: Date(), reason: .remoteEnded)
        } else {
            let endAction = CXEndCallAction(call: uuid)
            callController.request(CXTransaction(action: endAction)) { [weak self] err in
                if err != nil {
                    Task { @MainActor in
                        self?.provider.reportCall(with: uuid, endedAt: Date(), reason: .remoteEnded)
                    }
                }
            }
        }
    }

    private func handleReset() {
        for (_, t) in ringingMonitorTasks { t.cancel() }
        ringingMonitorTasks.removeAll()
        uuidByCallId.removeAll()
        callIdByUuid.removeAll()
        incomingPendingAnswerCallIds.removeAll()
        callKitRingingCallIds.removeAll()
        ChatMeCallTonePlayer.shared.stop()
    }

    private func handleAnswer(uuid: UUID) {
        guard let callId = callIdByUuid[uuid] else { return }
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        ChatMeCallTonePlayer.shared.stop()
        onAnswerCallFromSystem?(callId)
    }

    private func handleEnd(uuid: UUID) {
        guard let callId = callIdByUuid.removeValue(forKey: uuid) else { return }
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        uuidByCallId.removeValue(forKey: callId)
        callKitRingingCallIds.remove(callId)
        let wasUnansweredIncoming = incomingPendingAnswerCallIds.remove(callId) != nil
        ChatMeCallTonePlayer.shared.stop()
        onEndOrDeclineCallFromSystem?(callId, wasUnansweredIncoming)
    }

    private func handleMute(uuid: UUID, isMuted: Bool) {
        guard let callId = callIdByUuid[uuid] else { return }
        onMuteToggledFromSystem?(callId, isMuted)
    }
}

extension ChatMeCallKitManager: CXProviderDelegate {
    nonisolated public func providerDidReset(_ provider: CXProvider) {
        Task { @MainActor in
            self.handleReset()
        }
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
        action.fulfill()
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        let uuid = action.callUUID
        action.fulfill()
        Task { @MainActor in
            self.handleAnswer(uuid: uuid)
        }
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        let uuid = action.callUUID
        action.fulfill()
        Task { @MainActor in
            self.handleEnd(uuid: uuid)
        }
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        let uuid = action.callUUID
        let muted = action.isMuted
        action.fulfill()
        Task { @MainActor in
            self.handleMute(uuid: uuid, isMuted: muted)
        }
    }

    nonisolated public func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        Task { @MainActor in
            self.onAudioSessionActivated?()
        }
    }

    nonisolated public func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        Task { @MainActor in
            ChatMeCallTonePlayer.shared.stop()
        }
    }
}
