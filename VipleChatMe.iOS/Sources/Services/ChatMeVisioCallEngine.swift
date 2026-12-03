import Foundation
@preconcurrency import AVFoundation
@preconcurrency import AVFAudio
import Combine
#if canImport(UIKit)
import UIKit
import CoreImage
#endif
#if canImport(ReplayKit)
@preconcurrency import ReplayKit
#endif

// MARK: - Moteur d'Appel « Viple Visio » Transparent en Coulisse (`ChatMeVisioCallEngine.swift` • Swift 6)

@MainActor
public final class ChatMeVisioCallEngine: ObservableObject {
    public static let shared = ChatMeVisioCallEngine()

    @Published public private(set) var isRelayConnected: Bool = false
    @Published public private(set) var peerJoinedRoom: Bool = false
    @Published public private(set) var peerVideoEnabled: Bool = true
    @Published public private(set) var peerAudioMuted: Bool = false
    @Published public private(set) var localAudioLevel: Float = 0
    @Published public private(set) var remoteAudioLevel: Float = 0
    @Published public var isMuted: Bool = false
    @Published public var isSpeakerOn: Bool = false
    @Published public var isCameraEnabled: Bool = true
    @Published public var useFrontCamera: Bool = true
    @Published public private(set) var isScreenSharing: Bool = false

    #if canImport(UIKit)
    @Published public private(set) var remoteVideoFrame: UIImage? = nil
    #endif

    public var onPeerHangup: (@MainActor () -> Void)?
    public var onRemotePeerConfirmedLive: (@MainActor () -> Void)?

