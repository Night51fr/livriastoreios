import SwiftUI
import AVFoundation
import AVKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
#if canImport(UIKit)
import UIKit
#endif
#if canImport(QuickLook)
import QuickLook
#endif

// MARK: - Médias Avancés, Vidéo-Bulles Rondes, Vue Unique, Effets Plein Écran, Stickers Détourés & Visionneuse Fichiers (`ChatMeMegaMediaAndEffectsViews.swift` • Swift 6)

// MARK: 1. Superposition d'Effets Plein Écran (Confettis, Feux d'artifice, Cœurs)

public struct FullScreenMessageEffectOverlay: View {
    public let effect: String
    @State private var startDate = Date()

    public init(effect: String) {
        self.effect = effect
    }

    private var symbols: [String] {
        switch effect {
        case "hearts": return ["❤️", "💖", "💘", "✨", "🥰"]
        case "fireworks": return ["🎆", "🎇", "✨", "🌟", "💥"]
        default: return ["🎉", "🎊", "✨", "🎈", "🥳", "💎"]
        }
    }

    public var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = timeline.date.timeIntervalSince(startDate)
            Canvas { context, size in
                let syms = symbols
                for i in 0..<38 {
                    let seed = Double(i * 73 + 19)
                    let xRatio = ((seed * 0.61803398875).truncatingRemainder(dividingBy: 1.0))
                    let speed = 130.0 + Double((i * 29) % 140)
                    let startY = -40.0 - Double((i * 43) % 180)
                    let sway = sin(elapsed * 3.2 + seed) * 24.0
                    let y = startY + elapsed * speed
                    let x = xRatio * size.width + sway
                    let fade = max(0.0, min(1.0, 1.0 - max(0, elapsed - 2.3) / 0.9))

                    var copy = context
                    copy.opacity = fade
                    let emoji = syms[i % syms.count]
                    let resolved = copy.resolve(Text(emoji).font(.system(size: CGFloat(20 + (i % 14)))))
                    copy.draw(resolved, at: CGPoint(x: x, y: y))
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

public struct SendEffectPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let draftPreview: String
    public let onSendWithEffect: (String) -> Void

    private let effects: [(id: String, title: String, subtitle: String, icon: String, tint: Color)] = [
        ("slam", "Impact", "La bulle atterrit avec un rebond puissant", "bolt.circle.fill", ChatMePalette.electricBlue),
        ("gentle", "Doux", "Apparition progressive et délicate", "wind", ChatMePalette.aquaMint),
        ("invisible_ink", "Encre invisible", "Flouté jusqu'à ce que le destinataire gratte la bulle", "sparkles", ChatMePalette.violetPulse),
        ("confetti", "Confettis plein écran", "Pluie festive de confettis dans toute la discussion", "party.popper.fill", ChatMePalette.starAmber),
        ("fireworks", "Feux d'artifice", "Explosion lumineuse plein écran à l'ouverture", "sparkles.tv.fill", Color(chatMeHex: "#EC4899")),
        ("hearts", "Pluie de cœurs", "Envolée de cœurs plein écran", "heart.circle.fill", ChatMePalette.dangerRed)
    ]

    public init(draftPreview: String, onSendWithEffect: @escaping (String) -> Void) {
        self.draftPreview = draftPreview
        self.onSendWithEffect = onSendWithEffect
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Aperçu du message") {
                    Text(draftPreview.isEmpty ? "Votre message…" : draftPreview)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ChatMePalette.brandGradient))
                        .padding(.vertical, 4)
                }

                Section("Choisir un effet d'envoi") {
                    ForEach(effects, id: \.id) { ef in
                        Button {
                            dismiss()
                            onSendWithEffect(ef.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: ef.icon)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(ef.tint)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(ef.tint.opacity(0.14)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(ef.title)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.primary)
                                    Text(ef.subtitle)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "paperplane.circle.fill")
                                    .font(.system(size: 22))
                                    .foregroundStyle(ef.tint)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            .navigationTitle("Effets d'envoi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

// MARK: 2. Visionneuse Sécurisée « Vue Unique » + Détection Capture d'Écran

public struct ViewOnceSecureViewer: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public let messageId: Int
    public let mediaURL: URL
    public let kind: String

    @State private var didTriggerScreenshotWarning: Bool = false

    public init(conversationId: Int, messageId: Int, mediaURL: URL, kind: String) {
        self.conversationId = conversationId
        self.messageId = messageId
        self.mediaURL = mediaURL
        self.kind = kind
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            VStack {
                Spacer()
                if kind == "video" {
                    VideoPlayer(player: AVPlayer(url: mediaURL))
                        .frame(maxWidth: .infinity, maxHeight: 520)
                } else {
                    AsyncImage(url: mediaURL) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFit()
                        default:
                            ProgressView().tint(.white)
                        }
                    }
                    .padding()
                }
                Spacer()
            }

            HStack {
                Label("Vue unique · Destruction à la fermeture", systemImage: "1.circle.fill")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.white.opacity(0.16)))

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)

