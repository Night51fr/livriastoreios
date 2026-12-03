import SwiftUI
import AVKit
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Résolution d'URL Média & Liens Externes (`ChatMeSocialMediaURL`)

public enum ChatMeSocialMediaURL {
    public static func resolve(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        if trimmed.hasPrefix("/") {
            return URL(string: "https://chatme.viplenetwork.com\(trimmed)")
        }
        return URL(string: "https://chatme.viplenetwork.com/\(trimmed)")
    }
}

// MARK: - Flux Vidéo Vertical « ChatMe Clips » (Reels / TikTok + Duo / Remix + Tags Livria/Shopping)

private enum ClipsModalRoute: Identifiable {
    case create(remixClip: ChatMeClipItem?)
    case comments(ChatMeClipItem)
    case shareToChat(ChatMeClipItem)
    case profile(ChatMeUser)

    var id: String {
        switch self {
        case .create(let r): return "create_\(r?.id ?? 0)"
        case .comments(let c): return "comments_\(c.id)"
        case .shareToChat(let c): return "share_\(c.id)"
        case .profile(let u): return "profile_\(u.id)"
        }
    }
}

public struct ChatMeClipsFeedView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public var embeddedInFeed: Bool

    @State private var activeModal: ClipsModalRoute? = nil
    @State private var activeClipId: Int? = nil

    public init(embeddedInFeed: Bool = false) {
        self.embeddedInFeed = embeddedInFeed
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()

            if vm.clips.isEmpty {
                ChatMeClipsEmptyState {
                    activeModal = .create(remixClip: nil)
                }
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(vm.clips) { clip in
                            ChatMeSingleClipPageView(
                                clip: clip,
                                isFocused: activeClipId == nil ? clip.id == vm.clips.first?.id : activeClipId == clip.id,
                                onLike: { Task { await vm.toggleClipLike(clipId: clip.id) } },
                                onOpenComments: { activeModal = .comments(clip) },
                                onRemix: { activeModal = .create(remixClip: clip) },
                                onShare: { activeModal = .shareToChat(clip) },
                                onOpenAuthor: {
                                    if let au = clip.author { activeModal = .profile(au) }
                                },
                                onFollowAuthor: {
                                    if let au = clip.author {
                                        Task { _ = await vm.toggleFollowUser(userId: au.id) }
                                    }
                                }
                            )
                            .containerRelativeFrame([.horizontal, .vertical])
                            .id(clip.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $activeClipId)
                .ignoresSafeArea(edges: embeddedInFeed ? [] : .all)
            }

            clipsTopHeader
        }
        .frame(minHeight: embeddedInFeed ? 560 : nil)
        .clipShape(RoundedRectangle(cornerRadius: embeddedInFeed ? 24 : 0, style: .continuous))
        .task {
            await vm.reloadClips()
            if activeClipId == nil {
                activeClipId = vm.clips.first?.id
            }
        }
        .sheet(item: $activeModal) { route in
            ClipsModalHostView(route: route)
                .environmentObject(vm)
        }
    }

    private var clipsTopHeader: some View {
        HStack {
            if !embeddedInFeed {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(.ultraThinMaterial, in: Circle())
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "play.rectangle.on.rectangle.fill")
                    .foregroundStyle(ChatMePalette.aquaMint)
                Text("ChatMe Clips")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())

            Spacer()

            Button {
                activeModal = .create(remixClip: nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "plus.circle.fill")
                    Text("Créer")
                }
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(ChatMePalette.brandGradient, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, embeddedInFeed ? 12 : 8)
    }
}

private struct ClipsModalHostView: View {
    @EnvironmentObject var vm: ChatMeViewModel
    let route: ClipsModalRoute

    var body: some View {
        switch route {
        case .create(let remix):
            ChatMeClipCreatorSheet(remixSourceClip: remix)
                .environmentObject(vm)
        case .comments(let clip):
            ChatMeClipCommentsSheet(initialClip: clip)
                .environmentObject(vm)
        case .shareToChat(let clip):
            ChatMeShareClipToChatSheet(clip: clip)
                .environmentObject(vm)
        case .profile(let user):
            NavigationStack {
                UserProfileDetailView(initialUser: user)
                    .environmentObject(vm)
            }
        }
    }
}

