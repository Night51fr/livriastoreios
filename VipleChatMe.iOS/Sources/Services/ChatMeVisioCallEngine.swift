import Foundation
@preconcurrency import AVFoundation
@preconcurrency import AVFAudio
import Combine
#if canImport(UIKit)
import UIKit
import CoreImage
#endif

// MARK: - Moteur d'Appel « Viple Visio » Transparent en Coulisse (`ChatMeVisioCallEngine.swift` • Swift 6)

@MainActor
public final class ChatMeVisioCallEngine: ObservableObject {
    @Published public private(set) var isRelayConnected: Bool = false
    @Published public private(set) var peerJoinedRoom: Bool = false
    @Published public private(set) var peerVideoEnabled: Bool = true
    @Published public private(set) var peerAudioMuted: Bool = false
    @Published public private(set) var localAudioLevel: Float = 0
    @Published public private(set) var remoteAudioLevel: Float = 0
    #if canImport(UIKit)
    @Published public private(set) var remoteVideoFrame: UIImage? = nil
    #endif

    public var onPeerHangup: (@MainActor () -> Void)?

    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveLoopTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var connectFlowTask: Task<Void, Never>?
    private var activeRoomCode: String = ""
    private var activeRelayBaseWS: String = ""
    private var activeCallIsVideo: Bool = false
    private var shouldStayConnected: Bool = false
    private var isMuted: Bool = false
    private var isSpeakerOn: Bool = true
    private var isVideoActive: Bool = false
    private var useFrontCamera: Bool = true

    #if canImport(UIKit)
    public let cameraCaptureBox = VisioCameraCaptureBox()
    #endif
    private let audioStreamBox = VisioAudioStreamBox()