            if didTriggerScreenshotWarning {
                VStack {
                    Spacer()
                    Label("Capture d'écran détectée — l'expéditeur a été prévenu.", systemImage: "camera.viewfinder")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(ChatMePalette.dangerRed))
                        .padding(.bottom, 30)
                }
            }
        }
        #if canImport(UIKit)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
            didTriggerScreenshotWarning = true
            ChatMeHaptics.medium()
            Task {
                await vm.reportScreenshotInChat(conversationId: conversationId, messageId: messageId)
            }
        }
        #endif
    }
}

// MARK: 3. Vidéo-Bulles Rondes Instantanées (Lecture Circulaire + Enregistreur Caméra)

public struct VideoNoteCircularBubbleView: View {
    public let url: URL
    public let durationSeconds: Double
    @State private var player: AVPlayer? = nil
    @State private var isMuted: Bool = true
    @State private var isPlaying: Bool = false

    public init(url: URL, durationSeconds: Double) {
        self.url = url
        self.durationSeconds = durationSeconds
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                if let player {
                    VideoPlayer(player: player)
                        .disabled(true)
                        .scaledToFill()
                        .frame(width: 188, height: 188)
                        .clipShape(Circle())
                } else {
                    Circle()
                        .fill(Color.black.opacity(0.35))
                        .frame(width: 188, height: 188)
                        .overlay(ProgressView().tint(.white))
                }

                Circle()
                    .strokeBorder(ChatMePalette.brandGradient, lineWidth: 3)
                    .frame(width: 188, height: 188)
            }
            .contentShape(Circle())
            .onTapGesture {
                guard let player else { return }
                isMuted.toggle()
                player.isMuted = isMuted
                if player.timeControlStatus != .playing {
                    player.seek(to: .zero)
                    player.play()
                    isPlaying = true
                }
                ChatMeHaptics.light()
            }

