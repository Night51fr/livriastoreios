import Foundation
import AVFoundation
import Combine

// MARK: - Moteur Audio Natif « Messages Vocaux .m4a & Lecture Vitesse 1x/1.5x/2x » (`ChatMeAudioEngine.swift` • Swift 6)

@MainActor
public final class ChatMeAudioEngine: NSObject, ObservableObject {
    public static let shared = ChatMeAudioEngine()

    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var recordingElapsed: TimeInterval = 0
    @Published public private(set) var liveWaveformSamples: [Double] = []

    @Published public private(set) var playingMessageId: Int? = nil
    @Published public private(set) var isPlayingAudio: Bool = false
    @Published public private(set) var playbackProgress: Double = 0
    @Published public private(set) var playbackRate: Float = 1.0

    private var recorder: AVAudioRecorder?
    private var currentRecordingURL: URL?
    private var meterTask: Task<Void, Never>?

    private var player: AVAudioPlayer?
    private var progressTask: Task<Void, Never>?
    private var cachedAudioFiles: [String: URL] = [:]

    public override init() {
        super.init()
    }

    // MARK: - 1. Enregistrement Vocal AAC `.m4a` (AVAudioSession sans API dépréciée)

    public func startRecording() async -> Bool {
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = await AVAudioApplication.requestRecordPermission()
        } else {
            granted = true
        }
        guard granted else { return false }

        stopPlayback()

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try audioSession.setActive(true)

            let fileURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("chatme_voice_\(UUID().uuidString).m4a")
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]

            let rec = try AVAudioRecorder(url: fileURL, settings: settings)
            rec.isMeteringEnabled = true
            rec.prepareToRecord()
            guard rec.record() else { return false }

            self.recorder = rec
            self.currentRecordingURL = fileURL
            self.isRecording = true
            self.recordingElapsed = 0
            self.liveWaveformSamples = []
            ChatMeHaptics.medium()

            meterTask?.cancel()
            meterTask = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 120_000_000)
                    guard let self, let activeRec = self.recorder, activeRec.isRecording else { break }
                    activeRec.updateMeters()
                    self.recordingElapsed = activeRec.currentTime
                    let power = activeRec.averagePower(forChannel: 0) // -160 ... 0 dB
                    let normalized = max(0.15, min(1.0, Double((power + 52.0) / 52.0)))
                    self.liveWaveformSamples.append(normalized)
                    if self.liveWaveformSamples.count > 36 {
                        self.liveWaveformSamples.removeFirst(self.liveWaveformSamples.count - 36)
                    }
                }
            }
            return true
        } catch {
            return false
        }
    }

    public func cancelRecording() {
        meterTask?.cancel()
        meterTask = nil
        recorder?.stop()
        recorder = nil
        if let url = currentRecordingURL {
            try? FileManager.default.removeItem(at: url)
        }
        currentRecordingURL = nil
        isRecording = false
        recordingElapsed = 0
        liveWaveformSamples = []
        deactivateAudioSessionSafely()
    }

    public func finishRecording() -> (data: Data, duration: Double, waveform: [Double])? {
        meterTask?.cancel()
        meterTask = nil
        guard let rec = recorder, let url = currentRecordingURL else {
            isRecording = false
            deactivateAudioSessionSafely()
            return nil
        }
        let duration = max(0.5, rec.currentTime)
        let capturedWave = liveWaveformSamples.isEmpty
            ? [0.3, 0.55, 0.8, 0.5, 0.72, 0.4, 0.68, 0.9, 0.45, 0.6]
            : liveWaveformSamples

        rec.stop()
        recorder = nil
        isRecording = false
        recordingElapsed = 0
        liveWaveformSamples = []
        deactivateAudioSessionSafely()

        defer {
            try? FileManager.default.removeItem(at: url)
            currentRecordingURL = nil
        }

        guard let data = try? Data(contentsOf: url), !data.isEmpty else {
            return nil
        }
        ChatMeHaptics.success()
        return (data, duration, capturedWave)
    }

    // MARK: - 2. Lecture de Message Vocal avec Vitesse `1x / 1.5x / 2x`

    public func togglePlayback(for message: ChatMeMessage) async {
        if playingMessageId == message.id {
            if let p = player {
                if p.isPlaying {
                    p.pause()
                    isPlayingAudio = false
                    return
                } else {
                    p.rate = playbackRate
                    p.play()
                    isPlayingAudio = true
                    return
                }
            }
        }

        stopPlayback()
        guard let remoteURL = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) else { return }

        do {
            let localFileURL: URL
            if let cached = cachedAudioFiles[remoteURL.absoluteString],
               FileManager.default.fileExists(atPath: cached.path) {
                localFileURL = cached
            } else {
                let data = try await ChatMeAPIClient.shared.downloadRawData(from: remoteURL)
                let dst = FileManager.default.temporaryDirectory
                    .appendingPathComponent("chatme_play_\(message.id).m4a")
                try data.write(to: dst, options: .atomic)
                cachedAudioFiles[remoteURL.absoluteString] = dst
                localFileURL = dst
            }

            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)

            let audioPlayer = try AVAudioPlayer(contentsOf: localFileURL)
            audioPlayer.delegate = self
            audioPlayer.enableRate = true
            audioPlayer.rate = playbackRate
            audioPlayer.prepareToPlay()
            audioPlayer.play()

            self.player = audioPlayer
            self.playingMessageId = message.id
            self.isPlayingAudio = true
            self.playbackProgress = 0

            progressTask?.cancel()
            progressTask = Task { @MainActor [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 80_000_000)
                    guard let self, let p = self.player else { break }
                    if p.duration > 0 {
                        self.playbackProgress = min(1.0, max(0.0, p.currentTime / p.duration))
                    }
                    if !p.isPlaying && self.isPlayingAudio {
                        break
                    }
                }
            }
        } catch {
            stopPlayback()
        }
    }

    public func cyclePlaybackRate() {
        let next: Float
        if playbackRate < 1.25 {
            next = 1.5
        } else if playbackRate < 1.85 {
            next = 2.0
        } else {
            next = 1.0
        }
        playbackRate = next
        if let p = player {
            p.rate = next
        }
        ChatMeHaptics.light()
    }

    public func stopPlayback() {
        progressTask?.cancel()
        progressTask = nil
        player?.stop()
        player = nil
        playingMessageId = nil
        isPlayingAudio = false
        playbackProgress = 0
        if !isRecording {
            deactivateAudioSessionSafely()
        }
    }

    public func suspendForBackground() {
        if isRecording {
            cancelRecording()
        }
        if isPlayingAudio || player != nil {
            stopPlayback()
        }
        deactivateAudioSessionSafely()
    }

    private func deactivateAudioSessionSafely() {
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
}

extension ChatMeAudioEngine: AVAudioPlayerDelegate {
    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.stopPlayback()
        }
    }
}
