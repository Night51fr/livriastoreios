import Foundation
import AVFoundation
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
    #if canImport(UIKit)
    @Published public private(set) var remoteVideoFrame: UIImage? = nil
    #endif

    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveLoopTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var activeRoomCode: String = ""
    private var isMuted: Bool = false
    private var isVideoActive: Bool = false

    #if canImport(UIKit)
    public let cameraCaptureBox = VisioCameraCaptureBox()
    #endif
    private let audioStreamBox = VisioAudioStreamBox()

    public init() {}

    public func connectIfNeeded(for call: ChatMeCallRecord, muted: Bool, videoEnabled: Bool, frontCamera: Bool) {
        self.isMuted = muted
        self.isVideoActive = call.isVideo && videoEnabled

        let room = call.visioRoomCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !room.isEmpty else { return }
        if activeRoomCode == room, webSocketTask != nil {
            updateMediaState(muted: muted, videoEnabled: self.isVideoActive, frontCamera: frontCamera)
            return
        }

        disconnect()
        activeRoomCode = room

        guard let token = ChatMeAPIClient.shared.bearerToken, !token.isEmpty else { return }
        let baseWS = call.visioRelayWsUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? ChatMeAPIClient.shared.visioRelayBaseURL
            : call.visioRelayWsUrl

        guard var comps = URLComponents(string: baseWS) else { return }
        var items = comps.queryItems ?? []
        if !items.contains(where: { $0.name == "room" }) {
            items.append(URLQueryItem(name: "room", value: room))
        }
        items.append(URLQueryItem(name: "mode", value: call.isVideo ? "video" : "audio"))
        items.append(URLQueryItem(name: "token", value: token))
        comps.queryItems = items
        guard let wsURL = comps.url else { return }

        var req = URLRequest(url: wsURL)
        ChatMeAPIClient.shared.applyHeaders(to: &req)
        let ws = ChatMeAPIClient.shared.session.webSocketTask(with: req)
        self.webSocketTask = ws
        ws.resume()
        self.isRelayConnected = true

        #if canImport(UIKit)
        cameraCaptureBox.onCapturedJPEGFrame = { [weak self] jpegData in
            Task { @MainActor [weak self] in
                guard let self, self.isVideoActive, let task = self.webSocketTask else { return }
                var packet = Data([0x02])
                packet.append(jpegData)
                try? await task.send(.data(packet))
            }
        }
        if self.isVideoActive {
            cameraCaptureBox.start(front: frontCamera)
        }
        #endif

        audioStreamBox.onCapturedPCMChunk = { [weak self] pcmData in
            Task { @MainActor [weak self] in
                guard let self, !self.isMuted, let task = self.webSocketTask else { return }
                var packet = Data([0x01])
                packet.append(pcmData)
                try? await task.send(.data(packet))
            }
        }
        audioStreamBox.start()

        receiveLoopTask = Task { @MainActor [weak self] in
            await self?.receiveLoop(task: ws)
        }

        pingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard let self, let task = self.webSocketTask else { break }
                try? await task.send(.string("{\"type\":\"ping\"}"))
            }
        }

        sendMediaStateJSON()
    }

    public func updateMediaState(muted: Bool, videoEnabled: Bool, frontCamera: Bool) {
        self.isMuted = muted
        self.isVideoActive = videoEnabled
        audioStreamBox.setMuted(muted)
        #if canImport(UIKit)
        if videoEnabled {
            cameraCaptureBox.start(front: frontCamera)
        } else {
            cameraCaptureBox.stop()
        }
        #endif
        sendMediaStateJSON()
    }

    public func disconnect() {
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
        #if canImport(UIKit)
        remoteVideoFrame = nil
        cameraCaptureBox.stop()
        #endif
        audioStreamBox.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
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
        while !Task.isCancelled, self.webSocketTask === task {
            do {
                let message = try await task.receive()
                switch message {
                case .data(let raw):
                    guard raw.count > 1 else { continue }
                    let kindByte = raw[raw.startIndex]
                    let body = raw.dropFirst()
                    if kindByte == 0x01 {
                        audioStreamBox.enqueueRemotePCM16(Data(body))
                    } else if kindByte == 0x02 {
                        #if canImport(UIKit)
                        if let img = UIImage(data: Data(body)) {
                            self.remoteVideoFrame = img
                            self.peerJoinedRoom = true
                        }
                        #endif
                    }

                case .string(let text):
                    guard let data = text.data(using: .utf8),
                          let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                          let type = obj["type"] as? String else { continue }

                    switch type {
                    case "room_joined":
                        let count = (obj["participants"] as? Int) ?? 1
                        if count > 1 { peerJoinedRoom = true }
                    case "peer_joined":
                        peerJoinedRoom = true
                    case "peer_left", "hangup":
                        peerJoinedRoom = false
                        #if canImport(UIKit)
                        remoteVideoFrame = nil
                        #endif
                    case "media_state":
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
    }
}

// MARK: - Capture Audio Temps Réel PCM16 16 kHz ( Relais Viple Visio `0x01` )

private final class VisioAudioStreamBox: @unchecked Sendable {
    var onCapturedPCMChunk: (@Sendable (Data) -> Void)?
    private let queue = DispatchQueue(label: "com.viplenetwork.chatme.visio.audio")
    private var engine: AVAudioEngine?
    private var playerNode: AVAudioPlayerNode?
    private var playbackFormat: AVAudioFormat?
    private var muted: Bool = false
    private var interruptionObserver: NSObjectProtocol?
    private var bgObserver: NSObjectProtocol?

    init() {
        #if canImport(UIKit)
        bgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.stop()
        }
        #endif
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: nil
        ) { [weak self] notif in
            let typeVal = notif.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if typeVal == AVAudioSession.InterruptionType.began.rawValue {
                self?.stop()
            }
        }
    }

    deinit {
        if let o = interruptionObserver { NotificationCenter.default.removeObserver(o) }
        if let b = bgObserver { NotificationCenter.default.removeObserver(b) }
    }

    func setMuted(_ isMuted: Bool) {
        queue.async { [weak self] in
            self?.muted = isMuted
        }
    }

    func start() {
        queue.async { [weak self] in
            guard let self, self.engine == nil else { return }
            let eng = AVAudioEngine()
            let player = AVAudioPlayerNode()
            eng.attach(player)

            if let fmt = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true) {
                self.playbackFormat = fmt
                eng.connect(player, to: eng.mainMixerNode, format: fmt)
            }

            let input = eng.inputNode
            let hwFormat = input.inputFormat(forBus: 0)
            if hwFormat.sampleRate > 0 && hwFormat.channelCount > 0,
               let targetFmt = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true),
               let converter = AVAudioConverter(from: hwFormat, to: targetFmt) {
                input.installTap(onBus: 0, bufferSize: 2048, format: hwFormat) { [weak self] buffer, _ in
                    guard let self, !self.muted else { return }
                    let ratio = 16_000.0 / hwFormat.sampleRate
                    let capacity = AVAudioFrameCount(max(160, Double(buffer.frameLength) * ratio))
                    guard let outBuf = AVAudioPCMBuffer(pcmFormat: targetFmt, frameCapacity: capacity) else { return }

                    var consumed = false
                    var convErr: NSError?
                    converter.convert(to: outBuf, error: &convErr) { _, outStatus in
                        if consumed {
                            outStatus.pointee = .noDataNow
                            return nil
                        }
                        consumed = true
                        outStatus.pointee = .haveData
                        return buffer
                    }
                    if convErr == nil, outBuf.frameLength > 0, let int16Ptr = outBuf.int16ChannelData?[0] {
                        let byteCount = Int(outBuf.frameLength) * MemoryLayout<Int16>.size
                        let pcmData = Data(bytes: int16Ptr, count: byteCount)
                        self.onCapturedPCMChunk?(pcmData)
                    }
                }
            }

            do {
                try eng.start()
                player.play()
                self.engine = eng
                self.playerNode = player
            } catch {
                eng.inputNode.removeTap(onBus: 0)
            }
        }
    }

    func enqueueRemotePCM16(_ data: Data) {
        queue.async { [weak self] in
            guard let self,
                  let player = self.playerNode,
                  let fmt = self.playbackFormat,
                  data.count >= 2 else { return }
            let frameCount = AVAudioFrameCount(data.count / MemoryLayout<Int16>.size)
            guard frameCount > 0,
                  let buffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frameCount),
                  let dst = buffer.int16ChannelData?[0] else { return }
            buffer.frameLength = frameCount
            data.withUnsafeBytes { rawBuf in
                if let base = rawBuf.baseAddress {
                    memcpy(dst, base, Int(frameCount) * MemoryLayout<Int16>.size)
                }
            }
            player.scheduleBuffer(buffer, completionHandler: nil)
        }
    }

    func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            self.playerNode?.stop()
            self.engine?.inputNode.removeTap(onBus: 0)
            self.engine?.stop()
            self.playerNode = nil
            self.engine = nil
        }
    }
}