            HStack(spacing: 4) {
                Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10, weight: .bold))
                if durationSeconds > 0 {
                    Text(ChatMeDateFormatter.durationLabel(seconds: durationSeconds))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.68)))
            .offset(x: -4, y: -6)
        }
        .onAppear {
            let p = AVPlayer(url: url)
            p.isMuted = true
            p.actionAtItemEnd = .none
            self.player = p
            p.play()
            isPlaying = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { note in
            if let item = note.object as? AVPlayerItem, item === player?.currentItem {
                player?.seek(to: .zero)
                player?.play()
            }
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

#if canImport(UIKit)
@MainActor
private final class CircularVideoRecorderController: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate {
    @Published var isRecording: Bool = false
    @Published var elapsedSeconds: Double = 0
    @Published var recordedFileURL: URL? = nil
    @Published var errorMessage: String? = nil

    let session = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private var useFrontCamera: Bool = true
    private var timer: Timer? = nil

    func configureSession() {
        Task {
            let camGranted = await AVCaptureDevice.requestAccess(for: .video)
            let micGranted = await AVCaptureDevice.requestAccess(for: .audio)
            guard camGranted else {
                self.errorMessage = "Autorisez la caméra dans les Réglages de l'iPhone."
                return
            }
            setupInputs(withAudio: micGranted)
        }
    }

    private func setupInputs(withAudio: Bool) {
        session.beginConfiguration()
        session.sessionPreset = .medium
        for input in session.inputs { session.removeInput(input) }

        let pos: AVCaptureDevice.Position = useFrontCamera ? .front : .back
        if let videoDev = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: pos),
           let vIn = try? AVCaptureDeviceInput(device: videoDev),
           session.canAddInput(vIn) {
            session.addInput(vIn)
        }
        if withAudio,
           let audioDev = AVCaptureDevice.default(for: .audio),
           let aIn = try? AVCaptureDeviceInput(device: audioDev),
           session.canAddInput(aIn) {
            session.addInput(aIn)
        }
        if !session.outputs.contains(movieOutput), session.canAddOutput(movieOutput) {
            movieOutput.maxRecordedDuration = CMTime(seconds: 60, preferredTimescale: 600)
            session.addOutput(movieOutput)
        }
        session.commitConfiguration()
        nonisolated(unsafe) let capSession = session
        DispatchQueue.global(qos: .userInitiated).async {
            if !capSession.isRunning {
                capSession.startRunning()
            }
        }
    }

    func flipCamera() {
        guard !isRecording else { return }
        useFrontCamera.toggle()
        setupInputs(withAudio: true)
    }

    func startRecording() {
        guard !movieOutput.isRecording else { return }
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("vnote_\(UUID().uuidString).mp4")
        recordedFileURL = nil
        elapsedSeconds = 0
        isRecording = true
        movieOutput.startRecording(to: outURL, recordingDelegate: self)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isRecording else { return }
                self.elapsedSeconds += 0.2
                if self.elapsedSeconds >= 60 {
                    self.stopRecording()
                }
            }
        }
    }

    func stopRecording() {
        timer?.invalidate()
        timer = nil
        if movieOutput.isRecording {
            movieOutput.stopRecording()
        }
        isRecording = false
    }

    func tearDown() {
        stopRecording()
        nonisolated(unsafe) let capSession = session
        DispatchQueue.global(qos: .utility).async {
            if capSession.isRunning {
                capSession.stopRunning()
            }
        }
    }

    nonisolated func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL, from connections: [AVCaptureConnection], error: Error?) {
        Task { @MainActor in
            self.isRecording = false
            if error == nil {
                self.recordedFileURL = outputFileURL
            } else {
                self.errorMessage = error?.localizedDescription
            }
        }
    }
}

private struct CameraPreviewCircleRepresentable: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.videoPreviewLayer.session = session
        v.videoPreviewLayer.videoGravity = .resizeAspectFill
        return v
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.videoPreviewLayer.session = session
    }

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
#endif

public struct VideoNoteRecorderSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public let isSilent: Bool

    #if canImport(UIKit)
    @StateObject private var recorder = CircularVideoRecorderController()
    #endif
    @State private var isUploading: Bool = false

    public init(conversationId: Int, isSilent: Bool = false) {
        self.conversationId = conversationId
        self.isSilent = isSilent
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                #if canImport(UIKit)
                ZStack {
                    CameraPreviewCircleRepresentable(session: recorder.session)
                        .frame(width: 260, height: 260)
                        .clipShape(Circle())

                    Circle()
                        .stroke(Color.white.opacity(0.22), lineWidth: 5)
                        .frame(width: 268, height: 268)

                    Circle()
                        .trim(from: 0, to: min(1.0, recorder.elapsedSeconds / 60.0))
                        .stroke(ChatMePalette.dangerRed, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 268, height: 268)
                }

                Text(ChatMeDateFormatter.durationLabel(seconds: recorder.elapsedSeconds))
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundStyle(recorder.isRecording ? ChatMePalette.dangerRed : .primary)

                if let err = recorder.errorMessage {
                    Text(err)
                        .font(.system(size: 13))
                        .foregroundStyle(ChatMePalette.dangerRed)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }

                HStack(spacing: 28) {
                    Button {
                        recorder.flipCamera()
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                            .font(.system(size: 20, weight: .bold))
                            .frame(width: 50, height: 50)
                            .background(Circle().fill(Color.secondary.opacity(0.15)))
                    }
                    .disabled(recorder.isRecording || isUploading)

                    if let fileURL = recorder.recordedFileURL {
                        Button {
                            guard !isUploading else { return }
                            isUploading = true
                            Task {
                                if let data = try? Data(contentsOf: fileURL) {
                                    await vm.sendVideoNoteBubble(
                                        videoData: data,
                                        duration: max(1, recorder.elapsedSeconds),
                                        in: conversationId,
                                        isSilent: isSilent
                                    )
                                    try? FileManager.default.removeItem(at: fileURL)
                                }
                                isUploading = false
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isUploading {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "paperplane.fill")
                                }
                                Text("Envoyer la vidéo-bulle")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 14)
                            .background(Capsule().fill(ChatMePalette.brandGradient))
                        }
                        .disabled(isUploading)
                    } else {
                        Button {
                            if recorder.isRecording {
                                recorder.stopRecording()
                            } else {
                                recorder.startRecording()
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .stroke(ChatMePalette.dangerRed, lineWidth: 4)
                                    .frame(width: 72, height: 72)
                                RoundedRectangle(cornerRadius: recorder.isRecording ? 8 : 30, style: .continuous)
                                    .fill(ChatMePalette.dangerRed)
                                    .frame(width: recorder.isRecording ? 28 : 56, height: recorder.isRecording ? 28 : 56)
                            }
                        }
                    }
                }
                #endif

                Spacer()
            }
            .navigationTitle("Vidéo-bulle (60s)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        #if canImport(UIKit)
                        recorder.tearDown()
                        #endif
                        dismiss()
                    }
                }
            }
            #if canImport(UIKit)
            .onAppear {
                recorder.configureSession()
            }
            .onDisappear {
                recorder.tearDown()
            }
            #endif
        }
    }
}