    private let voipWebSocketSession: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.networkServiceType = .voip
        cfg.shouldUseExtendedBackgroundIdleMode = true
        cfg.waitsForConnectivity = false
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 0
        return URLSession(configuration: cfg)
    }()

    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveLoopTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var connectFlowTask: Task<Void, Never>?
    private var callKitWatchdogTask: Task<Void, Never>?
    private var activeRoomCode: String = ""
    private var activeRelayBaseWS: String = ""
    private var activeCallIsVideo: Bool = false
    private var shouldStayConnected: Bool = false
    private var audioStreamingRequested: Bool = false
    private var isVideoActive: Bool = false

    #if canImport(UIKit)
    public let cameraCaptureBox = VisioCameraCaptureBox()
    #endif
    #if canImport(UIKit) && canImport(ReplayKit)
    private let screenShareBox = VisioScreenShareBox()
    #endif
    private let audioStreamBox = VisioAudioStreamBox()

    public init() {}

    /// Pré-connecte immédiatement le canal WebSocket `/ws/visio` dès le lancement d'un appel sortant (pendant la sonnerie)
    /// afin de détecter instantanément l'arrivée du destinataire et de démarrer l'audio sans latence au décrochage.
    public func prepareOutgoingSignaling(for call: ChatMeCallRecord) {
        let room = call.visioRoomCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !room.isEmpty else { return }

        if activeRoomCode != room {
            disconnect(deactivateAudioSession: false)
        }

        self.isMuted = false
        self.isSpeakerOn = call.isVideo
        self.isCameraEnabled = call.isVideo
        self.useFrontCamera = true
        self.activeCallIsVideo = call.isVideo
        self.isVideoActive = call.isVideo
        self.activeRoomCode = room
        self.activeRelayBaseWS = call.visioRelayWsUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ChatMeAPIClient.shared.visioRelayBaseURL
            : call.visioRelayWsUrl
        self.shouldStayConnected = true
        self.audioStreamingRequested = false

        if webSocketTask == nil {
            openRelayWebSocket()
        }

        if call.isVideo {
            startLocalCameraPreview(front: true)
        }

        // Si CallKit a déjà activé la session audio (ou si CallKit n'est pas utilisé), lancer la tonalité de retour d'appel
        if ChatMeCallKitManager.isAudioSessionCurrentlyActive || !ChatMeCallKitManager.hasActiveManagedCall {
            ChatMeCallTonePlayer.shared.playOutgoingRingback(speaker: call.isVideo)
        }
    }

    /// Démarre uniquement l'aperçu caméra local pendant la sonnerie sortante (avant décrochage).
    public func startLocalCameraPreview(front: Bool) {
        self.useFrontCamera = front
        self.isVideoActive = true
        #if canImport(UIKit)
        Task { @MainActor [weak self] in
            guard let self else { return }
            let granted = await Self.requestCameraPermissionIfNeeded()
            guard granted, self.isVideoActive else { return }
            self.cameraCaptureBox.start(front: self.useFrontCamera)
        }
        #endif
    }

    public func stopLocalCameraPreview() {
        #if canImport(UIKit)
        cameraCaptureBox.stop()
        #endif
    }

    public func connectIfNeeded(
        for call: ChatMeCallRecord,
        muted: Bool? = nil,
        speakerOn: Bool? = nil,
        videoEnabled: Bool? = nil,
        frontCamera: Bool? = nil
    ) {
        let room = call.visioRoomCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !room.isEmpty else { return }

        let isNewRoom = (activeRoomCode != room)
        if isNewRoom {
            disconnect(deactivateAudioSession: false)
            self.isMuted = muted ?? false
            self.isSpeakerOn = speakerOn ?? call.isVideo
            self.isCameraEnabled = videoEnabled ?? call.isVideo
            self.useFrontCamera = frontCamera ?? true
        } else {
            if let muted { self.isMuted = muted }
            if let speakerOn { self.isSpeakerOn = speakerOn }
            if let videoEnabled { self.isCameraEnabled = videoEnabled }
            if let frontCamera { self.useFrontCamera = frontCamera }
        }

        self.activeCallIsVideo = call.isVideo
        self.isVideoActive = call.isVideo && self.isCameraEnabled
        self.activeRoomCode = room
        self.activeRelayBaseWS = call.visioRelayWsUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ChatMeAPIClient.shared.visioRelayBaseURL
            : call.visioRelayWsUrl

        // Arrêter immédiatement toute sonnerie ou tonalité d'attente avant le flux vocal bidirectionnel
        ChatMeCallTonePlayer.shared.stop()

        if shouldStayConnected && audioStreamingRequested && webSocketTask != nil && !isNewRoom {
            updateMediaState(muted: self.isMuted, videoEnabled: self.isVideoActive, frontCamera: self.useFrontCamera)
            setSpeaker(self.isSpeakerOn)
            audioStreamBox.ensureRunning(speakerphoneOn: self.isSpeakerOn)
            return
        }

        shouldStayConnected = true
        audioStreamingRequested = true

        // 1. Armer SYNCHRONEMENT les paramètres audio et le WebSocket VoIP AVANT toute suspension async,
        //    afin que `provider(_:didActivate:)` de CallKit trouve toujours `onCapturedPacket` prêt
        //    même lorsque l'appel est accepté hors de l'application (écran verrouillé / bannière iOS).
        let packetHandler: @Sendable (Data?, Float) -> Void = { [weak self] packet, level in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.localAudioLevel = level
                guard self.shouldStayConnected, self.audioStreamingRequested, !self.isMuted, let packet, let task = self.webSocketTask else { return }
                try? await task.send(.data(packet))
            }
        }

        let syncMicGranted = Self.isMicrophoneAlreadyGrantedSynchronously()
        self.audioStreamBox.setMuted(self.isMuted)
        self.audioStreamBox.prepareParameters(
            speakerphoneOn: self.isSpeakerOn,
            captureMic: syncMicGranted,
            onCapturedPacket: packetHandler
        )

        if webSocketTask == nil {
            openRelayWebSocket()
        } else {
            sendMediaStateJSON()
        }

        if !ChatMeCallKitManager.hasActiveManagedCall || ChatMeCallKitManager.isAudioSessionCurrentlyActive {
            self.audioStreamBox.startPreparedPipeline(allowDirectSessionActivation: !ChatMeCallKitManager.hasActiveManagedCall)
        } else {
            self.callKitWatchdogTask?.cancel()
            self.callKitWatchdogTask = Task { @MainActor [weak self] in
                for waitNs in [950_000_000 as UInt64, 1_900_000_000 as UInt64] {
                    try? await Task.sleep(nanoseconds: waitNs)
                    guard !Task.isCancelled, let self, self.shouldStayConnected, self.audioStreamingRequested else { return }
                    if self.audioStreamBox.isEngineActivelyRunning { return }
                    if ChatMeCallKitManager.isAudioSessionCurrentlyActive || !ChatMeCallKitManager.hasActiveManagedCall {
                        self.audioStreamBox.startPreparedPipeline(allowDirectSessionActivation: !ChatMeCallKitManager.hasActiveManagedCall)
                    }
                }
            }
        }

        // 2. Permissions asynchrones éventuelles & démarrage caméra uniquement si l'app est au premier plan (.active)
        connectFlowTask?.cancel()
        connectFlowTask = Task { @MainActor [weak self] in
            guard let self, self.shouldStayConnected, self.activeRoomCode == room else { return }

            #if canImport(UIKit)
            let appIsActive = (UIApplication.shared.applicationState == .active)
            #else
            let appIsActive = true
            #endif

            if !syncMicGranted && appIsActive {
                let newlyGranted = await Self.requestMicrophonePermissionIfNeeded()
                guard !Task.isCancelled, self.shouldStayConnected, self.activeRoomCode == room else { return }
                if newlyGranted {
                    self.audioStreamBox.updateMicCapturePermission(true)
                }
            }

            if self.webSocketTask == nil {
                self.openRelayWebSocket()
            }

            #if canImport(UIKit)
            self.cameraCaptureBox.onCapturedJPEGFrame = { [weak self] jpegData in
                Task { @MainActor [weak self] in
                    guard let self,
                          self.shouldStayConnected,
                          self.audioStreamingRequested,
                          self.isVideoActive,
                          !self.isScreenSharing,
                          let task = self.webSocketTask else { return }
                    var packet = Data(capacity: 1 + jpegData.count)
                    packet.append(0x02)
                    packet.append(jpegData)
                    try? await task.send(.data(packet))
                }
            }
            if self.isVideoActive && appIsActive {
                let camGranted = await Self.requestCameraPermissionIfNeeded()
                guard !Task.isCancelled, self.shouldStayConnected, self.activeRoomCode == room else { return }
                if camGranted && UIApplication.shared.applicationState == .active {
                    self.cameraCaptureBox.start(front: self.useFrontCamera)
                }
            }
            #endif
        }
    }

    // MARK: - Partage d'Écran Temps Réel (Sans Crash d'Isolation `@MainActor` Swift 6)

    public func toggleScreenSharing() {
        if isScreenSharing {
            stopScreenSharing()
        } else {
            startScreenSharing()
        }
    }

    public func startScreenSharing() {
        #if canImport(UIKit) && canImport(ReplayKit)
        guard UIApplication.shared.applicationState == .active else { return }
        screenShareBox.start(
            onFrameJPEG: { [weak self] jpegData in
                Task { @MainActor [weak self] in
                    guard let self,
                          self.shouldStayConnected,
                          self.isScreenSharing,
                          let task = self.webSocketTask else { return }
                    var packet = Data(capacity: 1 + jpegData.count)
                    packet.append(0x02)
                    packet.append(jpegData)
                    try? await task.send(.data(packet))
                }
            },
            onStateChanged: { [weak self] active, errorMsg in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isScreenSharing = active
                    self.sendMediaStateJSON()
                    if let errorMsg, !errorMsg.isEmpty {
                        ChatMeViewModel.shared.showToast(errorMsg)
                    }
                }
            }
        )
        #endif
    }

    public func stopScreenSharing() {
        #if canImport(UIKit) && canImport(ReplayKit)
        screenShareBox.stop()
        #endif
        if isScreenSharing {
            isScreenSharing = false
            sendMediaStateJSON()
        }
    }

    /// Appelé dès que CallKit notifie `provider(_:didActivate: audioSession)`.
    public func handleCallKitAudioSessionActivated() {
        callKitWatchdogTask?.cancel()
        callKitWatchdogTask = nil

        if shouldStayConnected && audioStreamingRequested {
            ChatMeCallTonePlayer.shared.stop()
            audioStreamBox.rebuildAndStartAfterCallKitActivation(speakerphoneOn: isSpeakerOn)
        } else if let call = ChatMeViewModel.shared.activeCall,
                  call.isOutgoing,
                  call.status == "ringing" {
            ChatMeCallTonePlayer.shared.playOutgoingRingback(speaker: isSpeakerOn)
        }
    }

    public func handleCallKitAudioSessionDeactivated() {
        audioStreamBox.stop()
    }

    public func setSpeaker(_ enabled: Bool) {
        self.isSpeakerOn = enabled
        audioStreamBox.setSpeakerphone(enabled)
    }

    public func reactivateAudioIfConnected() {
        guard shouldStayConnected, audioStreamingRequested else { return }
        if webSocketTask == nil {
            openRelayWebSocket()
        }
        audioStreamBox.ensureRunning(speakerphoneOn: isSpeakerOn)
        #if canImport(UIKit)
        if isVideoActive && !isScreenSharing && UIApplication.shared.applicationState == .active {
            Task { @MainActor [weak self] in
                guard let self else { return }
                if await Self.requestCameraPermissionIfNeeded(), self.isVideoActive, !self.isScreenSharing {
                    self.cameraCaptureBox.start(front: self.useFrontCamera)
                }
            }
        }
        #endif
    }

    public func updateMediaState(muted: Bool, videoEnabled: Bool, frontCamera: Bool) {
        self.isMuted = muted
        self.isCameraEnabled = videoEnabled
        self.isVideoActive = activeCallIsVideo && videoEnabled
        self.useFrontCamera = frontCamera
        audioStreamBox.setMuted(muted)
        #if canImport(UIKit)
        if self.isVideoActive {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let ok = await Self.requestCameraPermissionIfNeeded()
                if ok && self.isVideoActive {
                    self.cameraCaptureBox.start(front: self.useFrontCamera)
                }
            }
        } else {
            cameraCaptureBox.stop()
        }
        #endif
        sendMediaStateJSON()
    }

    public func disconnect(deactivateAudioSession: Bool = true) {
        shouldStayConnected = false
        audioStreamingRequested = false
        connectFlowTask?.cancel()
        connectFlowTask = nil
        callKitWatchdogTask?.cancel()
        callKitWatchdogTask = nil
        receiveLoopTask?.cancel()
        receiveLoopTask = nil
        pingTask?.cancel()
        pingTask = nil

        if let ws = webSocketTask {
            webSocketTask = nil
            #if canImport(UIKit)
            let inBg = UIApplication.shared.applicationState != .active
            #else
            let inBg = false
            #endif
            if inBg || ws.state != .running {
                (ws as URLSessionTask).cancel()
            } else {
                Task {
                    try? await ws.send(.string("{\"type\":\"hangup\"}"))
                    ws.cancel(with: .normalClosure, reason: nil)
                }
            }
        }
        activeRoomCode = ""
        isRelayConnected = false
        peerJoinedRoom = false
        localAudioLevel = 0
        remoteAudioLevel = 0
        #if canImport(UIKit) && canImport(ReplayKit)
        screenShareBox.stop()
        #endif
        isScreenSharing = false
        #if canImport(UIKit)
        remoteVideoFrame = nil
        cameraCaptureBox.stop()
        #endif
        audioStreamBox.stop()
        if deactivateAudioSession && !ChatMeCallKitManager.hasActiveManagedCall {
            try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
        }
    }

    private func openRelayWebSocket() {
        guard shouldStayConnected,
              !activeRoomCode.isEmpty,
              let token = ChatMeAPIClient.shared.bearerToken, !token.isEmpty else { return }

        guard var comps = URLComponents(string: activeRelayBaseWS) else { return }
        var items = comps.queryItems ?? []
        if !items.contains(where: { $0.name == "room" }) {
            items.append(URLQueryItem(name: "room", value: activeRoomCode))
        }
        items.removeAll { $0.name == "mode" || $0.name == "token" }
        items.append(URLQueryItem(name: "mode", value: activeCallIsVideo ? "video" : "audio"))
        items.append(URLQueryItem(name: "token", value: token))
        comps.queryItems = items
        guard let wsURL = comps.url else { return }

        var req = URLRequest(url: wsURL)
        req.networkServiceType = .voip
        ChatMeAPIClient.shared.applyHeaders(to: &req)

        #if canImport(UIKit)
        var bgHandshakeTask: UIBackgroundTaskIdentifier = .invalid
        bgHandshakeTask = UIApplication.shared.beginBackgroundTask(withName: "ChatMeVisioWSConnect") {
            if bgHandshakeTask != .invalid {
                UIApplication.shared.endBackgroundTask(bgHandshakeTask)
                bgHandshakeTask = .invalid
            }
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            if bgHandshakeTask != .invalid {
                UIApplication.shared.endBackgroundTask(bgHandshakeTask)
                bgHandshakeTask = .invalid
            }
        }
        #endif

        let ws = voipWebSocketSession.webSocketTask(with: req)
        self.webSocketTask = ws
        ws.resume()
        self.isRelayConnected = true

        receiveLoopTask?.cancel()
        receiveLoopTask = Task { @MainActor [weak self] in
            await self?.receiveLoop(task: ws)
        }

        pingTask?.cancel()
        pingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 8_000_000_000)
                guard let self, self.shouldStayConnected, let task = self.webSocketTask else { break }
                try? await task.send(.string("{\"type\":\"ping\"}"))
            }
        }

        sendMediaStateJSON()
    }

    private func sendMediaStateJSON() {
        guard let ws = webSocketTask else { return }
        let payload: [String: Any] = [
            "type": "media_state",
            "audioMuted": isMuted,
            "videoEnabled": isVideoActive || isScreenSharing
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let text = String(data: data, encoding: .utf8) {
            Task { try? await ws.send(.string(text)) }
        }
    }

    private func notePeerConfirmedLive() {
        if !peerJoinedRoom {
            peerJoinedRoom = true
        }
        onRemotePeerConfirmedLive?()
    }

    private func receiveLoop(task: URLSessionWebSocketTask) async {
        while !Task.isCancelled, self.webSocketTask === task, shouldStayConnected {
            do {
                let message = try await task.receive()
                switch message {
                case .data(let raw):
                    // Protocole binaire serveur Viple Visio (ChatMeVisioBridgeService) :
                    // [0] = kind (0x01 PCM16 16kHz mono, 0x02 JPEG caméra)
                    // [1..4] = UInt32 Little-Endian slotId de l'émetteur
                    // [5..] = payload média brut
                    guard raw.count > 5 else { continue }
                    let kindByte = raw[raw.startIndex]
                    if kindByte == 0x01 {
                        let lvl = audioStreamBox.enqueueRemotePCM16(from: raw, payloadOffset: 5)
                        self.remoteAudioLevel = lvl
                        notePeerConfirmedLive()
                    } else if kindByte == 0x02 {
                        #if canImport(UIKit)
                        let jpegPayload = Data(raw.dropFirst(5))
                        if let img = UIImage(data: jpegPayload) {
                            self.remoteVideoFrame = img
                            self.peerVideoEnabled = true
                            notePeerConfirmedLive()
                        }
                        #endif
                    }

                case .string(let text):
                    guard let data = text.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let type = obj["type"] as? String else { continue }

                    switch type {
                    case "welcome":
                        let distinct = (obj["distinctUsers"] as? Int) ?? 0
                        if let peers = obj["peers"] as? [[String: Any]], !peers.isEmpty {
                            if let first = peers.first {
                                if let m = first["audioMuted"] as? Bool { peerAudioMuted = m }
                                if let v = first["videoEnabled"] as? Bool { peerVideoEnabled = v }
                            }
                            notePeerConfirmedLive()
                        } else if distinct >= 2 {
                            notePeerConfirmedLive()
                        }
                    case "call_live":
                        let distinct = (obj["distinctUsers"] as? Int) ?? 2
                        if distinct >= 2 {
                            notePeerConfirmedLive()
                        }
                    case "pong":
                        if let distinct = obj["distinctUsers"] as? Int, distinct >= 2 {
                            notePeerConfirmedLive()
                        }
                    case "room_joined":
                        let count = (obj["participants"] as? Int) ?? 1
                        if count > 1 { notePeerConfirmedLive() }
                    case "peer_joined":
                        if let p = obj["peer"] as? [String: Any] {
                            if let m = p["audioMuted"] as? Bool { peerAudioMuted = m }
                            if let v = p["videoEnabled"] as? Bool { peerVideoEnabled = v }
                        }
                        notePeerConfirmedLive()
                        sendMediaStateJSON()
                    case "peer_left":
                        let rem = (obj["distinctUsers"] as? Int) ?? 1
                        if rem < 2 {
                            peerJoinedRoom = false
                            #if canImport(UIKit)
                            remoteVideoFrame = nil
                            #endif
                        }
                    case "peer_hangup", "hangup":
                        peerJoinedRoom = false
                        #if canImport(UIKit)
                        remoteVideoFrame = nil
                        #endif
                        onPeerHangup?()
                    case "peer_media_state", "media_state":
                        if let m = obj["audioMuted"] as? Bool { peerAudioMuted = m }
                        if let v = obj["videoEnabled"] as? Bool {
                            peerVideoEnabled = v
                            #if canImport(UIKit)
                            if !v { remoteVideoFrame = nil }
                            #endif
                        }
                    default:
                        break
                    }

                @unknown default:
                    break
                }
            } catch {
                break
            }
        }

        // Reconnexion automatique transparente si l'appel est toujours actif
        if shouldStayConnected, self.webSocketTask === task {
            self.webSocketTask = nil
            self.isRelayConnected = false
            try? await Task.sleep(nanoseconds: 900_000_000)
            if self.shouldStayConnected {
                self.openRelayWebSocket()
            }
        }
    }

    private static func isMicrophoneAlreadyGrantedSynchronously() -> Bool {
        if #available(iOS 17.0, *) {
            return AVAudioApplication.shared.recordPermission == .granted
        } else {
            return AVAudioSession.sharedInstance().recordPermission == .granted
        }
    }

    private static func requestMicrophonePermissionIfNeeded() async -> Bool {
        if #available(iOS 17.0, *) {
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                return true
            case .denied:
                return false
            case .undetermined:
                return await AVAudioApplication.requestRecordPermission()
            @unknown default:
                return false
            }
        } else {
            return await withCheckedContinuation { cont in
                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    cont.resume(returning: granted)
                }
            }
        }
    }

    #if canImport(UIKit)
    private static func requestCameraPermissionIfNeeded() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .video)
        default:
            return false
        }
    }
    #endif
}