// MARK: - Capture Caméra Locale + Aperçu + Trames JPEG `0x02` (Viple Visio)

#if canImport(UIKit)
public final class VisioCameraCaptureBox: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    public let session = AVCaptureSession()
    public var onCapturedJPEGFrame: (@Sendable (Data) -> Void)?

    private let queue = DispatchQueue(label: "com.viplenetwork.chatme.visio.camera")
    // Utilise le rendu CPU CoreImage pour éviter tout kill iOS gpus_ReturnNotPermittedKillClient (0xdeadfa11) lors d'une mise en arrière-plan
    private let ciContext = CIContext(options: [.useSoftwareRenderer: true])
    private let stateLock = NSLock()
    private var isSuspendedInBackground: Bool = false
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
            self.stop()
        }
        fgObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            self.stateLock.lock()
            self.isSuspendedInBackground = false
            self.stateLock.unlock()
        }
    }

    deinit {
        if let b = bgObserver { NotificationCenter.default.removeObserver(b) }
        if let f = fgObserver { NotificationCenter.default.removeObserver(f) }
    }

    public func start(front: Bool) {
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

    public func stop() {
        queue.async { [weak self] in
            guard let self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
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
        guard now - lastFrameSentTime >= 0.12, // ~8 ips fluides & sobres en bande passante
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        lastFrameSentTime = now

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }
        let uiImage = UIImage(cgImage: cgImage)
        if let jpegData = uiImage.jpegData(compressionQuality: 0.48) {
            onCapturedJPEGFrame?(jpegData)
        }
    }
}
#endif