// MARK: 4. Studio de Détourage Photo en 1 Toucher -> Sticker Maison (`VNGenerateForegroundInstanceMaskRequest`)

#if canImport(UIKit)
public enum SubjectCutoutExtractor {
    public static func isolateSubjectPNG(from sourceImage: UIImage) -> Data? {
        guard let cgImg = sourceImage.cgImage else { return sourceImage.pngData() }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: cgImg, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first else {
                return resizeStickerPNG(sourceImage)
            }
            let maskBuffer = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
            let ciInput = CIImage(cgImage: cgImg)
            let ciMask = CIImage(cvPixelBuffer: maskBuffer)
            let filter = CIFilter.blendWithMask()
            filter.inputImage = ciInput
            filter.maskImage = ciMask
            filter.backgroundImage = CIImage.empty()
            let context = CIContext()
            if let outCI = filter.outputImage,
               let outCG = context.createCGImage(outCI, from: ciInput.extent) {
                return resizeStickerPNG(UIImage(cgImage: outCG, scale: sourceImage.scale, orientation: sourceImage.imageOrientation))
            }
        } catch {}
        return resizeStickerPNG(sourceImage)
    }

    private static func resizeStickerPNG(_ img: UIImage) -> Data? {
        let maxSide: CGFloat = 512
        let size = img.size
        guard size.width > 0, size.height > 0 else { return img.pngData() }
        let ratio = min(maxSide / size.width, maxSide / size.height, 1.0)
        let target = CGSize(width: size.width * ratio, height: size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: target)
        let rendered = renderer.image { _ in
            img.draw(in: CGRect(origin: .zero, size: target))
        }
        return rendered.pngData()
    }
}
#endif

// MARK: 5. Éditeur Média Complet Avant Envoi (Recadrage, Dessin, Texte, Floutage Rapide, Vue Unique & HD)

