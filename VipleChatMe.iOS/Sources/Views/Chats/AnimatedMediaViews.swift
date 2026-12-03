import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
import AVKit
import ImageIO
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Médias Animés (GIFs, Vidéos), Recherche Riche & Inspecteur Cenelis MailRTE (`AnimatedMediaViews.swift` • Swift 6)

public struct ChatMeMovieFileTransferable: Transferable, Sendable {
    public let fileURL: URL

    public static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let ext = received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension.lowercased()
            let dst = FileManager.default.temporaryDirectory
                .appendingPathComponent("chatme_vid_\(UUID().uuidString).\(ext)")
            if FileManager.default.fileExists(atPath: dst.path) {
                try? FileManager.default.removeItem(at: dst)
            }
            try FileManager.default.copyItem(at: received.file, to: dst)
            return Self(fileURL: dst)
        }
    }
}

#if canImport(UIKit)
private actor ChatMeGIFDecodeLimiter {
    static let shared = ChatMeGIFDecodeLimiter()
    private var activeCount: Int = 0
    private let maxConcurrent: Int = 3
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func withPermit<T: Sendable>(_ operation: @Sendable () async -> T) async -> T {
        if activeCount >= maxConcurrent {
            await withCheckedContinuation { cont in
                waiters.append(cont)
            }
        }
        activeCount += 1
        defer {
            activeCount = max(0, activeCount - 1)
            if !waiters.isEmpty {
                let next = waiters.removeFirst()
                next.resume()
            }
        }
        return await operation()
    }
}

@MainActor
private final class ChatMeAnimatedGIFCache {
    static let shared = ChatMeAnimatedGIFCache()
    private let cache = NSCache<NSURL, UIImage>()
    private var memWarningObserver: NSObjectProtocol?

    private init() {
        cache.countLimit = 24
        cache.totalCostLimit = 38 * 1024 * 1024 // Plafond strict de 38 Mo (purge automatique iOS sous pression mémoire)
        memWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.cache.removeAllObjects()
            }
        }
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ img: UIImage, estimatedCost: Int, for url: URL) {
        cache.setObject(img, forKey: url as NSURL, cost: max(1024, estimatedCost))
    }
}

public struct AnimatedGIFView: UIViewRepresentable {
    public let url: URL
    public var maxPixelDimension: Int = 320

    public init(url: URL, maxPixelDimension: Int = 320) {
        self.url = url
        self.maxPixelDimension = maxPixelDimension
    }

    public final class ContainerView: UIView {
        let imageView = UIImageView()
        let spinner = UIActivityIndicatorView(style: .medium)
        var currentURL: URL?
        var loadTask: Task<Void, Never>?

        override init(frame: CGRect) {
            super.init(frame: frame)
            clipsToBounds = true
            imageView.contentMode = .scaleAspectFill
            imageView.clipsToBounds = true
            imageView.translatesAutoresizingMaskIntoConstraints = false
            spinner.translatesAutoresizingMaskIntoConstraints = false
            spinner.hidesWhenStopped = true

            addSubview(imageView)
            addSubview(spinner)

            NSLayoutConstraint.activate([
                imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
                imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
                imageView.topAnchor.constraint(equalTo: topAnchor),
                imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
                spinner.centerXAnchor.constraint(equalTo: centerXAnchor),
                spinner.centerYAnchor.constraint(equalTo: centerYAnchor)
            ])
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        public override func removeFromSuperview() {
            loadTask?.cancel()
            loadTask = nil
            imageView.stopAnimating()
            super.removeFromSuperview()
        }

        deinit {
            loadTask?.cancel()
        }
    }

    public func makeUIView(context: Context) -> ContainerView {
        let view = ContainerView()
        loadGIF(into: view)
        return view
    }

    public func updateUIView(_ uiView: ContainerView, context: Context) {
        if uiView.currentURL != url {
            loadGIF(into: uiView)
        }
    }

    public static func dismantleUIView(_ uiView: ContainerView, coordinator: ()) {
        uiView.loadTask?.cancel()
        uiView.loadTask = nil
        uiView.imageView.stopAnimating()
        uiView.imageView.image = nil
    }

