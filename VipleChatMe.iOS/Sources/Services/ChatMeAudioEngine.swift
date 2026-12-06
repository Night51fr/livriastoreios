import Foundation
import AVFoundation
import Speech
import Combine

// MARK: - Moteur Audio Natif « Messages Vocaux .m4a, Vitesse x1 / x1,5 / x2 & Transcription Automatique » (`ChatMeAudioEngine.swift` • Swift 6)

private final class SpeechContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var resumed = false
    private let continuation: CheckedContinuation<String?, Never>
    var latestBestText: String = ""

    init(_ continuation: CheckedContinuation<String?, Never>) {
        self.continuation = continuation
    }

    func updatePartial(_ text: String) {
        lock.lock()
        defer { lock.unlock() }
        if !text.isEmpty {
            latestBestText = text
        }
    }

    func finish(_ finalValue: String?) {
        lock.lock()
        if resumed {
            lock.unlock()
            return
        }
        resumed = true
        let fallback = latestBestText
        lock.unlock()
        let chosen = (finalValue?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? finalValue
            : (fallback.isEmpty ? nil : fallback)
        continuation.resume(returning: chosen)
    }
}

@MainActor
public final class ChatMeAudioEngine: NSObject, ObservableObject {
    public static let shared = ChatMeAudioEngine()

    public static let supportedRates: [Float] = [1.0, 1.5, 2.0]
    private static let savedRateKey = "viple.chatme.voice.playbackRate.v1"

    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var recordingElapsed: TimeInterval = 0
    @Published public private(set) var liveWaveformSamples: [Double] = []

    @Published public private(set) var playingMessageId: Int? = nil
    @Published public private(set) var isPlayingAudio: Bool = false
    @Published public private(set) var playbackProgress: Double = 0
    @Published public private(set) var playbackRate: Float = 1.0

    @Published public private(set) var transcriptsByMessageId: [Int: String] = [:]
    @Published public private(set) var transcribingMessageIds: Set<Int> = []
    private var attemptedTranscriptionIds: Set<Int> = []

    private var recorder: AVAudioRecorder?
    private var currentRecordingURL: URL?
    private var meterTask: Task<Void, Never>?

    private var player: AVAudioPlayer?
    private var progressTask: Task<Void, Never>?
    private var cachedAudioFiles: [String: URL] = [:]

    public override init() {
        super.init()
        let stored = UserDefaults.standard.float(forKey: Self.savedRateKey)
        if stored == 1.0 || stored == 1.5 || stored == 2.0 {
            self.playbackRate = stored
        }
    }

    public static func formatRateLabel(_ rate: Float) -> String {
        if abs(rate - 1.5) < 0.1 { return "x1,5" }
        if abs(rate - 2.0) < 0.1 { return "x2" }
        return "x1"
    }

    public var playbackRateLabel: String {
        Self.formatRateLabel(playbackRate)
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

    // MARK: - 2. Lecture de Message Vocal avec Choix Direct `x1 / x1,5 / x2`

    private func resolveOrDownloadVoiceFile(for message: ChatMeMessage) async throws -> URL {
        guard let remoteURL = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) else {
            throw URLError(.badURL)
        }
        if let cached = cachedAudioFiles[remoteURL.absoluteString],
           FileManager.default.fileExists(atPath: cached.path) {
            return cached
        }
        let data = try await ChatMeAPIClient.shared.downloadRawData(from: remoteURL)
        let dst = FileManager.default.temporaryDirectory
            .appendingPathComponent("chatme_play_\(message.id).m4a")
        try data.write(to: dst, options: .atomic)
        cachedAudioFiles[remoteURL.absoluteString] = dst
        return dst
    }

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

        do {
            let localFileURL = try await resolveOrDownloadVoiceFile(for: message)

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

    public func setPlaybackRate(_ rate: Float) {
        let clamped: Float
        if abs(rate - 1.5) < 0.2 {
            clamped = 1.5
        } else if rate >= 1.8 {
            clamped = 2.0
        } else {
            clamped = 1.0
        }
        playbackRate = clamped
        UserDefaults.standard.set(clamped, forKey: Self.savedRateKey)
        if let p = player {
            p.rate = clamped
        }
        ChatMeHaptics.light()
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
        setPlaybackRate(next)
    }

    // MARK: - 3. Transcription Vocale Automatique (`SFSpeechRecognizer` + Persistance Serveur)

    public func resolvedTranscript(for message: ChatMeMessage) -> String? {
        if !message.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return message.transcript
        }
        if let local = transcriptsByMessageId[message.id], !local.isEmpty {
            return local
        }
        return nil
    }