#if canImport(UIKit)
public struct PreSendPhotoEditorSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let originalImage: UIImage
    public let initialCaption: String
    public let onConfirmSend: (_ finalData: Data, _ mimeType: String, _ caption: String, _ isViewOnce: Bool, _ isHdMedia: Bool) -> Void

    private struct StrokePath: Identifiable {
        let id = UUID()
        var points: [CGPoint]
        var color: Color
        var isBlurBrush: Bool
    }

    @State private var caption: String
    @State private var isViewOnce: Bool = false
    @State private var isHdQuality: Bool = false
    @State private var activeTool: String = "none" // "none" | "draw" | "blur" | "text"
    @State private var drawColor: Color = Color(chatMeHex: "#EF4444")
    @State private var strokes: [StrokePath] = []
    @State private var currentPoints: [CGPoint] = []
    @State private var overlayText: String = ""
    @State private var textOffset: CGSize = .zero
    @State private var squareCrop: Bool = false

    public init(
        originalImage: UIImage,
        initialCaption: String = "",
        onConfirmSend: @escaping (_ finalData: Data, _ mimeType: String, _ caption: String, _ isViewOnce: Bool, _ isHdMedia: Bool) -> Void
    ) {
        self.originalImage = originalImage
        self.initialCaption = initialCaption
        _caption = State(initialValue: initialCaption)
        self.onConfirmSend = onConfirmSend
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 12) {
                    toolToggleButton(id: "draw", icon: "pencil.tip.crop.circle.fill", label: "Dessiner")
                    toolToggleButton(id: "blur", icon: "checkerboard.rectangle", label: "Flouter")
                    toolToggleButton(id: "text", icon: "textformat", label: "Texte")
                    Button {
                        squareCrop.toggle()
                    } label: {
                        Label(squareCrop ? "1:1" : "Original", systemImage: "crop")
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(squareCrop ? ChatMePalette.electricBlue : Color.white.opacity(0.14)))
                            .foregroundStyle(.white)
                    }
                    if !strokes.isEmpty {
                        Button {
                            _ = strokes.popLast()
                        } label: {
                            Image(systemName: "arrow.uturn.backward.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.horizontal, 14)

                if activeTool == "text" {
                    TextField("Texte sur la photo…", text: $overlayText)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal, 16)
                }

                GeometryReader { geo in
                    ZStack {
                        Image(uiImage: originalImage)
                            .resizable()
                            .aspectRatio(squareCrop ? 1.0 : nil, contentMode: squareCrop ? .fill : .fit)
                            .frame(maxWidth: geo.size.width, maxHeight: geo.size.height)
                            .clipped()

                        Canvas { context, _ in
                            for st in strokes {
                                var path = Path()
                                guard let first = st.points.first else { continue }
                                path.move(to: first)
                                for pt in st.points.dropFirst() { path.addLine(to: pt) }
                                if st.isBlurBrush {
                                    context.stroke(path, with: .color(Color.gray.opacity(0.92)), style: StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round))
                                } else {
                                    context.stroke(path, with: .color(st.color), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                                }
                            }
                            if !currentPoints.isEmpty {
                                var path = Path()
                                path.move(to: currentPoints[0])
                                for pt in currentPoints.dropFirst() { path.addLine(to: pt) }
                                context.stroke(
                                    path,
                                    with: .color(activeTool == "blur" ? Color.gray.opacity(0.92) : drawColor),
                                    style: StrokeStyle(lineWidth: activeTool == "blur" ? 26 : 5, lineCap: .round, lineJoin: .round)
                                )
                            }
                        }
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { val in
                                    guard activeTool == "draw" || activeTool == "blur" else { return }
                                    currentPoints.append(val.location)
                                }
                                .onEnded { _ in
                                    guard !currentPoints.isEmpty else { return }
                                    strokes.append(StrokePath(points: currentPoints, color: drawColor, isBlurBrush: activeTool == "blur"))
                                    currentPoints = []
                                }
                        )

                        if !overlayText.isEmpty {
                            Text(overlayText)
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.65)))
                                .offset(textOffset)
                                .gesture(
                                    DragGesture()
                                        .onChanged { val in textOffset = val.translation }
                                )
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }

                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Button {
                            isViewOnce.toggle()
                            ChatMeHaptics.light()
                        } label: {
                            Label(isViewOnce ? "Vue unique (1×)" : "Vue normale", systemImage: isViewOnce ? "1.circle.fill" : "1.circle")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(isViewOnce ? ChatMePalette.aquaMint : Color.white.opacity(0.14)))
                                .foregroundStyle(isViewOnce ? .black : .white)
                        }

                        Button {
                            isHdQuality.toggle()
                            ChatMeHaptics.light()
                        } label: {
                            Label(isHdQuality ? "HD Sans compression" : "Qualité Standard", systemImage: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(isHdQuality ? ChatMePalette.electricBlue : Color.white.opacity(0.14)))
                                .foregroundStyle(.white)
                        }
                        Spacer()
                    }

                    HStack(spacing: 10) {
                        TextField("Ajouter une légende…", text: $caption)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(Color.white.opacity(0.14)))
                            .foregroundStyle(.white)

                        Button {
                            let rendered = renderEditedImage()
                            let outData: Data
                            let mime: String
                            if isHdQuality, let png = rendered.pngData() {
                                outData = png
                                mime = "image/png"
                            } else {
                                outData = rendered.jpegData(compressionQuality: isHdQuality ? 0.98 : 0.85) ?? Data()
                                mime = "image/jpeg"
                            }
                            dismiss()
                            onConfirmSend(outData, mime, caption, isViewOnce, isHdQuality)
                        } label: {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 44)
                                .background(Circle().fill(ChatMePalette.brandGradient))
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 12)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Éditer avant envoi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private func toolToggleButton(id: String, icon: String, label: String) -> some View {
        let active = activeTool == id
        return Button {
            activeTool = active ? "none" : id
        } label: {
            Label(label, systemImage: icon)
                .font(.system(size: 12, weight: .bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(Capsule().fill(active ? ChatMePalette.electricBlue : Color.white.opacity(0.14)))
                .foregroundStyle(.white)
        }
    }

    private func renderEditedImage() -> UIImage {
        let targetSize = squareCrop
            ? CGSize(width: min(originalImage.size.width, originalImage.size.height), height: min(originalImage.size.width, originalImage.size.height))
            : originalImage.size
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { ctx in
            originalImage.draw(in: CGRect(origin: .zero, size: targetSize))
            let scaleX = targetSize.width / 360.0
            let scaleY = targetSize.height / 460.0
            for st in strokes {
                guard let first = st.points.first else { continue }
                let bezier = UIBezierPath()
                bezier.move(to: CGPoint(x: first.x * scaleX, y: first.y * scaleY))
                for pt in st.points.dropFirst() {
                    bezier.addLine(to: CGPoint(x: pt.x * scaleX, y: pt.y * scaleY))
                }
                bezier.lineCapStyle = .round
                bezier.lineJoinStyle = .round
                bezier.lineWidth = (st.isBlurBrush ? 28 : 6) * max(1, scaleX * 0.65)
                if st.isBlurBrush {
                    UIColor.darkGray.withAlphaComponent(0.95).setStroke()
                } else {
                    UIColor(st.color).setStroke()
                }
                bezier.stroke()
            }
            if !overlayText.isEmpty {
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.boldSystemFont(ofSize: max(24, targetSize.width * 0.055)),
                    .foregroundColor: UIColor.white,
                    .backgroundColor: UIColor.black.withAlphaComponent(0.6)
                ]
                let ns = NSString(string: " \(overlayText) ")
                let sz = ns.size(withAttributes: attrs)
                let pt = CGPoint(
                    x: max(12, (targetSize.width - sz.width) / 2 + textOffset.width * scaleX),
                    y: max(12, (targetSize.height - sz.height) / 2 + textOffset.height * scaleY)
                )
                ns.draw(at: pt, withAttributes: attrs)
            }
        }
    }
}
#endif