// MARK: - Pipeline Audio Temps Réel Full-Duplex PCM16 16 kHz Compatible CallKit & VoiceProcessingIO

private final class VisioAudioStreamBox: @unchecked Sendable {
    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.viplenetwork.chatme.visio.audio")
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var onCapturedPacket: (@Sendable (Data?, Float) -> Void)?

    private let playbackFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!

    private var wantsRunning: Bool = false
    private var isRunning: Bool = false
    private var muted: Bool = false
    private var lastSpeakerphoneOn: Bool = false
    private var lastCaptureMic: Bool = true
    private var pendingPlaybackBuffers: Int = 0
    private var recoveryGeneration: UInt64 = 0

    private var interruptionObserver: NSObjectProtocol?
    private var configChangeObserver: NSObjectProtocol?
    private var routeChangeObserver: NSObjectProtocol?

    init() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: nil
        ) { [weak self] notif in
            guard let self else { return }
            let typeVal = notif.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if typeVal == AVAudioSession.InterruptionType.began.rawValue {
                self.pauseForInterruption()
            } else if typeVal == AVAudioSession.InterruptionType.ended.rawValue {
                self.resumeAfterInterruption()
            }
        }

        // Quand l'utilisateur active le Haut-Parleur (HP), connecte des AirPods ou que VoiceProcessingIO ajuste la fréquence,
        // AVAudioEngine s'arrête automatiquement et publie AVAudioEngineConfigurationChange : on reconstruit immédiatement le graphe.
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.scheduleEngineRecoveryIfNeeded()
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.scheduleEngineRecoveryIfNeeded()
        }
    }

    deinit {
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o) }
        if let c = configChangeObserver { NotificationCenter.default.removeObserver(c) }
        if let r = routeChangeObserver { NotificationCenter.default.removeObserver(r) }
    }

    var isEngineActivelyRunning: Bool {
        lock.lock()
        defer { lock.unlock() }
        return isRunning && (engine?.isRunning == true)
    }

    func setMuted(_ isMuted: Bool) {
        lock.lock()
        muted = isMuted
        lock.unlock()
    }

    func prepareParameters(
        speakerphoneOn: Bool,
        captureMic: Bool,
        onCapturedPacket: @escaping @Sendable (Data?, Float) -> Void
    ) {
        lock.lock()
        self.wantsRunning = true
        self.lastSpeakerphoneOn = speakerphoneOn
        self.lastCaptureMic = captureMic
        self.onCapturedPacket = onCapturedPacket
        lock.unlock()
    }

    func updateMicCapturePermission(_ granted: Bool) {
        lock.lock()
        let changed = (self.lastCaptureMic != granted)
        self.lastCaptureMic = granted
        let shouldRebuild = changed && granted && self.wantsRunning
        lock.unlock()
        if shouldRebuild {
            scheduleEngineRecoveryIfNeeded(attempt: 0)
        }
    }

    func startPreparedPipeline(allowDirectSessionActivation: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let shouldRun = self.wantsRunning
            let spk = self.lastSpeakerphoneOn
            let capMic = self.lastCaptureMic
            let cb = self.onCapturedPacket
            let alreadyHealthy = self.isRunning && (self.engine?.isRunning == true)
            self.lock.unlock()

            guard shouldRun, let cb else { return }
            if alreadyHealthy {
                self.applySpeakerRouteOnQueue(speakerOn: spk, explicitUserToggle: false)
                return
            }
            self.rebuildAndStartOnQueue(
                speakerphoneOn: spk,
                captureMic: capMic,
                allowDirectSessionActivation: allowDirectSessionActivation,
                isCallKitManaged: ChatMeCallKitManager.hasActiveManagedCall,
                onCapturedPacket: cb
            )
        }
    }

    func rebuildAndStartAfterCallKitActivation(speakerphoneOn: Bool) {
        lock.lock()
        self.lastSpeakerphoneOn = speakerphoneOn
        self.wantsRunning = true
        lock.unlock()

        queue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let shouldRun = self.wantsRunning
            let spk = self.lastSpeakerphoneOn
            let capMic = self.lastCaptureMic
            let cb = self.onCapturedPacket
            self.lock.unlock()

            guard shouldRun, let cb else { return }
            self.rebuildAndStartOnQueue(
                speakerphoneOn: spk,
                captureMic: capMic,
                allowDirectSessionActivation: false,
                isCallKitManaged: true,
                onCapturedPacket: cb
            )
        }
    }

    func setSpeakerphone(_ speakerOn: Bool) {
        lock.lock()
        let changed = (lastSpeakerphoneOn != speakerOn)
        lastSpeakerphoneOn = speakerOn
        lock.unlock()
        guard changed else { return }

        queue.async { [weak self] in
            self?.applySpeakerRouteOnQueue(speakerOn: speakerOn, explicitUserToggle: true)
        }
    }

    private func applySpeakerRouteOnQueue(speakerOn: Bool, explicitUserToggle: Bool) {
        let session = AVAudioSession.sharedInstance()
        if !ChatMeCallKitManager.hasActiveManagedCall {
            var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
            if speakerOn { options.insert(.defaultToSpeaker) }
            try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
            try? session.overrideOutputAudioPort(speakerOn ? .speaker : .none)
        } else {
            // Sous contrôle CallKit (notamment hors de l'app / écran verrouillé), ne JAMAIS rappeler setCategory
            // après provider(_:didActivate:), et n'appeler overrideOutputAudioPort(.none) que sur action explicite.
            if speakerOn {
                try? session.overrideOutputAudioPort(.speaker)
            } else if explicitUserToggle {
                try? session.overrideOutputAudioPort(.none)
            }
        }
    }

    func ensureRunning(speakerphoneOn: Bool) {
        lock.lock()
        lastSpeakerphoneOn = speakerphoneOn
        let healthy = isRunning && (engine?.isRunning == true)
        let shouldRun = wantsRunning
        lock.unlock()

        if shouldRun && !healthy {
            let allowDirect = !ChatMeCallKitManager.hasActiveManagedCall && !ChatMeCallKitManager.isAudioSessionCurrentlyActive
            startPreparedPipeline(allowDirectSessionActivation: allowDirect)
        } else {
            queue.async { [weak self] in
                self?.applySpeakerRouteOnQueue(speakerOn: speakerphoneOn, explicitUserToggle: false)
            }
        }
    }

    private func scheduleEngineRecoveryIfNeeded(attempt: Int = 0) {
        lock.lock()
        guard wantsRunning else {
            lock.unlock()
            return
        }
        recoveryGeneration &+= 1
        let gen = recoveryGeneration
        lock.unlock()

        let delays: [Double] = [0.16, 0.45, 0.95, 1.85]
        let delaySec = delays[min(max(0, attempt), delays.count - 1)]

        queue.asyncAfter(deadline: .now() + delaySec) { [weak self] in
            guard let self else { return }
            self.lock.lock()
            guard self.wantsRunning, self.recoveryGeneration == gen else {
                self.lock.unlock()
                return
            }
            let engRunning = (self.engine?.isRunning == true)
            let plPlaying = (self.playerNode?.isPlaying == true)
            let spk = self.lastSpeakerphoneOn
            let capMic = self.lastCaptureMic
            let cb = self.onCapturedPacket
            self.lock.unlock()

            guard let cb else { return }
            if !engRunning {
                let isCK = ChatMeCallKitManager.hasActiveManagedCall
                if isCK && !ChatMeCallKitManager.isAudioSessionCurrentlyActive {
                    if attempt + 1 < delays.count {
                        self.scheduleEngineRecoveryIfNeeded(attempt: attempt + 1)
                    }
                    return
                }
                let allowDirect = !isCK && !ChatMeCallKitManager.isAudioSessionCurrentlyActive
                self.rebuildAndStartOnQueue(
                    speakerphoneOn: spk,
                    captureMic: capMic,
                    allowDirectSessionActivation: allowDirect,
                    isCallKitManaged: isCK,
                    retryAttempt: attempt,
                    onCapturedPacket: cb
                )
            } else if !plPlaying {
                self.lock.lock()
                let pl = self.playerNode
                self.lock.unlock()
                pl?.play()
            }
        }
    }

    private func tearDownEngineOnQueue() {
        lock.lock()
        let oldEng = engine
        let oldPl = playerNode
        engine = nil
        playerNode = nil
        isRunning = false
        pendingPlaybackBuffers = 0
        lock.unlock()

        oldPl?.stop()
        if let oldEng {
            oldEng.inputNode.removeTap(onBus: 0)
            oldEng.stop()
        }
    }

    private func rebuildAndStartOnQueue(
        speakerphoneOn: Bool,
        captureMic: Bool,
        allowDirectSessionActivation: Bool,
        isCallKitManaged: Bool,
        retryAttempt: Int = 0,
        onCapturedPacket: @escaping @Sendable (Data?, Float) -> Void
    ) {
        tearDownEngineOnQueue()

        let session = AVAudioSession.sharedInstance()
        if !isCallKitManaged {
            var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
            if speakerphoneOn { options.insert(.defaultToSpeaker) }
            try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
            try? session.setPreferredSampleRate(48_000)
            try? session.setPreferredIOBufferDuration(0.02)
            if allowDirectSessionActivation {
                try? session.setActive(true, options: [])
            }
            try? session.overrideOutputAudioPort(speakerphoneOn ? .speaker : .none)
        } else {
            // Lorsque CallKit gère l'appel (y compris depuis l'écran verrouillé / bannière iOS hors de l'app),
            // AVAudioSession a déjà été configurée dans CXAnswerCallAction/CXStartCallAction et activée par callservicesd.
            // Ne surtout PAS rappeler setCategory ni overrideOutputAudioPort(.none) en arrière-plan !
            if speakerphoneOn {
                try? session.overrideOutputAudioPort(.speaker)
            }
        }

        let newEngine = AVAudioEngine()
        // Référencer inputNode en premier initialise l'unité matérielle full-duplex VoiceProcessingIO (annulation d'écho + AGC)
        let inputNode = newEngine.inputNode
        let newPlayer = AVAudioPlayerNode()

        newEngine.attach(newPlayer)
        newEngine.connect(newPlayer, to: newEngine.mainMixerNode, format: playbackFormat)
        newEngine.mainMixerNode.outputVolume = 1.0
        newPlayer.volume = 1.0

        var tapInstalled = false
        if captureMic {
            let busFormat = inputNode.outputFormat(forBus: 0)
            if busFormat.sampleRate > 0 && busFormat.channelCount > 0 {
                // format: nil utilise automatiquement le format natif exact du bus VoiceProcessingIO (48 kHz, 44.1 kHz ou 24 kHz Bluetooth)
                inputNode.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] pcmBuffer, _ in
                    guard let self else { return }
                    self.lock.lock()
                    let currentlyMuted = self.muted
                    self.lock.unlock()

                    if currentlyMuted {
                        onCapturedPacket(nil, 0)
                        return
                    }

                    guard let (packet, normalizedLevel) = Self.resampleMicBufferToPCM16Packet(pcmBuffer) else {
                        return
                    }
                    onCapturedPacket(packet, normalizedLevel)
                }
                tapInstalled = true
            }
        }

        do {
            newEngine.prepare()
            try newEngine.start()
            newPlayer.play()

            lock.lock()
            self.engine = newEngine
            self.playerNode = newPlayer
            self.pendingPlaybackBuffers = 0
            self.isRunning = true
            lock.unlock()

            // Si le format matériel du micro était transitoirement à 0 Hz pendant la négociation CallKit/Bluetooth,
            // relancer une passe dès que la route matérielle est stabilisée.
            if captureMic && !tapInstalled && retryAttempt < 3 {
                queue.asyncAfter(deadline: .now() + 0.30) { [weak self] in
                    guard let self else { return }
                    self.lock.lock()
                    let stillWants = self.wantsRunning
                    self.lock.unlock()
                    if stillWants {
                        self.rebuildAndStartOnQueue(
                            speakerphoneOn: speakerphoneOn,
                            captureMic: true,
                            allowDirectSessionActivation: false,
                            isCallKitManaged: isCallKitManaged,
                            retryAttempt: retryAttempt + 1,
                            onCapturedPacket: onCapturedPacket
                        )
                    }
                }
            }
        } catch {
            if tapInstalled {
                inputNode.removeTap(onBus: 0)
            }
            if retryAttempt < 4 {
                scheduleEngineRecoveryIfNeeded(attempt: retryAttempt + 1)
            }
        }
    }

    /// Convertit de façon déterministe et sans allocation superflue n'importe quel tampon micro matériel (Float32/Int16, 48/44.1/24/16 kHz, mono/stéréo)
    /// vers une trame réseau binaire `0x01` PCM16 Little-Endian 16 000 Hz mono.
    private static func resampleMicBufferToPCM16Packet(_ pcmBuffer: AVAudioPCMBuffer) -> (Data, Float)? {
        let srcFrames = Int(pcmBuffer.frameLength)
        let fmt = pcmBuffer.format
        let srcRate = fmt.sampleRate
        let channels = Int(fmt.channelCount)
        guard srcFrames > 0, srcRate >= 8_000, channels >= 1 else { return nil }

        let isInterleaved = fmt.isInterleaved
        let floatData = pcmBuffer.floatChannelData
        let int16Data = pcmBuffer.int16ChannelData
        guard floatData != nil || int16Data != nil else { return nil }

        @inline(__always)
        func readMonoFloat(_ frame: Int) -> Float {
            if let fPtr = floatData {
                if !isInterleaved || channels == 1 {
                    var s = fPtr[0][frame]
                    if channels > 1 { s = 0.5 * (s + fPtr[1][frame]) }
                    return s
                } else {
                    let base = fPtr[0]
                    let idx = frame * channels
                    return 0.5 * (base[idx] + base[idx + 1])
                }
            } else if let iPtr = int16Data {
                if !isInterleaved || channels == 1 {
                    var s = Float(iPtr[0][frame]) / 32768.0
                    if channels > 1 { s = 0.5 * (s + Float(iPtr[1][frame]) / 32768.0) }
                    return s
                } else {
                    let base = iPtr[0]
                    let idx = frame * channels
                    return 0.5 * (Float(base[idx]) + Float(base[idx + 1])) / 32768.0
                }
            }
            return 0
        }

        let targetRate = 16_000.0
        let dstSamples = max(1, Int((Double(srcFrames) * targetRate / srcRate).rounded()))
        let step = srcRate / targetRate
        let byteCount = dstSamples * 2

        var packet = Data(count: 1 + byteCount)
        var sumSquares: Float = 0

        packet.withUnsafeMutableBytes { rawOut in
            guard let outBase = rawOut.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            outBase[0] = 0x01
            let samplesStart = outBase.advanced(by: 1)

            for i in 0..<dstSamples {
                let srcPos = Double(i) * step
                let idx0 = min(srcFrames - 1, Int(srcPos))
                let idx1 = min(srcFrames - 1, idx0 + 1)
                let frac = Float(srcPos - Double(idx0))

                let s0 = readMonoFloat(idx0)
                let s1 = readMonoFloat(idx1)
                let interp = s0 + (s1 - s0) * frac
                let boosted = max(-1.0, min(1.0, interp * 1.32))
                sumSquares += boosted * boosted

                let sample16 = Int16(boosted * 32767.0)
                let u = UInt16(bitPattern: sample16)
                samplesStart[i * 2] = UInt8(truncatingIfNeeded: u)
                samplesStart[i * 2 + 1] = UInt8(truncatingIfNeeded: u >> 8)
            }
        }

        let rms = sqrt(sumSquares / Float(dstSamples))
        return (packet, min(1.0, rms * 5.2))
    }

    func enqueueRemotePCM16(from packet: Data, payloadOffset: Int = 5) -> Float {
        let byteLen = packet.count - payloadOffset
        let sampleCount = byteLen / 2
        guard sampleCount > 0 else { return 0 }

        lock.lock()
        let running = isRunning
        let player = playerNode
        let eng = engine
        let engineAlive = (eng?.isRunning == true)
        let queued = pendingPlaybackBuffers
        let shouldRun = wantsRunning
        lock.unlock()

        guard running, let player, engineAlive else {
            if shouldRun {
                scheduleEngineRecoveryIfNeeded()
            }
            return 0
        }

        // Tampon anti-gigue (~500 ms max) évitant tout décalage cumulatif tout en absorbant les micro-variations Wi-Fi/5G
        if queued > 24 {
            return 0
        }

        guard let outBuf = AVAudioPCMBuffer(pcmFormat: playbackFormat, frameCapacity: AVAudioFrameCount(sampleCount)),
              let dst = outBuf.floatChannelData?[0] else {
            return 0
        }
        outBuf.frameLength = AVAudioFrameCount(sampleCount)

        var sumSquares: Float = 0
        packet.withUnsafeBytes { rawBuf in
            guard let base = rawBuf.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            let ptr = base.advanced(by: payloadOffset)
            for i in 0..<sampleCount {
                let lo = UInt16(ptr[i * 2])
                let hi = UInt16(ptr[i * 2 + 1]) << 8
                let sample = Int16(bitPattern: lo | hi)
                let f = max(-1.0, min(1.0, (Float(sample) / 32768.0) * 1.22))
                dst[i] = f
                sumSquares += f * f
            }
        }

        let rms = sqrt(sumSquares / Float(sampleCount))

        lock.lock()
        pendingPlaybackBuffers += 1
        lock.unlock()

        if !player.isPlaying {
            player.play()
        }
        player.scheduleBuffer(outBuf, completionCallbackType: .dataConsumed) { [weak self] _ in
            guard let self else { return }
            self.lock.lock()
            self.pendingPlaybackBuffers = max(0, self.pendingPlaybackBuffers - 1)
            self.lock.unlock()
        }
        return min(1.0, rms * 5.2)
    }

    private func pauseForInterruption() {
        queue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            self.playerNode?.pause()
            self.engine?.pause()
            self.lock.unlock()
        }
    }

    private func resumeAfterInterruption() {
        scheduleEngineRecoveryIfNeeded()
    }

    func stop() {
        lock.lock()
        wantsRunning = false
        recoveryGeneration &+= 1
        lock.unlock()

        queue.async { [weak self] in
            self?.tearDownEngineOnQueue()
        }
    }
}

