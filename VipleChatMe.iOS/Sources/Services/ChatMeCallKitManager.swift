import Foundation
@preconcurrency import CallKit
@preconcurrency import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Intégration Native iOS CallKit + PushKit VoIP (`ChatMeCallKitManager.swift` • Swift 6)
// Gère l'écran d'appel natif iOS (écran verrouillé & bannière) et respecte strictement le cycle de vie AVAudioSession imposé par CallKit.

private final class CallKitAudioRoutingBox: @unchecked Sendable {
    private let lock = NSLock()
    private var isVideoByUuid: [UUID: Bool] = [:]
    private var activeFlag: Bool = false
    private var activeCount: Int = 0

    func register(uuid: UUID, isVideo: Bool) {
        lock.lock()
        isVideoByUuid[uuid] = isVideo
        activeCount = isVideoByUuid.count
        lock.unlock()
    }

    func unregister(uuid: UUID) {
        lock.lock()
        isVideoByUuid.removeValue(forKey: uuid)
        activeCount = isVideoByUuid.count
        if activeCount == 0 { activeFlag = false }
        lock.unlock()
    }

    func clearAll() {
        lock.lock()
        isVideoByUuid.removeAll()
        activeCount = 0
        activeFlag = false
        lock.unlock()
    }

    func isVideo(for uuid: UUID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return isVideoByUuid[uuid] ?? false
    }

    func setAudioSessionActive(_ active: Bool) {
        lock.lock()
        activeFlag = active
        lock.unlock()
    }

    var isAudioSessionActive: Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeFlag
    }

    var hasAnyCallKitCall: Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeCount > 0
    }
}

@MainActor
public final class ChatMeCallKitManager: NSObject {
    public static let shared = ChatMeCallKitManager()
    nonisolated private static let routingBox = CallKitAudioRoutingBox()

    public var onAnswerCallFromSystem: (@MainActor (String) -> Void)?
    public var onEndOrDeclineCallFromSystem: (@MainActor (String, Bool) -> Void)?
    public var onMuteToggledFromSystem: (@MainActor (String, Bool) -> Void)?
    public var onAudioSessionActivated: (@MainActor () -> Void)?

    public private(set) var isCallKitAudioActive: Bool = false

    private let provider: CXProvider
    private let callController = CXCallController()
    private var uuidByCallId: [String: UUID] = [:]
    private var callIdByUuid: [UUID: String] = [:]
    private var callRecordsByCallId: [String: ChatMeCallRecord] = [:]
    private var incomingPendingAnswerCallIds: Set<String> = []
    private var callKitRingingCallIds: Set<String> = []
    private var answeredInAppCallIds: Set<String> = []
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

    nonisolated public static var isAudioSessionCurrentlyActive: Bool {
        routingBox.isAudioSessionActive
    }

    nonisolated public static var hasActiveManagedCall: Bool {
        routingBox.hasAnyCallKitCall
    }

    public func isCallKitHandlingRingtone(for callId: String) -> Bool {
        callKitRingingCallIds.contains(callId)
    }

    public func hasCallKitCall(for callId: String) -> Bool {
        uuidByCallId[callId] != nil
    }