// MARK: 6. Visionneuse Native Intégrée de Gros Fichiers (PDF, ZIP, Documents, Audio)

#if canImport(QuickLook) && canImport(UIKit)
private struct QuickLookLocalFilePreview: UIViewControllerRepresentable {
    let localFileURL: URL

    func makeCoordinator() -> Coordinator {
        Coordinator(url: localFileURL)
    }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let vc = QLPreviewController()
        vc.dataSource = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource, @unchecked Sendable {
        let url: URL
        init(url: URL) { self.url = url }
        nonisolated func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        nonisolated func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
#endif

public struct InAppDocumentQuickLookSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let remoteURL: URL
    public let fileName: String

    @State private var localURL: URL? = nil
    @State private var isDownloading: Bool = true
    @State private var errorText: String? = nil

    public init(remoteURL: URL, fileName: String) {
        self.remoteURL = remoteURL
        self.fileName = fileName
    }

    public var body: some View {
        NavigationStack {
            Group {
                if isDownloading {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Chargement de « \(fileName) »…")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                } else if let err = errorText {
                    VStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(ChatMePalette.starAmber)
                        Text(err)
                            .font(.system(size: 14))
                            .multilineTextAlignment(.center)
                    }
                    .padding()
                } else if let localURL {
                    #if canImport(QuickLook) && canImport(UIKit)
                    QuickLookLocalFilePreview(localFileURL: localURL)
                        .ignoresSafeArea(edges: .bottom)
                    #else
                    Text(fileName)
                    #endif
                }
            }
            .navigationTitle(fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                if let localURL {
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: localURL) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
            .task {
                do {
                    let data = try await ChatMeAPIClient.shared.downloadRawData(from: remoteURL)
                    let safeName = fileName.isEmpty ? "document.pdf" : fileName
                    let dest = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)
                    try data.write(to: dest, options: .atomic)
                    self.localURL = dest
                    self.isDownloading = false
                } catch {
                    self.errorText = error.localizedDescription
                    self.isDownloading = false
                }
            }
        }
    }
}