// MARK: - Capture Caméra Locale + Aperçu + Trames JPEG `0x02` (Viple Visio)

#if canImport(UIKit)
public final class VisioCameraCaptureBox: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    public let session = AVCaptureSession()
    public var onCapturedJPEGFrame: (@Sendable (Data) -> Void)?

    private let queue = DispatchQueue(label: "com.viplenetwork.chatme.visio.camera")
    // Rendu CPU CoreImage pour éviter tout kill iOS gpus_ReturnNotPermittedKillClient (0xdeadfa11) en arrière-plan
    private let ciContext = CIContext(options: [.useSoftwareRenderer: true])
    private let stateLock = NSLock()
    private var isSuspendedInBackground: Bool = false
    private var desiredRunning: Bool = false
    private var desiredFront: Bool = true
    private var currentFront: Bool? = nil
    private var lastFrameSentTime: CFTimeInterval = 0
    private var bgObserver: NSObjectProtocol?
    private var fgObserver: NSObjectProtocol?

    public override init() {
        super.init()
        bgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.stateLock.lock()
            self.isSuspendedInBackground = true
            self.stateLock.unlock()
            self.pauseCaptureOnly()
        }
        fgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.stateLock.lock()
            self.isSuspendedInBackground = false
            let shouldResume = self.desiredRunning
            let front = self.desiredFront
            self.stateLock.unlock()
            if shouldResume {
                self.start(front: front)
            }
        }
    }

    deinit {
        if let b = bgObserver { NotificationCenter.default.removeObserver(b) }
        if let f = fgObserver { NotificationCenter.default.removeObserver(f) }
    }

    public func start(front: Bool) {
        var currentlyNotActive = false
        if Thread.isMainThread {
            currentlyNotActive = MainActor.assumeIsolated { UIApplication.shared.applicationState != .active }
        }
        stateLock.lock()
        desiredRunning = true
        desiredFront = front
        if currentlyNotActive {
            isSuspendedInBackground = true
        }
        let suspended = isSuspendedInBackground
        stateLock.unlock()
        guard !suspended else { return }

        queue.async { [weak self] in
            guard let self else { return }
            if self.currentFront == front && self.session.isRunning { return }
            self.currentFront = front

            self.session.beginConfiguration()
            self.session.sessionPreset = .medium

            for inp in self.session.inputs {
                self.session.removeInput(inp)
            }
            let pos: AVCaptureDevice.Position = front ? .front : .back
            if let dev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: pos),
               let input = try? AVCaptureDeviceInput(device: dev),
               self.session.canAddInput(input) {
                self.session.addInput(input)
            }

            if self.session.outputs.isEmpty {
                let output = AVCaptureVideoDataOutput()
                output.alwaysDiscardsLateVideoFrames = true
                output.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
                ]
                output.setSampleBufferDelegate(self, queue: self.queue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                }
            }

            if let conn = self.session.outputs.first?.connection(with: .video) {
                if #available(iOS 17.0, *) {
                    if conn.isVideoRotationAngleSupported(90) {
                        conn.videoRotationAngle = 90
                    }
                }
                if conn.isVideoMirroringSupported {
                    conn.isVideoMirrored = front
                }
            }

            self.session.commitConfiguration()
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    private func pauseCaptureOnly() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    public func stop() {
        stateLock.lock()
        desiredRunning = false
        stateLock.unlock()
        pauseCaptureOnly()
    }

    public func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        stateLock.lock()
        let suspended = isSuspendedInBackground
        stateLock.unlock()
        guard !suspended else { return }

        let now = CACurrentMediaTime()
        guard now - lastFrameSentTime >= 0.10, // ~10 ips fluides
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        lastFrameSentTime = now

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
        let uiImage = UIImage(cgImage: cgImage)
        if let jpegData = uiImage.jpegData(compressionQuality: 0.46) {
            onCapturedJPEGFrame?(jpegData)
        }
    }
}
#endif