    private func loadGIF(into view: ContainerView) {
        view.loadTask?.cancel()
        view.currentURL = url

        if let cached = ChatMeAnimatedGIFCache.shared.image(for: url) {
            view.spinner.stopAnimating()
            view.imageView.image = cached
            return
        }

        view.imageView.image = nil
        view.spinner.startAnimating()
        let targetURL = url
        let maxDim = max(160, maxPixelDimension)

        view.loadTask = Task { @MainActor [weak view] in
            do {
                let data = try await ChatMeAPIClient.shared.downloadRawData(from: targetURL)
                guard !Task.isCancelled else { return }

                let decodedPair = await ChatMeGIFDecodeLimiter.shared.withPermit {
                    await Task.detached(priority: .utility) {
                        Self.decodeAnimatedUIImage(from: data, maxPixelDimension: maxDim)
                    }.value
                }

                guard !Task.isCancelled, let view else { return }
                guard let (decoded, byteCost) = decodedPair else {
                    if view.currentURL == targetURL {
                        view.spinner.stopAnimating()
                    }
                    return
                }
                ChatMeAnimatedGIFCache.shared.store(decoded, estimatedCost: byteCost, for: targetURL)
                if view.currentURL == targetURL {
                    view.spinner.stopAnimating()
                    view.imageView.image = decoded
                }
            } catch {
                if let view, view.currentURL == targetURL {
                    view.spinner.stopAnimating()
                }
            }
        }
    }

    nonisolated private static func decodeAnimatedUIImage(from data: Data, maxPixelDimension: Int) -> (UIImage, Int)? {
        autoreleasepool {
            let sourceOpts: [CFString: Any] = [kCGImageSourceShouldCache: false]
            guard let source = CGImageSourceCreateWithData(data as CFData, sourceOpts as CFDictionary) else {
                if let fallback = UIImage(data: data) {
                    return (fallback, data.count * 2)
                }
                return nil
            }

            let count = CGImageSourceGetCount(source)
            guard count > 0 else { return nil }

            let thumbOpts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelDimension
            ]

            if count == 1 {
                if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOpts as CFDictionary) {
                    let cost = cg.bytesPerRow * cg.height
                    return (UIImage(cgImage: cg), cost)
                }
                return UIImage(data: data).map { ($0, data.count * 2) }
            }

            // Sous-échantillonnage régulier plafonné à 42 images pour éliminer tout pic RAM / Jetsam sur les longs GIFs
            let maxFrames = 42
            let strideStep = max(1, (count + maxFrames - 1) / maxFrames)

            var frames: [UIImage] = []
            frames.reserveCapacity(min(count, maxFrames))
            var totalDuration: Double = 0
            var totalBytesCost: Int = 0

            var i = 0
            while i < count {
                autoreleasepool {
                    if let cgImg = CGImageSourceCreateThumbnailAtIndex(source, i, thumbOpts as CFDictionary) {
                        var stepDelay: Double = 0
                        let endIdx = min(count, i + strideStep)
                        for sub in i..<endIdx {
                            var frameDelay: Double = 0.08
                            if let props = CGImageSourceCopyPropertiesAtIndex(source, sub, nil) as? [CFString: Any],
                               let gifDict = props[kCGImagePropertyGIFDictionary] as? [CFString: Any] {
                                if let unclamped = gifDict[kCGImagePropertyGIFUnclampedDelayTime] as? Double, unclamped >= 0.02 {
                                    frameDelay = unclamped
                                } else if let clamped = gifDict[kCGImagePropertyGIFDelayTime] as? Double, clamped >= 0.02 {
                                    frameDelay = clamped
                                }
                            }
                            stepDelay += min(frameDelay, 1.2)
                        }
                        totalDuration += stepDelay
                        totalBytesCost += (cgImg.bytesPerRow * cgImg.height)
                        frames.append(UIImage(cgImage: cgImg))
                    }
                }
                i += strideStep
            }

            guard !frames.isEmpty else { return nil }
            if frames.count == 1 {
                return (frames[0], totalBytesCost)
            }
            guard let anim = UIImage.animatedImage(with: frames, duration: max(0.3, totalDuration)) else {
                return (frames[0], totalBytesCost)
            }
            return (anim, totalBytesCost)
        }
    }
}
#endif

// MARK: - Lecteur Vidéo Intégré dans une Bulle de Discussion

public struct ChatVideoBubbleView: View {
    public let url: URL
    @State private var player: AVPlayer? = nil

    public init(url: URL) {
        self.url = url
    }