    public func ensureTranscript(for message: ChatMeMessage, forceRetry: Bool = false) async {
        guard message.kind == "voice", !message.deletedForEveryone else { return }
        if !message.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            transcriptsByMessageId[message.id] = message.transcript
            return
        }
        if !forceRetry {
            if transcriptsByMessageId[message.id] != nil || attemptedTranscriptionIds.contains(message.id) {
                return
            }
        }
        guard !transcribingMessageIds.contains(message.id) else { return }

        attemptedTranscriptionIds.insert(message.id)
        transcribingMessageIds.insert(message.id)
        defer { transcribingMessageIds.remove(message.id) }

        let authStatus = await Self.requestSpeechAuthorizationIfNeeded()
        guard authStatus == .authorized else { return }

        guard let localURL = try? await resolveOrDownloadVoiceFile(for: message) else { return }

        // Essayer Français puis langue de l'appareil puis Anglais
        let candidateLocales = Array(NSOrderedSet(array: [
            "fr-FR",
            Locale.current.identifier,
            "en-US"
        ]).compactMap { $0 as? String })

        for locId in candidateLocales {
            if let text = await Self.recognizeSpeechInFile(url: localURL, localeIdentifier: locId),
               !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
                self.transcriptsByMessageId[message.id] = clean
                await ChatMeAPIClient.shared.postFireAndForget(
                    "/messages/\(message.id)/transcript",
                    body: ["transcript": clean]
                )
                return
            }
        }
    }

    public func transcribeVoiceData(_ data: Data) async -> String? {
        guard !data.isEmpty else { return nil }
        let authStatus = await Self.requestSpeechAuthorizationIfNeeded()
        guard authStatus == .authorized else { return nil }

        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("chatme_transcribe_\(UUID().uuidString).m4a")
        defer { try? FileManager.default.removeItem(at: tmp) }
        guard (try? data.write(to: tmp, options: .atomic)) != nil else { return nil }

        if let fr = await Self.recognizeSpeechInFile(url: tmp, localeIdentifier: "fr-FR"), !fr.isEmpty {
            return fr
        }
        return await Self.recognizeSpeechInFile(url: tmp, localeIdentifier: Locale.current.identifier)
    }

    nonisolated private static func requestSpeechAuthorizationIfNeeded() async -> SFSpeechRecognizerAuthorizationStatus {
        let current = SFSpeechRecognizer.authorizationStatus()
        if current != .notDetermined {
            return current
        }
        return await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status)
            }
        }
    }

    nonisolated private static func recognizeSpeechInFile(url: URL, localeIdentifier: String) async -> String? {
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier)),
              recognizer.isAvailable else {
            return nil
        }

        let req = SFSpeechURLRecognitionRequest(url: url)
        req.shouldReportPartialResults = true
        if #available(iOS 16.0, *) {
            req.addsPunctuation = true
        }

        return await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            let box = SpeechContinuationBox(continuation)
            let task = recognizer.recognitionTask(with: req) { result, error in
                if let result {
                    let formatted = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    box.updatePartial(formatted)
                    if result.isFinal {
                        box.finish(formatted)
                        return
                    }
                }
                if error != nil {
                    box.finish(nil)
                }
            }

            DispatchQueue.global().asyncAfter(deadline: .now() + 14.0) {
                task.cancel()
                box.finish(nil)
            }
        }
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
        // Ne JAMAIS désactiver AVAudioSession lorsqu'un appel CallKit, un appel Visio ou un salon vocal communautaire est actif !
        if ChatMeCallKitManager.hasActiveManagedCall
            || ChatMeVisioCallEngine.shared.isAudioSessionNeededByVisio
            || ChatMeViewModel.shared.activeCall != nil
            || ChatMeViewModel.shared.activeGroupCall != nil
            || ChatMeViewModel.shared.activeCommunityVoiceChannel != nil {
            return
        }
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