// MARK: - Capture Partage d'Écran ReplayKit (`nonisolated` • Aucune assertion `@MainActor` Swift 6 sur la file ReplayKit)

#if canImport(UIKit) && canImport(ReplayKit)
private final class VisioScreenShareBox: @unchecked Sendable {
    private let lock = NSLock()
    private let ciContext = CIContext(options: [.useSoftwareRenderer: true])
    private var lastFrameSentTime: CFTimeInterval = 0
    private var isStoppingOrStarting: Bool = false

    nonisolated init() {}

    nonisolated func start(
        onFrameJPEG: @escaping @Sendable (Data) -> Void,
        onStateChanged: @escaping @Sendable (Bool, String?) -> Void
    ) {
        lock.lock()
        if isStoppingOrStarting {
            lock.unlock()
            return
        }
        isStoppingOrStarting = true
        lock.unlock()

        let recorder = RPScreenRecorder.shared()
        guard recorder.isAvailable else {
            lock.lock()
            isStoppingOrStarting = false
            lock.unlock()
            onStateChanged(false, "Le partage d'écran n'est pas disponible actuellement.")
            return
        }

        if recorder.isRecording {
            recorder.stopCapture { [weak self] _ in
                self?.beginReplayKitCapture(recorder: recorder, onFrameJPEG: onFrameJPEG, onStateChanged: onStateChanged)
            }
        } else {
            beginReplayKitCapture(recorder: recorder, onFrameJPEG: onFrameJPEG, onStateChanged: onStateChanged)
        }
    }