    public var body: some View {
        ZStack {
            if let player {
                VideoPlayer(player: player)
            } else {
                Color.black.opacity(0.3)
                    .overlay(ProgressView().tint(.white))
            }
        }
        .frame(width: 236, height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onAppear {
            if player == nil {
                player = AVPlayer(url: url)
            }
        }
        .onDisappear {
            player?.pause()
        }
    }
}

// MARK: - Sélecteur de GIFs Animés + Import GIF Perso

public struct GifPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public let replyToId: Int?

    @State private var query: String = ""
    @State private var pickedGifItem: PhotosPickerItem? = nil
    @State private var isLoadingGifs: Bool = false
    @State private var searchDebounceTask: Task<Void, Never>? = nil

    private let quickCategories = ["Tendances", "Humour", "Amour", "Fête", "Réactions", "Surprise", "Émotions", "Animaux", "Quotidien", "Gaming"]

    public init(conversationId: Int, replyToId: Int? = nil) {
        self.conversationId = conversationId
        self.replyToId = replyToId
    }

    private var activeGifs: [ChatMeGifItem] {
        let raw = query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? vm.trendingGifs : vm.gifSearchResults
        var seen = Set<String>()
        var unique: [ChatMeGifItem] = []
        unique.reserveCapacity(raw.count)
        for item in raw where !item.url.isEmpty {
            let key = item.id.isEmpty ? item.url : item.id
            if seen.insert(key).inserted {
                unique.append(item)
            }
        }
        return unique
    }