    public init() {}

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
        muted: Bool,
        speakerOn: Bool,
        videoEnabled: Bool,
        frontCamera: Bool
    ) {
        self.isMuted = muted
        self.isSpeakerOn = speakerOn
        self.isVideoActive = call.isVideo && videoEnabled
        self.useFrontCamera = frontCamera
        self.activeCallIsVideo = call.isVideo

        let room = call.visioRoomCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !room.isEmpty else { return }
        if shouldStayConnected, activeRoomCode == room, webSocketTask != nil {
            updateMediaState(muted: muted, videoEnabled: self.isVideoActive, frontCamera: frontCamera)
            setSpeaker(speakerOn)
            return
        }

        // Arrêter toute sonnerie avant d'ouvrir la session audio temps réel
        ChatMeCallTonePlayer.shared.stop()

        disconnect(deactivateAudioSession: false)
        activeRoomCode = room
        activeRelayBaseWS = call.visioRelayWsUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ChatMeAPIClient.shared.visioRelayBaseURL
            : call.visioRelayWsUrl
        shouldStayConnected = true

        connectFlowTask = Task { @MainActor [weak self] in
            guard let self, self.shouldStayConnected else { return }

            let micGranted = await Self.requestMicrophonePermissionIfNeeded()
            let camGranted: Bool
            #if canImport(UIKit)
            camGranted = self.isVideoActive ? await Self.requestCameraPermissionIfNeeded() : false
            #else
            camGranted = false
            #endif
            guard !Task.isCancelled, self.shouldStayConnected, self.activeRoomCode == room else { return }

            self.openRelayWebSocket()

            #if canImport(UIKit)
            self.cameraCaptureBox.onCapturedJPEGFrame = { [weak self] jpegData in
                Task { @MainActor [weak self] in
                    guard let self, self.shouldStayConnected, self.isVideoActive, let task = self.webSocketTask else { return }
                    var packet = Data(capacity: 1 + jpegData.count)
                    packet.append(0x02)
                    packet.append(jpegData)
                    try? await task.send(.data(packet))
                }
            }
            if self.isVideoActive && camGranted {
                self.cameraCaptureBox.start(front: self.useFrontCamera)
            }
            #endif

            self.audioStreamBox.setMuted(self.isMuted)
            self.audioStreamBox.start(
                speakerphoneOn: self.isSpeakerOn,
                captureMic: micGranted,
                onCapturedPacket: { [weak self] packet, level in
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.localAudioLevel = level
                        guard self.shouldStayConnected, !self.isMuted, let packet, let task = self.webSocketTask else { return }
                        try? await task.send(.data(packet))
                    }
                }
            )
        }
    }

    public func setSpeaker(_ enabled: Bool) {
        self.isSpeakerOn = enabled
        audioStreamBox.setSpeakerphone(enabled)
    }

    public func reactivateAudioIfConnected() {
        guard shouldStayConnected else { return }
        audioStreamBox.ensureRunning(speakerphoneOn: isSpeakerOn)
    }

    public func updateMediaState(muted: Bool, videoEnabled: Bool, frontCamera: Bool) {
        self.isMuted = muted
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
        connectFlowTask?.cancel()
        connectFlowTask = nil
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
        #if canImport(UIKit)
        remoteVideoFrame = nil
        cameraCaptureBox.stop()
        #endif
        audioStreamBox.stop()
        if deactivateAudioSession {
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
        ChatMeAPIClient.shared.applyHeaders(to: &req)
        let ws = ChatMeAPIClient.shared.session.webSocketTask(with: req)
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
                try? await Task.sleep(nanoseconds: 15_000_000_000)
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
            "videoEnabled": isVideoActive
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let text = String(data: data, encoding: .utf8) {
            Task { try? await ws.send(.string(text)) }
        }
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
                        if !self.peerJoinedRoom { self.peerJoinedRoom = true }
                    } else if kindByte == 0x02 {
                        #if canImport(UIKit)
                        let jpegPayload = Data(raw.dropFirst(5))
                        if let img = UIImage(data: jpegPayload) {
                            self.remoteVideoFrame = img
                            self.peerJoinedRoom = true
                            self.peerVideoEnabled = true
                        }
                        #endif
                    }

                case .string(let text):
                    guard let data = text.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let type = obj["type"] as? String else { continue }

                    switch type {
                    case "welcome":
                        if let peers = obj["peers"] as? [[String: Any]], !peers.isEmpty {
                            peerJoinedRoom = true
                            if let first = peers.first {
                                if let m = first["audioMuted"] as? Bool { peerAudioMuted = m }
                                if let v = first["videoEnabled"] as? Bool { peerVideoEnabled = v }
                            }
                        }
                    case "room_joined":
                        let count = (obj["participants"] as? Int) ?? 1
                        if count > 1 { peerJoinedRoom = true }
                    case "peer_joined":
                        peerJoinedRoom = true
                        if let p = obj["peer"] as? [String: Any] {
                            if let m = p["audioMuted"] as? Bool { peerAudioMuted = m }
                            if let v = p["videoEnabled"] as? Bool { peerVideoEnabled = v }
                        }
                        sendMediaStateJSON()
                    case "peer_left":
                        peerJoinedRoom = false
                        #if canImport(UIKit)
                        remoteVideoFrame = nil
                        #endif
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
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            if self.shouldStayConnected {
                self.openRelayWebSocket()
            }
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

// MARK: - Pipeline Audio Temps Réel PCM16 16 kHz (Float32 Playback + Voice EQ + Anti-Latence)

private final class VisioAudioStreamBox: @unchecked Sendable {
    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.viplenetwork.chatme.visio.audio")
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var voiceEqNode: AVAudioUnitEQ?
    private var activeConverter: AVAudioConverter?
    private var onCapturedPacket: (@Sendable (Data?, Float) -> Void)?

    private let playbackFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16_000, channels: 1, interleaved: false)!
    private let networkInt16Format = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true)!

    private var isRunning: Bool = false
    private var muted: Bool = false
    private var lastSpeakerphoneOn: Bool = true
    private var lastCaptureMic: Bool = true
    private var pendingPlaybackBuffers: Int = 0
    private var interruptionObserver: NSObjectProtocol?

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
    }

    deinit {
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o) }
    }

    func setMuted(_ isMuted: Bool) {
        lock.lock()
        muted = isMuted
        lock.unlock()
    }

    func setSpeakerphone(_ speakerOn: Bool) {
        lock.lock()
        lastSpeakerphoneOn = speakerOn
        lock.unlock()

        queue.async {
            let session = AVAudioSession.sharedInstance()
            var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
            if speakerOn { options.insert(.defaultToSpeaker) }
            try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
            try? session.overrideOutputAudioPort(speakerOn ? .speaker : .none)
        }
    }

    func ensureRunning(speakerphoneOn: Bool) {
        lock.lock()
        let running = isRunning
        let cb = onCapturedPacket
        let capMic = lastCaptureMic
        lock.unlock()
        if !running, let cb {
            start(speakerphoneOn: speakerphoneOn, captureMic: capMic, onCapturedPacket: cb)
        } else {
            setSpeakerphone(speakerphoneOn)
        }
    }

    func start(
        speakerphoneOn: Bool,
        captureMic: Bool,
        onCapturedPacket: @escaping @Sendable (Data?, Float) -> Void
    ) {
        lock.lock()
        self.onCapturedPacket = onCapturedPacket
        self.lastSpeakerphoneOn = speakerphoneOn
        self.lastCaptureMic = captureMic
        if isRunning {
            lock.unlock()
            setSpeakerphone(speakerphoneOn)
            return
        }
        lock.unlock()

        queue.async { [weak self] in
            guard let self else { return }
            self.startInternal(speakerphoneOn: speakerphoneOn, captureMic: captureMic, onCapturedPacket: onCapturedPacket)
        }
    }

    private func startInternal(
        speakerphoneOn: Bool,
        captureMic: Bool,
        onCapturedPacket: @escaping @Sendable (Data?, Float) -> Void
    ) {
        let session = AVAudioSession.sharedInstance()
        var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
        if speakerphoneOn { options.insert(.defaultToSpeaker) }
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
        try? session.setPreferredIOBufferDuration(0.02)
        try? session.setActive(true, options: [])
        try? session.overrideOutputAudioPort(speakerphoneOn ? .speaker : .none)

        let newEngine = AVAudioEngine()
        let newPlayer = AVAudioPlayerNode()
        let voiceEq = AVAudioUnitEQ(numberOfBands: 2)
        if voiceEq.bands.count >= 2 {
            voiceEq.bands[0].filterType = .highPass
            voiceEq.bands[0].frequency = 110
            voiceEq.bands[0].bypass = false
            voiceEq.bands[1].filterType = .parametric
            voiceEq.bands[1].frequency = 2600
            voiceEq.bands[1].bandwidth = 1.0
            voiceEq.bands[1].gain = 3.5
            voiceEq.bands[1].bypass = false
        }

        newEngine.attach(newPlayer)
        newEngine.attach(voiceEq)
        newEngine.connect(newPlayer, to: voiceEq, format: playbackFormat)
        newEngine.connect(voiceEq, to: newEngine.mainMixerNode, format: playbackFormat)

        if captureMic {
            let inputNode = newEngine.inputNode
            let hwFormat = inputNode.outputFormat(forBus: 0)
            if hwFormat.sampleRate > 0 && hwFormat.channelCount > 0,
               let converter = AVAudioConverter(from: hwFormat, to: networkInt16Format) {
                lock.lock()
                self.activeConverter = converter
                lock.unlock()

                inputNode.installTap(onBus: 0, bufferSize: 2048, format: hwFormat) { [weak self] pcmBuffer, _ in
                    guard let self else { return }
                    self.lock.lock()
                    let currentlyMuted = self.muted
                    let conv = self.activeConverter
                    self.lock.unlock()

                    if currentlyMuted {
                        onCapturedPacket(nil, 0)
                        return
                    }
                    guard let conv else { return }

                    let targetFmt = self.networkInt16Format
                    let ratio = targetFmt.sampleRate / max(1.0, pcmBuffer.format.sampleRate)
                    let outCapacity = AVAudioFrameCount(max(160, Int(Double(pcmBuffer.frameLength) * ratio) + 32))
                    guard let converted = AVAudioPCMBuffer(pcmFormat: targetFmt, frameCapacity: outCapacity) else { return }

                    var suppliedInput = false
                    var convErr: NSError?
                    let status = conv.convert(to: converted, error: &convErr) { _, outStatus in
                        if suppliedInput {
                            outStatus.pointee = .noDataNow
                            return nil
                        }
                        suppliedInput = true
                        outStatus.pointee = .haveData
                        return pcmBuffer
                    }

                    guard status != .error, convErr == nil,
                          converted.frameLength > 0,
                          let chPtr = converted.int16ChannelData?[0] else {
                        return
                    }

                    let sampleCount = Int(converted.frameLength)
                    var sumSquares: Float = 0
                    for i in 0..<sampleCount {
                        let norm = Float(chPtr[i]) / 32768.0
                        sumSquares += norm * norm
                    }
                    let rms = sqrt(sumSquares / Float(max(1, sampleCount)))
                    let normalizedLevel = min(1.0, rms * 5.2)

                    let byteCount = sampleCount * 2
                    var packet = Data(capacity: 1 + byteCount)
                    packet.append(0x01)
                    packet.append(UnsafeBufferPointer(
                        start: UnsafeRawPointer(chPtr).assumingMemoryBound(to: UInt8.self),
                        count: byteCount
                    ))
                    onCapturedPacket(packet, normalizedLevel)
                }
            }
        }

        do {
            newEngine.prepare()
            try newEngine.start()
            newPlayer.play()

            lock.lock()
            self.engine = newEngine
            self.playerNode = newPlayer
            self.voiceEqNode = voiceEq
            self.pendingPlaybackBuffers = 0
            self.isRunning = true
            lock.unlock()
        } catch {
            newEngine.inputNode.removeTap(onBus: 0)
        }
    }

    func enqueueRemotePCM16(from packet: Data, payloadOffset: Int = 5) -> Float {
        let byteLen = packet.count - payloadOffset
        let sampleCount = byteLen / 2
        guard sampleCount > 0 else { return 0 }

        lock.lock()
        guard isRunning, let player = playerNode, let eng = engine, eng.isRunning else {
            lock.unlock()
            return 0
        }
        // Protection anti-dérive de latence (~400 ms max)
        if pendingPlaybackBuffers > 10 {
            lock.unlock()
            return 0
        }
        lock.unlock()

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
                let f = Float(sample) / 32768.0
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
        queue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let spk = self.lastSpeakerphoneOn
            let eng = self.engine
            let pl = self.playerNode
            let active = self.isRunning
            self.lock.unlock()
            guard active, let eng, let pl else { return }
            let session = AVAudioSession.sharedInstance()
            var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
            if spk { options.insert(.defaultToSpeaker) }
            try? session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
            try? session.setActive(true)
            try? session.overrideOutputAudioPort(spk ? .speaker : .none)
            try? eng.start()
            pl.play()
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.lock.lock()
            let eng = self.engine
            let pl = self.playerNode
            self.engine = nil
            self.playerNode = nil
            self.voiceEqNode = nil
            self.activeConverter = nil
            self.isRunning = false
            self.pendingPlaybackBuffers = 0
            self.lock.unlock()

            pl?.stop()
            eng?.inputNode.removeTap(onBus: 0)
            eng?.stop()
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
        stateLock.lock()
        desiredRunning = true
        desiredFront = front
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

// MARK: - Sonnerie Entrante, Tonalité de Retour d'Appel & Vibrations Synthétisées

@MainActor
public final class ChatMeCallTonePlayer {
    public static let shared = ChatMeCallTonePlayer()

    private var player: AVAudioPlayer?
    private var vibrationTask: Task<Void, Never>?

    private init() {}

    /// Tonalité de retour d'appel (appel sortant qui sonne chez le correspondant : 440 Hz, 1.3s ON / 2.7s OFF).
    public func playOutgoingRingback(speaker: Bool) {
        stop()
        let session = AVAudioSession.sharedInstance()
        var opts: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
        if speaker { opts.insert(.defaultToSpeaker) }
        try? session.setCategory(.playAndRecord, mode: .voiceChat, options: opts)
        try? session.setActive(true)
        try? session.overrideOutputAudioPort(speaker ? .speaker : .none)

        let wav = Self.buildRingbackWav()
        if let p = try? AVAudioPlayer(data: wav) {
            p.numberOfLoops = -1
            p.volume = speaker ? 0.55 : 0.42
            p.prepareToPlay()
            p.play()
            self.player = p
        }
    }

    /// Sonnerie mélodique entrante + vibrations rythmées (utilisée en app ou en repli si CallKit n'est pas actif).
    public func playIncomingRingtone() {
        stop()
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
        // Accord cristallin Viple (Do5 - Mi5 - Sol5 - Do6) répété deux fois avec pause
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
        appendLE(UInt16(1)) // PCM
        appendLE(UInt16(1)) // Mono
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