    nonisolated private func beginReplayKitCapture(
        recorder: RPScreenRecorder,
        onFrameJPEG: @escaping @Sendable (Data) -> Void,
        onStateChanged: @escaping @Sendable (Bool, String?) -> Void
    ) {
        // Désactiver le micro ReplayKit pour ne jamais perturber le flux vocal full-duplex CallKit / VoiceProcessingIO
        recorder.isMicrophoneEnabled = false
        recorder.isCameraEnabled = false

        recorder.startCapture(
            handler: { [weak self] sampleBuffer, sampleType, error in
                guard error == nil, sampleType == .video, let self else { return }
                let now = CACurrentMediaTime()
                self.lock.lock()
                if now - self.lastFrameSentTime < 0.16 {
                    self.lock.unlock()
                    return
                }
                self.lastFrameSentTime = now
                self.lock.unlock()

                autoreleasepool {
                    guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
                    var ciImg = CIImage(cvPixelBuffer: pixelBuffer)
                    let extent = ciImg.extent
                    let maxDim = max(extent.width, extent.height)
                    if maxDim > 720, maxDim > 0 {
                        let scale = 720.0 / maxDim
                        ciImg = ciImg.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
                    }
                    guard let cgImg = self.ciContext.createCGImage(ciImg, from: ciImg.extent) else { return }
                    if let jpeg = UIImage(cgImage: cgImg).jpegData(compressionQuality: 0.48) {
                        onFrameJPEG(jpeg)
                    }
                }
            },
            completionHandler: { [weak self] error in
                if let self {
                    self.lock.lock()
                    self.isStoppingOrStarting = false
                    self.lock.unlock()
                }
                if let error {
                    onStateChanged(false, error.localizedDescription)
                } else {
                    onStateChanged(true, nil)
                }
            }
        )
    }

