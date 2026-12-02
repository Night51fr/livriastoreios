import Foundation
@preconcurrency import CallKit
@preconcurrency import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Intégration Native iOS CallKit (`ChatMeCallKitManager.swift` • Swift 6)
// Permet à Viple ChatMe de sonner exactement comme un vrai appel iPhone (écran natif, sonnerie système,
// vibration, Dynamic Island, maintien audio écran verrouillé et boutons Accepter / Refuser / Muet synchronisés).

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
        provider.reportNewIncomingCall(with: uuid, update: update) { error in
            if error != nil {
                Task { @MainActor in
                    self.callKitRingingCallIds.remove(callId)
                    // Repli automatique sur notre sonnerie synthétisée si CallKit est indisponible (ex. Simulateur)
                    if ChatMeViewModel.shared.activeCall?.id == callId && ChatMeViewModel.shared.activeCall?.status == "ringing" {
                        ChatMeCallTonePlayer.shared.playIncomingRingtone()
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
        uuidByCallId.removeAll()
        callIdByUuid.removeAll()
        incomingPendingAnswerCallIds.removeAll()
        callKitRingingCallIds.removeAll()
        ChatMeCallTonePlayer.shared.stop()
    }

    private func handleAnswer(uuid: UUID) {
        guard let callId = callIdByUuid[uuid] else { return }
        callKitRingingCallIds.remove(callId)
        incomingPendingAnswerCallIds.remove(callId)
        ChatMeCallTonePlayer.shared.stop()
        onAnswerCallFromSystem?(callId)
    }

    private func handleEnd(uuid: UUID) {
        guard let callId = callIdByUuid.removeValue(forKey: uuid) else { return }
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