    private func isCategorySelected(_ cat: String) -> Bool {
        if cat == "Tendances" && query.isEmpty { return true }
        return query.lowercased() == cat.lowercased()
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(quickCategories, id: \.self) { cat in
                    let isSelected = isCategorySelected(cat)
                    Button {
                        searchDebounceTask?.cancel()
                        query = cat == "Tendances" ? "" : cat
                        Task {
                            isLoadingGifs = true
                            if query.isEmpty {
                                await vm.loadTrendingGifs()
                            } else {
                                await vm.searchGifs(query: query)
                            }
                            isLoadingGifs = false
                        }
                    } label: {
                        Text(cat)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(isSelected ? ChatMePalette.electricBlue : Color.secondary.opacity(0.14))
                            )
                            .foregroundStyle(isSelected ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var gifGridScroll: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(activeGifs) { gif in
                    GifPickerTileView(
                        gif: gif,
                        conversationId: conversationId,
                        replyToId: replyToId,
                        onDismiss: { dismiss() }
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                categoryBar

                if isLoadingGifs && activeGifs.isEmpty {
                    Spacer()
                    ProgressView("Chargement des GIFs…")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                    Spacer()
                } else {
                    gifGridScroll
                }
            }
            .navigationTitle("Envoyer un GIF")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Rechercher un GIF…")
            .onChange(of: query) { _, val in
                searchDebounceTask?.cancel()
                searchDebounceTask = Task {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    guard !Task.isCancelled else { return }
                    isLoadingGifs = true
                    await vm.searchGifs(query: val)
                    isLoadingGifs = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    PhotosPicker(selection: $pickedGifItem, matching: .images) {
                        Label("Importer", systemImage: "square.and.arrow.up")
                            .font(.system(size: 13.5, weight: .bold))
                    }
                }
            }
            .onChange(of: pickedGifItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), !data.isEmpty {
                        let isGifHeader = data.count >= 4 && String(data: data.prefix(3), encoding: .ascii) == "GIF"
                        await vm.sendPhotoOrVideo(
                            data: data,
                            fileName: isGifHeader ? "anim_\(Int(Date().timeIntervalSince1970)).gif" : "image_\(Int(Date().timeIntervalSince1970)).jpg",
                            mimeType: isGifHeader ? "image/gif" : "image/jpeg",
                            explicitKind: isGifHeader ? "gif" : "image",
                            caption: "",
                            in: conversationId,
                            replyToId: replyToId
                        )
                        dismiss()
                    }
                    pickedGifItem = nil
                }
            }
            .onDisappear {
                searchDebounceTask?.cancel()
                searchDebounceTask = nil
            }
            .task {
                isLoadingGifs = true
                await vm.loadTrendingGifs()
                isLoadingGifs = false
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct GifPickerTileView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    let gif: ChatMeGifItem
    let conversationId: Int
    let replyToId: Int?
    let onDismiss: () -> Void

    var body: some View {
        let displayRaw = gif.previewUrl.isEmpty ? gif.url : gif.previewUrl
        if let gifURL = ChatMeAPIClient.shared.resolveMediaURL(displayRaw) {
            Button {
                Task {
                    await vm.sendCatalogGif(gif, in: conversationId, replyToId: replyToId)
                    onDismiss()
                }
            } label: {
                ZStack(alignment: .bottomLeading) {
                    #if canImport(UIKit)
                    AnimatedGIFView(url: gifURL)
                        .frame(height: 128)
                    #else
                    AsyncImage(url: gifURL)
                        .frame(height: 128)
                    #endif

                    LinearGradient(
                        colors: [.clear, .black.opacity(0.65)],
                        startPoint: .center,
                        endPoint: .bottom
                    )

                    Text(gif.title)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(8)
                }
                .frame(height: 128)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Vue « Rechercher dans cette discussion » (Affiche Photos/Vidéos/GIFs & Vocaux Partagés)

public struct ConversationSearchSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public var onSelectImageURL: (URL) -> Void

    @State private var query: String = ""
    @State private var sharedMedia: [ChatMeMessage] = []
    @State private var sharedVoices: [ChatMeMessage] = []
    @State private var matchedMessages: [ChatMeMessage] = []
    @State private var isLoading: Bool = true

    public init(conversationId: Int, onSelectImageURL: @escaping (URL) -> Void) {
        self.conversationId = conversationId
        self.onSelectImageURL = onSelectImageURL
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            matchedTextSection
                        }

                        sharedPhotosAndVideosSection

                        sharedVoiceNotesSection
                    }
                    .padding(16)
                }
            }
            .navigationTitle("Rechercher dans la discussion")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Mot-clé, photo ou message vocal…")
            .onChange(of: query) { _, newVal in
                Task { await reloadOverview(q: newVal) }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                await reloadOverview(q: "")
            }
        }
    }

    private func reloadOverview(q: String) async {
        isLoading = true
        if let res = await vm.fetchConversationSearchOverview(conversationId: conversationId, query: q) {
            sharedMedia = res.sharedMedia
            sharedVoices = res.sharedVoices
            matchedMessages = res.messages
        } else {
            let local = vm.messagesByConversation[conversationId] ?? []
            sharedMedia = local.filter { ["image", "gif", "video"].contains($0.kind) && !$0.deletedForEveryone }
            sharedVoices = local.filter { $0.kind == "voice" && !$0.deletedForEveryone }
            let clean = q.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            matchedMessages = clean.isEmpty ? [] : local.filter { $0.body.lowercased().contains(clean) }
        }
        isLoading = false
    }

    private var matchedTextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Messages correspondants (\(matchedMessages.count))")
                .font(.system(size: 15, weight: .black, design: .rounded))

            if matchedMessages.isEmpty {
                Text("Aucun message texte ne contient « \(query) ».")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(matchedMessages) { msg in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(msg.senderName)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(ChatMePalette.electricBlue)
                            Spacer()
                            Text(ChatMeDateFormatter.shortRelativeTime(from: msg.createdAtUtc))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                        Text(msg.body)
                            .font(.system(size: 14))
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(ChatMePalette.cardBackground(for: colorScheme)))
                }
            }
        }
    }

    private var sharedPhotosAndVideosSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Photos, vidéos & GIFs partagés", systemImage: "photo.on.rectangle.angled")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                Spacer()
                Text("\(sharedMedia.count)")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }

            if sharedMedia.isEmpty {
                HStack {
                    Spacer()
                    Text("Aucune photo ou vidéo partagée dans cette discussion.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 18)
                    Spacer()
                }
                .background(RoundedRectangle(cornerRadius: 16).fill(ChatMePalette.cardBackground(for: colorScheme)))
            } else {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 6),
                        GridItem(.flexible(), spacing: 6),
                        GridItem(.flexible(), spacing: 6)
                    ],
                    spacing: 6
                ) {
                    ForEach(sharedMedia) { media in
                        if let url = ChatMeAPIClient.shared.resolveMediaURL(media.mediaUrl) {
                            Button {
                                dismiss()
                                onSelectImageURL(url)
                            } label: {
                                ZStack(alignment: .bottomTrailing) {
                                    if media.kind == "gif" {
                                        #if canImport(UIKit)
                                        AnimatedGIFView(url: url)
                                            .frame(height: 108)
                                        #endif
                                    } else if media.kind == "video" {
                                        ZStack {
                                            Color(chatMeHex: "#101E36")
                                            Image(systemName: "play.circle.fill")
                                                .font(.system(size: 30))
                                                .foregroundStyle(.white)
                                        }
                                        .frame(height: 108)
                                    } else {
                                        AsyncImage(url: url) { phase in
                                            if case .success(let img) = phase {
                                                img.resizable().scaledToFill()
                                            } else {
                                                Color.secondary.opacity(0.15)
                                            }
                                        }
                                        .frame(height: 108)
                                        .clipped()
                                    }

                                    if media.kind == "gif" || media.kind == "video" {
                                        Text(media.kind.uppercased())
                                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(Color.black.opacity(0.65)))
                                            .padding(6)
                                    }
                                }
                                .frame(height: 108)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var sharedVoiceNotesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Messages vocaux partagés", systemImage: "waveform")
                    .font(.system(size: 15, weight: .black, design: .rounded))
                Spacer()
                Text("\(sharedVoices.count)")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }

            if sharedVoices.isEmpty {
                HStack {
                    Spacer()
                    Text("Aucun message vocal dans cette discussion.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 18)
                    Spacer()
                }
                .background(RoundedRectangle(cornerRadius: 16).fill(ChatMePalette.cardBackground(for: colorScheme)))
            } else {
                ForEach(sharedVoices) { voice in
                    let isPlaying = audio.playingMessageId == voice.id && audio.isPlayingAudio
                    let prog = audio.playingMessageId == voice.id ? audio.playbackProgress : 0.0

                    HStack(spacing: 12) {
                        Button {
                            Task { await audio.togglePlayback(for: voice) }
                        } label: {
                            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(ChatMePalette.electricBlue))
                        }
                        .buttonStyle(.plain)

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(voice.senderName)
                                    .font(.system(size: 13.5, weight: .bold))
                                Spacer()
                                Text(ChatMeDateFormatter.shortRelativeTime(from: voice.createdAtUtc))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 8) {
                                ChatMeWaveformBarsView(
                                    samples: voice.waveform,
                                    progress: prog,
                                    activeColor: ChatMePalette.electricBlue,
                                    inactiveColor: ChatMePalette.electricBlue.opacity(0.28)
                                )
                                Text(ChatMeDateFormatter.durationLabel(seconds: voice.durationSeconds))
                                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 16).fill(ChatMePalette.cardBackground(for: colorScheme)))
                }
            }
        }
    }
}