    nonisolated func stop() {
        let recorder = RPScreenRecorder.shared()
        guard recorder.isRecording else {
            lock.lock()
            isStoppingOrStarting = false
            lock.unlock()
            return
        }
        recorder.stopCapture { [weak self] _ in
            guard let self else { return }
            self.lock.lock()
            self.isStoppingOrStarting = false
            self.lock.unlock()
        }
    }
}
#endif

// MARK: - Sonnerie Entrante, Tonalité de Retour d'Appel & Vibrations Synthétisées

@MainActor
public final class ChatMeCallTonePlayer {
    public static let shared = ChatMeCallTonePlayer()

    private var player: AVAudioPlayer?
    private var vibrationTask: Task<Void, Never>?

    private init() {}

    /// Tonalité de retour d'appel (appel sortant qui sonne chez le correspondant : 440 Hz, 1.3s ON / 2.7s OFF).
    /// Respecte CallKit : n'appelle jamais setActive(true) manuellement pendant une transaction CXStartCallAction non activée.
    public func playOutgoingRingback(speaker: Bool) {
        stop()
        if ChatMeCallKitManager.hasActiveManagedCall && !ChatMeCallKitManager.isAudioSessionCurrentlyActive {
            return
        }
        let session = AVAudioSession.sharedInstance()
        var opts: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
        if speaker { opts.insert(.defaultToSpeaker) }
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: opts)
        if !ChatMeCallKitManager.hasActiveManagedCall {
            try? session.setActive(true)
        }
        try? session.overrideOutputAudioPort(speaker ? .speaker : .none)