private struct ChatMeClipsEmptyState: View {
    let onCreate: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "sparkles.tv.fill")
                .font(.system(size: 52))
                .foregroundStyle(ChatMePalette.brandGradient)
            Text("Bienvenue sur ChatMe Clips")
                .font(.system(size: 21, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
            Text("Publiez votre première vidéo verticale plein écran avec musique, filtres cinéma, vitesse ajustable, Duo/Remix et épingles Livria.")
                .font(.system(size: 14))
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Button(action: onCreate) {
                Label("Publier un Clip", systemImage: "video.badge.plus")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 12)
                    .background(ChatMePalette.brandGradient, in: Capsule())
            }
        }
        .padding(24)
    }
}

private struct ChatMeSingleClipPageView: View {
    let clip: ChatMeClipItem
    let isFocused: Bool
    let onLike: () -> Void
    let onOpenComments: () -> Void
    let onRemix: () -> Void
    let onShare: () -> Void
    let onOpenAuthor: () -> Void
    let onFollowAuthor: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var player: AVPlayer? = nil
    @State private var remixPlayer: AVPlayer? = nil

    private var preset: ChatMeCameraFilterPreset {
        ChatMeCameraFilterPreset(rawValue: clip.filterPreset) ?? .none
    }

    var body: some View {
        ZStack {
            // Lecteur vidéo plein écran ou Split-Screen Duo/Remix
            if clip.remixOfClipId > 0, let rUrl = ChatMeSocialMediaURL.resolve(clip.remixVideoUrl), !clip.remixVideoUrl.isEmpty {
                HStack(spacing: 2) {
                    ClipLoopingVideoSurface(url: ChatMeSocialMediaURL.resolve(clip.videoUrl), speed: clip.speedRate, isPlaying: isFocused, playerRef: $player)
                    ClipLoopingVideoSurface(url: rUrl, speed: 1.0, isPlaying: isFocused, playerRef: $remixPlayer)
                }
            } else {
                ClipLoopingVideoSurface(url: ChatMeSocialMediaURL.resolve(clip.videoUrl), speed: clip.speedRate, isPlaying: isFocused, playerRef: $player)
            }

            preset.tintOverlay.allowsHitTesting(false)

            LinearGradient(
                colors: [.clear, .black.opacity(0.78)],
                startPoint: .center,
                endPoint: .bottom
            )
            .allowsHitTesting(false)

            // Épingles Shopping / Livria interactives
            if !clip.tags.isEmpty {
                VStack {
                    Spacer()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(clip.tags) { tag in
                                Button {
                                    if let u = URL(string: tag.url), !tag.url.isEmpty {
                                        openURL(u)
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: tag.kind == "livria_book" ? "book.fill" : "bag.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(ChatMePalette.aquaMint)
                                        Text(tag.label)
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.white)
                                        if !tag.priceText.isEmpty {
                                            Text(tag.priceText)
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(ChatMePalette.starAmber)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(.ultraThinMaterial, in: Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 128)
                }
            }

            // Bas de l'écran : Auteur, Légende, Son & Colonne d'actions à droite
            VStack {
                Spacer()
                HStack(alignment: .bottom, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        if clip.remixOfClipId > 0 {
                            Label("Duo / Remix avec @\(clip.remixAuthorHandle.isEmpty ? "createur" : clip.remixAuthorHandle)", systemImage: "rectangle.split.2x1.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(ChatMePalette.aquaMint)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.14), in: Capsule())
                        }

                        HStack(spacing: 8) {
                            Button(action: onOpenAuthor) {
                                HStack(spacing: 8) {
                                    ChatMeAvatarView(
                                        name: clip.author?.displayName ?? "Créateur",
                                        avatarUrl: clip.author?.avatarUrl ?? "",
                                        colorHex: clip.author?.avatarColor ?? "#1A66FF",
                                        size: 38
                                    )
                                    VStack(alignment: .leading, spacing: 1) {
                                        HStack(spacing: 4) {
                                            Text(clip.author?.displayName ?? "Membre")
                                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                                .foregroundStyle(.white)
                                            if clip.author?.isVerified == true {
                                                Image(systemName: "checkmark.seal.fill")
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(ChatMePalette.electricBlue)
                                            }
                                        }
                                        if !clip.placeLabel.isEmpty {
                                            Label(clip.placeLabel, systemImage: "location.fill")
                                                .font(.system(size: 11))
                                                .foregroundStyle(.white.opacity(0.75))
                                        }
                                    }
                                }
                            }
                            .buttonStyle(.plain)

                            if let au = clip.author, au.isFollowedByMe == false {
                                Button(action: onFollowAuthor) {
                                    Text("Suivre")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(ChatMePalette.electricBlue, in: Capsule())
                                }
                            }
                        }

                        if !clip.caption.isEmpty {
                            Text(clip.caption)
                                .font(.system(size: 14))
                                .foregroundStyle(.white)
                                .lineLimit(3)
                        }

                        HStack(spacing: 6) {
                            Image(systemName: "music.note")
                                .font(.system(size: 11, weight: .bold))
                            Text("\(clip.soundTitle)\(clip.soundArtist.isEmpty ? "" : " · \(clip.soundArtist)")")
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            if preset != .none {
                                Text("· \(preset.title)")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(ChatMePalette.aquaMint)
                            }
                        }
                        .foregroundStyle(.white.opacity(0.88))
                    }

                    Spacer(minLength: 8)

                    VStack(spacing: 18) {
                        ClipActionRailButton(
                            icon: clip.likedByMe ? "heart.fill" : "heart",
                            tint: clip.likedByMe ? Color(chatMeHex: "#FF3B5C") : .white,
                            label: "\(clip.likesCount)",
                            action: onLike
                        )
                        ClipActionRailButton(
                            icon: "bubble.right.fill",
                            tint: .white,
                            label: "\(clip.commentsCount)",
                            action: onOpenComments
                        )
                        ClipActionRailButton(
                            icon: "rectangle.split.2x1.fill",
                            tint: ChatMePalette.aquaMint,
                            label: "Duo",
                            action: onRemix
                        )
                        ClipActionRailButton(
                            icon: "paperplane.fill",
                            tint: .white,
                            label: "Partager",
                            action: onShare
                        )
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 22)
            }
        }
    }
}

private struct ClipActionRailButton: View {
    let icon: String
    let tint: Color
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(tint)
                    .shadow(color: .black.opacity(0.45), radius: 4)
                Text(label)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ClipLoopingVideoSurface: View {
    let url: URL?
    let speed: Double
    let isPlaying: Bool
    @Binding var playerRef: AVPlayer?

    var body: some View {
        ZStack {
            Color(chatMeHex: "#081226")
            if let player = playerRef {
                VideoPlayer(player: player)
                    .disabled(true)
                    .scaledToFill()
            } else {
                ProgressView().tint(.white)
            }
        }
        .clipped()
        .onAppear {
            setupIfNeeded()
        }
        .onChange(of: isPlaying) { _, active in
            if active {
                playerRef?.playImmediately(atRate: Float(speed))
            } else {
                playerRef?.pause()
            }
        }
        .onDisappear {
            playerRef?.pause()
        }
    }

    private func setupIfNeeded() {
        guard playerRef == nil, let url else {
            if isPlaying { playerRef?.playImmediately(atRate: Float(speed)) }
            return
        }
        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        p.actionAtItemEnd = .none
        NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in
            p.seek(to: .zero)
            p.playImmediately(atRate: Float(speed))
        }
        playerRef = p
        if isPlaying {
            p.playImmediately(atRate: Float(speed))
        }
    }
}

// MARK: - Feuille de Commentaires d'un Clip

public struct ChatMeClipCommentsSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let initialClip: ChatMeClipItem
    @State private var draft: String = ""

    private var liveClip: ChatMeClipItem {
        vm.clips.first(where: { $0.id == initialClip.id }) ?? initialClip
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                List {
                    if liveClip.comments.isEmpty {
                        Text("Soyez le premier à commenter ce Clip !")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(liveClip.comments) { c in
                            HStack(alignment: .top, spacing: 10) {
                                ChatMeAvatarView(
                                    name: c.author?.displayName ?? "Membre",
                                    avatarUrl: c.author?.avatarUrl ?? "",
                                    colorHex: c.author?.avatarColor ?? "#1A66FF",
                                    size: 34
                                )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(c.author?.displayName ?? "Membre")
                                        .font(.system(size: 13.5, weight: .bold))
                                    Text(c.body)
                                        .font(.system(size: 14))
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
                .listStyle(.plain)

                Divider()
                HStack(spacing: 10) {
                    TextField("Ajouter un commentaire…", text: $draft)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        let text = draft
                        draft = ""
                        Task { await vm.addClipComment(clipId: liveClip.id, text: text) }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(12)
            }
            .navigationTitle("Commentaires (\(liveClip.commentsCount))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Partage Rapide d'un Clip vers une Discussion

private struct ChatMeShareClipToChatSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    let clip: ChatMeClipItem

    var body: some View {
        NavigationStack {
            List(vm.conversations.filter { !$0.isReadOnly }) { conv in
                Button {
                    Task {
                        await vm.sendTextMessage(
                            conversationId: conv.id,
                            text: "🎬 Clip partagé par @\(clip.author?.handle ?? "membre") : \(clip.caption.isEmpty ? clip.soundTitle : clip.caption) — \(clip.videoUrl)"
                        )
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 12) {
                        ChatMeAvatarView(name: conv.title, avatarUrl: conv.avatarUrl, colorHex: conv.avatarColor, size: 40, isGroup: conv.isGroup)
                        Text(conv.title)
                            .font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Image(systemName: "paperplane.fill")
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
            .navigationTitle("Envoyer ce Clip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Studio de Création « ChatMe Clips » (Vitesse, Filtres, Musique, Duo/Remix & Épingles Livria)

private struct PickedVideoTransferable: Transferable {
    let data: Data
    let fileExtension: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .movie) { data in
            PickedVideoTransferable(data: data, fileExtension: "mp4")
        }
    }
}

public struct ChatMeClipCreatorSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let remixSourceClip: ChatMeClipItem?

    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var videoData: Data? = nil
    @State private var caption: String = ""
    @State private var soundTitle: String = "Son original"
    @State private var soundArtist: String = ""
    @State private var musicQuery: String = ""
    @State private var musicResults: [ChatMeStoryMusicTrack] = []
    @State private var selectedFilter: ChatMeCameraFilterPreset = .none
    @State private var speedRate: Double = 1.0
    @State private var placeLabel: String = ""
    @State private var shareOnPublicMap: Bool = false
    @State private var livriaQuery: String = ""
    @State private var livriaResults: [ChatMeLivriaBook] = []
    @State private var pinnedTags: [ChatMeProductTag] = []
    @State private var isPublishing: Bool = false

    public init(remixSourceClip: ChatMeClipItem? = nil) {
        self.remixSourceClip = remixSourceClip
    }

    public var body: some View {
        NavigationStack {
            Form {
                if let remix = remixSourceClip {
                    Section {
                        Label("Mode Duo / Remix en écran scindé avec @\(remix.author?.handle ?? "membre")", systemImage: "rectangle.split.2x1.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                }

                Section("1. Vidéo verticale") {
                    PhotosPicker(selection: $selectedItem, matching: .videos) {
                        HStack {
                            Image(systemName: videoData == nil ? "video.fill.badge.plus" : "checkmark.circle.fill")
                                .foregroundStyle(videoData == nil ? ChatMePalette.electricBlue : ChatMePalette.onlineGreen)
                            Text(videoData == nil ? "Choisir une vidéo depuis l'iPhone" : "Vidéo prête (\(ByteCountFormatter.string(fromByteCount: Int64(videoData?.count ?? 0), countStyle: .file)))")
                                .font(.system(size: 15, weight: .semibold))
                        }
                    }
                    .onChange(of: selectedItem) { _, newItem in
                        guard let newItem else { return }
                        Task {
                            if let movie = try? await newItem.loadTransferable(type: PickedVideoTransferable.self) {
                                videoData = movie.data
                            }
                        }
                    }

                    TextField("Légende & #hashtags (ex: #chatme #lislife)…", text: $caption, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("2. Filtre Caméra & Vitesse") {
                    Picker("Filtre visuel", selection: $selectedFilter) {
                        ForEach(ChatMeCameraFilterPreset.allCases) { f in
                            Text(f.title).tag(f)
                        }
                    }

                    Picker("Vitesse de lecture", selection: $speedRate) {
                        Text("0.5x Ralenti").tag(0.5)
                        Text("1.0x Normal").tag(1.0)
                        Text("1.5x Dynamique").tag(1.5)
                        Text("2.0x Rapide").tag(2.0)
                    }
                    .pickerStyle(.segmented)
                }

                Section("3. Bande-son musicale") {
                    HStack {
                        TextField("Rechercher un titre musical…", text: $musicQuery)
                        Button("Chercher") {
                            Task { musicResults = await vm.searchStoryMusic(query: musicQuery) }
                        }
                    }
                    if !soundArtist.isEmpty || soundTitle != "Son original" {
                        Label("Sélectionné : \(soundTitle) · \(soundArtist)", systemImage: "music.note")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    ForEach(musicResults.prefix(4)) { track in
                        Button {
                            soundTitle = track.title
                            soundArtist = track.artist
                            musicResults = []
                        } label: {
                            HStack {
                                Image(systemName: "music.quarternote.3")
                                Text("\(track.title) — \(track.artist)")
                                    .font(.system(size: 13.5))
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                Section("4. Épingles Livria & Coups de cœur") {
                    HStack {
                        TextField("Épingler un livre Livria…", text: $livriaQuery)
                        Button("Livria") {
                            Task { livriaResults = await vm.searchLivriaBooks(query: livriaQuery) }
                        }
                    }
                    ForEach(livriaResults.prefix(4)) { book in
                        Button {
                            let tag = ChatMeProductTag(
                                kind: "livria_book",
                                label: book.title,
                                subtitle: book.author,
                                priceText: "Livria",
                                url: book.url.isEmpty ? "https://livria.store" : book.url
                            )
                            pinnedTags.append(tag)
                            livriaResults = []
                        } label: {
                            Label("\(book.title) — \(book.author)", systemImage: "plus.circle.fill")
                                .font(.system(size: 13))
                        }
                    }
                    ForEach(pinnedTags) { t in
                        HStack {
                            Image(systemName: "tag.fill").foregroundStyle(ChatMePalette.aquaMint)
                            Text(t.label).font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Button(role: .destructive) {
                                pinnedTags.removeAll { $0.id == t.id }
                            } label: {
                                Image(systemName: "trash")
                            }
                        }
                    }
                }

                Section("5. Radar Carte Locale (Optionnel)") {
                    TextField("Ville ou quartier (ex: Paris, Lyon…)", text: $placeLabel)
                    Toggle("Afficher sur les Moments publics de la Carte (position floutée)", isOn: $shareOnPublicMap)
                }
            }
            .navigationTitle(remixSourceClip == nil ? "Nouveau Clip" : "Duo / Remix Clip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        guard let data = videoData else { return }
                        isPublishing = true
                        Task {
                            let ok = await vm.publishClip(
                                videoData: data,
                                caption: caption,
                                soundTitle: soundTitle,
                                soundArtist: soundArtist,
                                filterPreset: selectedFilter.rawValue,
                                speedRate: speedRate,
                                remixOfClipId: remixSourceClip?.id ?? 0,
                                tags: pinnedTags,
                                placeLabel: placeLabel,
                                latitude: shareOnPublicMap ? (vm.friendsLocations.first?.latitude ?? 48.8566) : nil,
                                longitude: shareOnPublicMap ? (vm.friendsLocations.first?.longitude ?? 2.3522) : nil,
                                isPublicMap: shareOnPublicMap
                            )
                            isPublishing = false
                            if ok { dismiss() }
                        }
                    } label: {
                        if isPublishing {
                            ProgressView()
                        } else {
                            Text("Publier").bold()
                        }
                    }
                    .disabled(videoData == nil || isPublishing)
                }
            }
        }
    }
}