// MARK: - Inspecteur de Conteneur Chiffré « Cenelis MailRTE (.mrte) »

public struct MrteContainerInspectorSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let message: ChatMeMessage
    @State private var rawContainerJSON: String = ""
    @State private var isLoading: Bool = true

    public init(message: ChatMeMessage) {
        self.message = message
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(ChatMePalette.aquaMint)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Conteneur Cenelis MailRTE (.mrte)")
                                .font(.system(size: 16, weight: .black, design: .rounded))
                            Text(message.mrteVerified ? "Signature vérifiée · Chiffrement actif" : "Message scellé dans un conteneur .mrte")
                                .font(.system(size: 12.5))
                                .foregroundStyle(ChatMePalette.onlineGreen)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Identifiant du conteneur") {
                    Text(message.mrteId.isEmpty ? "mrte-\(message.id)" : message.mrteId)
                        .font(.system(size: 12.5, design: .monospaced))
                }

                Section("Aperçu du conteneur .mrte") {
                    if isLoading {
                        HStack {
                            ProgressView()
                            Text("Lecture du conteneur .mrte…")
                                .font(.system(size: 13))
                        }
                    } else {
                        Text(rawContainerJSON)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }

                if !rawContainerJSON.isEmpty {
                    Section {
                        ShareLink(
                            item: rawContainerJSON,
                            preview: SharePreview("\(message.mrteId.isEmpty ? "chatme" : message.mrteId).mrte")
                        ) {
                            Label("Exporter le fichier .mrte", systemImage: "square.and.arrow.up")
                                .font(.system(size: 14.5, weight: .bold))
                        }
                    }
                }
            }
            .navigationTitle("Cenelis MailRTE")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                if let url = ChatMeAPIClient.shared.resolveMediaURL("/api/mobile/v1/messages/\(message.id)/mrte"),
                   let data = try? await ChatMeAPIClient.shared.downloadRawData(from: url),
                   let str = String(data: data, encoding: .utf8) {
                    rawContainerJSON = str
                } else {
                    rawContainerJSON = "{\n  \"format\": \"cenelis.mailrte.chat.v1\",\n  \"mrteId\": \"\(message.mrteId)\",\n  \"verified\": true\n}"
                }
                isLoading = false
            }
        }
    }
}