    /// Configure AVAudioSession AVANT action.fulfill() sans appeler setActive(true), conformément aux exigences Apple CallKit.
    nonisolated public static func configureAudioSessionForCallKit(defaultToSpeaker: Bool) {
        let session = AVAudioSession.sharedInstance()
        // En mode .voiceChat full-duplex, utiliser exclusivement .allowBluetoothHFP (sans .allowBluetoothA2DP qui perturbe certains casques HFP)
        var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP]
        let hasHeadset = session.currentRoute.outputs.contains {
            switch $0.portType {
            case .bluetoothHFP, .bluetoothLE, .bluetoothA2DP, .headphones, .headsetMic, .carAudio, .usbAudio:
                return true
            default:
                return false
            }
        }
        if defaultToSpeaker && !hasHeadset {
            options.insert(.defaultToSpeaker)
        }
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
        try? session.setPreferredSampleRate(48_000)
        try? session.setPreferredIOBufferDuration(0.02)
    }

    /// Appelé de manière synchrone dès la réception d'un Push VoIP PushKit (écran verrouillé ou app fermée).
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
            || ((payload["isVideo"] as? String) == "true")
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

        // Force l'initialisation immédiate de ChatMeViewModel.shared (et de ses callbacks CallKit)
        // même lorsque l'iPhone est réveillé à froid par PushKit VoIP écran verrouillé sans scène SwiftUI.
        let vm = ChatMeViewModel.shared
        callRecordsByCallId[callId] = callRecord

        if vm.activeCall == nil || vm.activeCall?.id == callId {
            vm.activeCall = callRecord
            vm.startCallStateSyncLoop(for: callId)
        }

        // Si le push ne contenait pas encore le code de salon Visio, l'enrichir immédiatement pendant la sonnerie
        if roomCode.isEmpty {
            Task { @MainActor [weak self] in
                if let res: ChatMeStartCallResponse = try? await ChatMeAPIClient.shared.getJSON("/calls/active", queryItems: [
                    URLQueryItem(name: "callId", value: callId)
                ]), res.ok, var srvCall = res.call {
                    if srvCall.peer == nil { srvCall.peer = srvCall.caller }
                    self?.callRecordsByCallId[callId] = srvCall
                    if ChatMeViewModel.shared.activeCall?.id == callId {
                        ChatMeViewModel.shared.activeCall = srvCall
                    }
                }
            }
        }

        // IMPORTANT Apple PushKit iOS 13-18 : tout callback VoIP DOIT invoquer provider.reportNewIncomingCall avant completion(),
        // sinon callservicesd tue immédiatement le processus. Si le même callId avait déjà un UUID pré-enregistré via WebSocket,
        // réutiliser cet UUID dans reportNewIncomingCall satisfait l'exigence système sans dupliquer l'appel.
        let uuid = uuidByCallId[callId] ?? UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId
        Self.routingBox.register(uuid: uuid, isVideo: isVideo)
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
                if let nsErr = error as NSError? {
                    // Si l'UUID existait déjà dans CallKit (code 3 = callUUIDAlreadyExists), ne pas annuler l'appel actif !
                    let alreadyExists = (nsErr.domain == CXErrorDomainIncomingCall && nsErr.code == CXErrorCodeIncomingCallError.callUUIDAlreadyExists.rawValue)
                    if !alreadyExists {
                        self?.callKitRingingCallIds.remove(callId)
                        self?.uuidByCallId.removeValue(forKey: callId)
                        self?.callIdByUuid.removeValue(forKey: uuid)
                        Self.routingBox.unregister(uuid: uuid)
                        if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                            ChatMeCallTonePlayer.shared.playIncomingRingtone()
                        }
                    } else {
                        self?.startRingingStateWatcher(callId: callId)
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
        _ = ChatMeViewModel.shared
        callRecordsByCallId[callId] = call
        if uuidByCallId[callId] != nil { return }

        let uuid = UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId
        Self.routingBox.register(uuid: uuid, isVideo: call.isVideo)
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
                if let nsErr = error as NSError? {
                    // Si l'UUID existait déjà dans CallKit (code 3 = callUUIDAlreadyExists), ne pas annuler l'appel actif !
                    let alreadyExists = (nsErr.domain == CXErrorDomainIncomingCall && nsErr.code == CXErrorCodeIncomingCallError.callUUIDAlreadyExists.rawValue)
                    if !alreadyExists {
                        self?.callKitRingingCallIds.remove(callId)
                        self?.uuidByCallId.removeValue(forKey: callId)
                        self?.callIdByUuid.removeValue(forKey: uuid)
                        Self.routingBox.unregister(uuid: uuid)
                        if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                            ChatMeCallTonePlayer.shared.playIncomingRingtone()
                        }
                    } else {
                        self?.startRingingStateWatcher(callId: callId)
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
            for _ in 0..<45 {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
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

    /// Déclare un appel sortant à CallKit afin que l'audio reste prioritaire et actif même écran verrouillé.
    public func reportOutgoingCall(_ call: ChatMeCallRecord) {
        let callId = call.id
        guard !callId.isEmpty else { return }
        if uuidByCallId[callId] != nil { return }

        let uuid = UUID()
        uuidByCallId[callId] = uuid
        callIdByUuid[uuid] = callId
        Self.routingBox.register(uuid: uuid, isVideo: call.isVideo)

        let peer = call.peer ?? call.callee
        let displayName = peer?.displayName.isEmpty == false ? peer!.displayName : "Contact ChatMe"
        let handleValue = (peer?.handle.isEmpty == false ? "@\(peer!.handle)" : (peer?.email ?? displayName))

        let handle = CXHandle(type: .generic, value: handleValue)
        let startAction = CXStartCallAction(call: uuid, handle: handle)
        startAction.isVideo = call.isVideo
        startAction.contactIdentifier = displayName

        let tx = CXTransaction(action: startAction)
        callController.request(tx) { [weak self] error in
            Task { @MainActor in
                guard let self else { return }
                if error == nil {
                    let upd = CXCallUpdate()
                    upd.localizedCallerName = displayName
                    upd.hasVideo = call.isVideo
                    self.provider.reportCall(with: uuid, updated: upd)
                    self.provider.reportOutgoingCall(with: uuid, startedConnectingAt: Date())
                } else {
                    self.uuidByCallId.removeValue(forKey: callId)
                    self.callIdByUuid.removeValue(forKey: uuid)
                    Self.routingBox.unregister(uuid: uuid)
                    if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                        ChatMeCallTonePlayer.shared.playOutgoingRingback(speaker: call.isVideo)
                    }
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
            answeredInAppCallIds.insert(callId)
            let answerAction = CXAnswerCallAction(call: uuid)
            callController.request(CXTransaction(action: answerAction)) { _ in }
        }
    }

    public func cachedCallRecord(for callId: String) -> ChatMeCallRecord? {
        callRecordsByCallId[callId]
    }

    public func updateCachedCallRecord(_ call: ChatMeCallRecord) {
        guard !call.id.isEmpty else { return }
        callRecordsByCallId[call.id] = call
    }

    /// Synchronise le bouton Muet de l'application vers l'interface système CallKit / Dynamic Island.
    public func setMutedFromApp(callId: String, muted: Bool) {
        guard let uuid = uuidByCallId[callId] else { return }
        let muteAction = CXSetMutedCallAction(call: uuid, muted: muted)
        callController.request(CXTransaction(action: muteAction)) { _ in }
    }

    /// Termine ou annule un appel côté CallKit (arrête immédiatement la sonnerie système).
    public func endCall(callId: String, remoteEnded: Bool = false) {
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        answeredInAppCallIds.remove(callId)
        callRecordsByCallId.removeValue(forKey: callId)
        guard let uuid = uuidByCallId.removeValue(forKey: callId) else { return }
        callIdByUuid.removeValue(forKey: uuid)
        Self.routingBox.unregister(uuid: uuid)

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
        callRecordsByCallId.removeAll()
        incomingPendingAnswerCallIds.removeAll()
        callKitRingingCallIds.removeAll()
        answeredInAppCallIds.removeAll()
        isCallKitAudioActive = false
        Self.routingBox.clearAll()
        ChatMeCallTonePlayer.shared.stop()
        ChatMeVisioCallEngine.shared.disconnect(deactivateAudioSession: false)
    }

    private func handleAnswer(uuid: UUID) {
        guard let callId = callIdByUuid[uuid] else { return }
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        ChatMeCallTonePlayer.shared.stop()
        if answeredInAppCallIds.remove(callId) != nil {
            return
        }
        // Restaure immédiatement activeCall depuis le cache CallKit si nécessaire afin d'armer
        // le pipeline audio et le WebSocket AVANT que CallKit n'invoque provider(_:didActivate:).
        let vm = ChatMeViewModel.shared
        if vm.activeCall?.id != callId, let cached = callRecordsByCallId[callId] {
            vm.activeCall = cached
        } else if vm.activeCall?.visioRoomCode.isEmpty == true,
                  let cached = callRecordsByCallId[callId],
                  !cached.visioRoomCode.isEmpty {
            vm.activeCall = cached
        }
        onAnswerCallFromSystem?(callId)
    }

    private func handleEnd(uuid: UUID) {
        Self.routingBox.unregister(uuid: uuid)
        guard let callId = callIdByUuid.removeValue(forKey: uuid) else { return }
        ringingMonitorTasks.removeValue(forKey: callId)?.cancel()
        uuidByCallId.removeValue(forKey: callId)
        callRecordsByCallId.removeValue(forKey: callId)
        callKitRingingCallIds.remove(callId)
        answeredInAppCallIds.remove(callId)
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
        if Thread.isMainThread {
            MainActor.assumeIsolated { self.handleReset() }
        } else {
            Task { @MainActor in self.handleReset() }
        }
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
        Self.configureAudioSessionForCallKit(defaultToSpeaker: action.isVideo)
        action.fulfill()
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        let uuid = action.callUUID
        let isVid = Self.routingBox.isVideo(for: uuid)
        // 1. Configurer AVAudioSession AVANT action.fulfill() (sans setActive)
        Self.configureAudioSessionForCallKit(defaultToSpeaker: isVid)
        // 2. Armer de manière SYNCHRONE le moteur Visio + WebSocket sur le MainThread AVANT fulfill()
        //    pour que provider(_:didActivate:) trouve immédiatement le pipeline audio prêt, même hors de l'application !
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                self.handleAnswer(uuid: uuid)
            }
        } else {
            DispatchQueue.main.sync {
                MainActor.assumeIsolated {
                    self.handleAnswer(uuid: uuid)
                }
            }
        }
        // 3. Notifier CallKit : iOS active alors la session audio et appelle provider(_:didActivate:)
        action.fulfill()
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        let uuid = action.callUUID
        action.fulfill()
        if Thread.isMainThread {
            MainActor.assumeIsolated { self.handleEnd(uuid: uuid) }
        } else {
            Task { @MainActor in self.handleEnd(uuid: uuid) }
        }
    }

    nonisolated public func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        let uuid = action.callUUID
        let muted = action.isMuted
        action.fulfill()
        if Thread.isMainThread {
            MainActor.assumeIsolated { self.handleMute(uuid: uuid, isMuted: muted) }
        } else {
            Task { @MainActor in self.handleMute(uuid: uuid, isMuted: muted) }
        }
    }

    nonisolated public func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        Self.routingBox.setAudioSessionActive(true)
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                self.isCallKitAudioActive = true
                self.onAudioSessionActivated?()
                ChatMeVisioCallEngine.shared.handleCallKitAudioSessionActivated()
            }
        } else {
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self.isCallKitAudioActive = true
                    self.onAudioSessionActivated?()
                    ChatMeVisioCallEngine.shared.handleCallKitAudioSessionActivated()
                }
            }
        }
    }

    nonisolated public func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        Self.routingBox.setAudioSessionActive(false)
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                self.isCallKitAudioActive = false
                ChatMeCallTonePlayer.shared.stop()
                ChatMeVisioCallEngine.shared.handleCallKitAudioSessionDeactivated()
            }
        } else {
            Task { @MainActor in
                self.isCallKitAudioActive = false
                ChatMeCallTonePlayer.shared.stop()
                ChatMeVisioCallEngine.shared.handleCallKitAudioSessionDeactivated()
            }
        }
    }
}