        let wav = Self.buildRingbackWav()
        if let p = try? AVAudioPlayer(data: wav) {
            p.numberOfLoops = -1
            p.volume = speaker ? 0.52 : 0.40
            p.prepareToPlay()
            p.play()
            self.player = p
        }
    }

    /// Sonnerie mélodique entrante + vibrations rythmées (utilisée uniquement en repli si CallKit n'est pas actif).
    public func playIncomingRingtone() {
        stop()
        if ChatMeCallKitManager.hasActiveManagedCall {
            return
        }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.duckOthers])
        try? session.setActive(true)

        let wav = Self.buildIncomingRingtoneWav()
        if let p = try? AVAudioPlayer(data: wav) {
            p.numberOfLoops = -1
            p.volume = 0.92
            p.prepareToPlay()
            p.play()
            self.player = p
        }

        vibrationTask = Task { @MainActor in
            while !Task.isCancelled {
                #if canImport(UIKit)
                let gen = UINotificationFeedbackGenerator()
                gen.prepare()
                gen.notificationOccurred(.success)
                try? await Task.sleep(nanoseconds: 280_000_000)
                if Task.isCancelled { break }
                let impact = UIImpactFeedbackGenerator(style: .heavy)
                impact.impactOccurred(intensity: 0.95)
                #endif
                try? await Task.sleep(nanoseconds: 1_720_000_000)
            }
        }
    }

    /// Bref bip doux de fin d'appel.
    public func playEndedTone() {
        stop()
        let wav = Self.buildShortCueWav(freqA: 480, freqB: 320, durationSec: 0.24)
        if let p = try? AVAudioPlayer(data: wav) {
            p.numberOfLoops = 0
            p.volume = 0.45
            p.play()
            self.player = p
        }
    }

    public func stop() {
        vibrationTask?.cancel()
        vibrationTask = nil
        player?.stop()
        player = nil
    }

    private static func buildRingbackWav() -> Data {
        let sampleRate = 16_000
        let totalSamples = sampleRate * 4 // 4 s loop: 1.3 s ON + 2.7 s OFF
        let onSamples = Int(Double(sampleRate) * 1.3)
        var pcm = [Int16](repeating: 0, count: totalSamples)
        for i in 0..<onSamples {
            let t = Double(i) / Double(sampleRate)
            let env = min(1.0, min(Double(i) / 400.0, Double(onSamples - i) / 400.0))
            let s = (sin(2.0 * .pi * 440.0 * t) * 0.72 + sin(2.0 * .pi * 480.0 * t) * 0.28) * 0.28 * env
            pcm[i] = Int16(max(-32767, min(32767, s * 32767.0)))
        }
        return wrapMonoInt16Wav(samples: pcm, sampleRate: sampleRate)
    }

    private static func buildIncomingRingtoneWav() -> Data {
        let sampleRate = 16_000
        let totalSamples = Int(Double(sampleRate) * 2.4)
        var pcm = [Int16](repeating: 0, count: totalSamples)
        let notes: [(start: Double, dur: Double, freq: Double)] = [
            (0.00, 0.20, 523.25),
            (0.18, 0.20, 659.25),
            (0.36, 0.22, 783.99),
            (0.56, 0.34, 1046.50),
            (1.02, 0.20, 659.25),
            (1.20, 0.36, 783.99)
        ]
        for note in notes {
            let s0 = Int(note.start * Double(sampleRate))
            let len = Int(note.dur * Double(sampleRate))
            for k in 0..<len where (s0 + k) < totalSamples {
                let t = Double(k) / Double(sampleRate)
                let attack = min(1.0, Double(k) / 240.0)
                let decay = exp(-t * 4.5)
                let wave = (sin(2.0 * .pi * note.freq * t) + 0.32 * sin(2.0 * .pi * note.freq * 2.0 * t)) * 0.36 * attack * decay
                let prev = Double(pcm[s0 + k]) / 32767.0
                let mixed = max(-0.95, min(0.95, prev + wave))
                pcm[s0 + k] = Int16(mixed * 32767.0)
            }
        }
        return wrapMonoInt16Wav(samples: pcm, sampleRate: sampleRate)
    }

    private static func buildShortCueWav(freqA: Double, freqB: Double, durationSec: Double) -> Data {
        let sampleRate = 16_000
        let totalSamples = Int(Double(sampleRate) * durationSec)
        let half = totalSamples / 2
        var pcm = [Int16](repeating: 0, count: totalSamples)
        for i in 0..<totalSamples {
            let t = Double(i) / Double(sampleRate)
            let f = i < half ? freqA : freqB
            let env = min(1.0, min(Double(i) / 200.0, Double(totalSamples - i) / 300.0))
            let s = sin(2.0 * .pi * f * t) * 0.30 * env
            pcm[i] = Int16(max(-32767, min(32767, s * 32767.0)))
        }
        return wrapMonoInt16Wav(samples: pcm, sampleRate: sampleRate)
    }

    private static func wrapMonoInt16Wav(samples: [Int16], sampleRate: Int) -> Data {
        let dataBytes = samples.count * 2
        var out = Data(capacity: 44 + dataBytes)
        func appendLE<T: FixedWidthInteger>(_ val: T) {
            var le = val.littleEndian
            withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
        }
        out.append("RIFF".data(using: .ascii)!)
        appendLE(UInt32(36 + dataBytes))
        out.append("WAVE".data(using: .ascii)!)
        out.append("fmt ".data(using: .ascii)!)
        appendLE(UInt32(16))
        appendLE(UInt16(1))
        appendLE(UInt16(1))
        appendLE(UInt32(sampleRate))
        appendLE(UInt32(sampleRate * 2))
        appendLE(UInt16(2))
        appendLE(UInt16(16))
        out.append("data".data(using: .ascii)!)
        appendLE(UInt32(dataBytes))
        samples.withUnsafeBufferPointer { buf in
            if let base = buf.baseAddress {
                out.append(UnsafeBufferPointer(start: UnsafeRawPointer(base).assumingMemoryBound(to: UInt8.self), count: dataBytes))
            }
        }
        return out
    }
}
