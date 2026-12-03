import SwiftUI
import PhotosUI
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Contrôleur Audio Story (`AVPlayer` MainActor • Swift 6)

@MainActor
final class StoryAudioPreviewController: ObservableObject {
    @Published var isPlaying: Bool = false
    @Published var isMuted: Bool = false
    @Published var playingUrlString: String = ""

    private var player: AVPlayer?
    private var endObserver: NSObjectProtocol?

    func play(urlString: String, hasActiveVoipCall: Bool = false) {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed) else {
            stop()
            return
        }

        if playingUrlString == trimmed, let player {
            player.isMuted = isMuted
            player.play()
            isPlaying = true
            return
        }

        stop()

        #if os(iOS)
        if !hasActiveVoipCall {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        #endif

        let item = AVPlayerItem(url: url)
        let av = AVPlayer(playerItem: item)
        av.isMuted = isMuted

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.loopCurrentItemFromStart()
            }
        }

        self.player = av
        self.playingUrlString = trimmed
        self.isPlaying = true
        av.play()
    }

    private func loopCurrentItemFromStart() {
        player?.seek(to: .zero)
        player?.play()
    }

    func pause() {
        player?.pause()
        isPlaying = false
    }

    func resume() {
        guard let player else { return }
        player.isMuted = isMuted
        player.play()
        isPlaying = true
    }

    func toggleMute() {
        isMuted.toggle()
        player?.isMuted = isMuted
    }

    func stop() {
        player?.pause()
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        player = nil
        playingUrlString = ""
        isPlaying = false
    }
}

// MARK: - Onglet Stories 24h & Actus (`StoriesAndNotesView.swift` • Swift 6)

public struct StoriesAndNotesView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var showingComposer: Bool = false
    @State private var activeStoryGroup: ChatMeStoryGroup? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        myStatusBannerCard

                        Text("Stories récentes (24h)")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .padding(.horizontal, 16)

                        if vm.stories.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "camera.aperture")
                                    .font(.system(size: 42))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                Text("Aucune Story active")
                                    .font(.system(size: 16.5, weight: .bold))
                                Text("Importez une photo, ajoutez du texte, des autocollants, un lieu ou une musique pour partager votre Story 24h.")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(32)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                                ForEach(vm.stories) { group in
                                    storyCardTile(group)
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                    .padding(.vertical, 14)
                }
                .refreshable {
                    await vm.reloadStories()
                }
            }
            .navigationTitle("Stories")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingComposer = true
                    } label: {
                        Label("Créer", systemImage: "plus.circle.fill")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
            }
            .fullScreenCover(isPresented: $showingComposer) {
                StoryComposerSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $activeStoryGroup) { group in
                StoryPlayerFullScreenView(storyGroup: group)
                    .environmentObject(vm)
            }
        }
    }

    private var myStatusBannerCard: some View {
        Button {
            showingComposer = true
        } label: {
            HStack(spacing: 14) {
                ZStack(alignment: .bottomTrailing) {
                    ChatMeAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        size: 58
                    )
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(ChatMePalette.aquaMint)
                        .background(Circle().fill(Color.black))
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.isAdminModeActive ? "Publier une Story sur @chatme" : "Créer une Story 24h")
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    Text("Photo, texte, dessin, autocollants, emojis & musique")
                        .font(.system(size: 13))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
                Spacer()
                Image(systemName: "camera.aperture")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
            )
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
    }

    private func storyCardTile(_ group: ChatMeStoryGroup) -> some View {
        let lastItem = group.items.last
        let preset = ChatMeThemePreset.resolve(lastItem?.backgroundGradient ?? "viple_cobalt")

        return Button {
            activeStoryGroup = group
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let item = lastItem, item.kind == "image",
                   let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                    AsyncImage(url: url) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFill()
                        } else {
                            preset.bubbleGradient
                        }
                    }
                    .frame(height: 225)
                    .clipped()
                } else {
                    preset.bubbleGradient
                        .frame(height: 225)
                        .overlay(
                            Text(lastItem?.caption ?? "")
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(4)
                                .padding(14)
                        )
                }

                LinearGradient(
                    colors: [.clear, .black.opacity(0.76)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
                    if let item = lastItem, !item.musicTitle.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "music.note")
                                .font(.system(size: 9.5, weight: .bold))
                            Text(item.musicTitle)
                                .font(.system(size: 10.5, weight: .bold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .foregroundStyle(.white)
                    }

                    Spacer()

                    ChatMeAvatarView(
                        name: group.author.displayName,
                        avatarUrl: group.author.avatarUrl,
                        colorHex: group.author.avatarColor,
                        size: 36,
                        isOnline: group.author.isOnline,
                        hasUnseenStory: group.hasUnseen
                    )
                    HStack(spacing: 4) {
                        Text(group.author.displayName)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if group.author.isVerified {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                }
                .padding(12)
            }
            .frame(height: 225)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Lecteur Plein Écran de Story type Instagram (Tap Suivant/Précédent, Maintien Pause, Musique & ❤️ Like)

public struct StoryPlayerFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let storyGroup: ChatMeStoryGroup

    @StateObject private var audioPlayer = StoryAudioPreviewController()
    @State private var currentGroupId: Int
    @State private var currentIndex: Int = 0
    @State private var storyProgress: CGFloat = 0.0
    @State private var isHoldingPause: Bool = false
    @State private var replyText: String = ""
    @State private var anonQuestionDraft: String = ""
    @State private var sendQuestionAnonymously: Bool = true
    @State private var showHeartBurst: Bool = false
    @FocusState private var isReplyFocused: Bool

    private let quickReactions = ["🔥", "❤️", "😂", "👏", "😍", "💯"]

    public init(storyGroup: ChatMeStoryGroup) {
        self.storyGroup = storyGroup
        self._currentGroupId = State(initialValue: storyGroup.id)
    }

    private var liveGroup: ChatMeStoryGroup {
        vm.stories.first(where: { $0.id == currentGroupId }) ?? storyGroup
    }

    private var currentItem: ChatMeStoryItem? {
        let items = liveGroup.items
        guard !items.isEmpty else { return nil }
        let safeIdx = min(max(0, currentIndex), items.count - 1)
        return items[safeIdx]
    }

    private var currentSlideDurationSeconds: Double {
        guard let item = currentItem else { return 7.0 }
        return item.musicPreviewUrl.isEmpty ? 7.0 : 15.0
    }

    public var body: some View {
        let preset = ChatMeThemePreset.resolve(currentItem?.backgroundGradient ?? "viple_cobalt")

        ZStack {
            Color.black.ignoresSafeArea()

            // Fond + média de la Story
            GeometryReader { geo in
                ZStack {
                    preset.bubbleGradient

                    if let item = currentItem, item.kind == "image",
                       let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable()
                                    .scaledToFit()
                                    .frame(width: geo.size.width, height: geo.size.height)
                            case .failure:
                                Image(systemName: "photo")
                                    .font(.system(size: 40))
                                    .foregroundStyle(.white.opacity(0.6))
                            default:
                                ProgressView().tint(.white)
                            }
                        }
                    } else if let item = currentItem {
                        Text(item.caption)
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .padding(32)
                    }

                    // Zones tactiles type Instagram : gauche = précédente, droite = photo suivante, maintien = pause, double-tap = j'aime
                    HStack(spacing: 0) {
                        Color.white.opacity(0.001)
                            .frame(width: geo.size.width * 0.32)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if isReplyFocused {
                                    isReplyFocused = false
                                } else {
                                    goToPreviousStory()
                                }
                            }
                            .onLongPressGesture(minimumDuration: 0.2, pressing: { pressing in
                                handleHoldPress(pressing)
                            }, perform: {})

                        Color.white.opacity(0.001)
                            .frame(width: geo.size.width * 0.68)
                            .contentShape(Rectangle())
                            .onTapGesture(count: 2) {
                                triggerDoubleTapLike()
                            }
                            .onTapGesture(count: 1) {
                                if isReplyFocused {
                                    isReplyFocused = false
                                } else {
                                    advanceToNextStory()
                                }
                            }
                            .onLongPressGesture(minimumDuration: 0.2, pressing: { pressing in
                                handleHoldPress(pressing)
                            }, perform: {})
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            }
            .padding(.vertical, 6)

            // Animation gros cœur au double-tap / like
            if showHeartBurst {
                Image(systemName: "heart.fill")
                    .font(.system(size: 92, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color(chatMeHex: "#FF2D55"), Color(chatMeHex: "#FF6B8B")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .shadow(color: .black.opacity(0.35), radius: 14, y: 6)
                    .transition(.scale.combined(with: .opacity))
                    .allowsHitTesting(false)
            }

            // Superposition UI (barres de progression, auteur, musique, barre du bas avec ❤️)
            VStack(spacing: 10) {
                // Barres de progression animées
                HStack(spacing: 5) {
                    ForEach(liveGroup.items.indices, id: \.self) { idx in
                        GeometryReader { barGeo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.white.opacity(0.32))
                                Capsule()
                                    .fill(Color.white)
                                    .frame(width: barWidth(for: idx, totalWidth: barGeo.size.width))
                            }
                        }
                        .frame(height: 3)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.top, 10)

                // En-tête auteur + musique + actions
                HStack(spacing: 10) {
                    ChatMeAvatarView(
                        name: liveGroup.author.displayName,
                        avatarUrl: liveGroup.author.avatarUrl,
                        colorHex: liveGroup.author.avatarColor,
                        size: 38
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(liveGroup.author.displayName)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            if liveGroup.author.isVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            if let item = currentItem {
                                Text("· \(ChatMeDateFormatter.shortRelativeTime(from: item.createdAtUtc))")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.white.opacity(0.8))
                            }
                        }

                        if let item = currentItem, !item.musicTitle.isEmpty {
                            HStack(spacing: 5) {
                                Image(systemName: "music.note")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text("\(item.musicTitle) · \(item.musicArtist)")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white.opacity(0.95))
                        } else if let item = currentItem, !item.locationLabel.isEmpty {
                            HStack(spacing: 4) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 10, weight: .bold))
                                Text(item.locationLabel)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white.opacity(0.9))
                        }
                    }

                    Spacer()

                    if let item = currentItem, !item.musicPreviewUrl.isEmpty {
                        Button {
                            audioPlayer.toggleMute()
                        } label: {
                            Image(systemName: audioPlayer.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Color.black.opacity(0.42)))
                        }
                    }

                    if let item = currentItem,
                       (item.canDelete || liveGroup.author.id == vm.me.id || vm.isAdminModeActive) {
                        Button(role: .destructive) {
                            Task {
                                let countBefore = liveGroup.items.count
                                await vm.deleteStory(storyId: item.id)
                                if countBefore <= 1 {
                                    audioPlayer.stop()
                                    dismiss()
                                } else if currentIndex >= countBefore - 1 {
                                    currentIndex = max(0, countBefore - 2)
                                }
                            }
                        } label: {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Color.black.opacity(0.42)))
                        }
                    }

                    Button {
                        audioPlayer.stop()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Color.black.opacity(0.42)))
                    }
                }
                .padding(.horizontal, 16)

                Spacer()

                if let item = currentItem, item.hasQuestionBox, liveGroup.author.id != vm.me.id {
                    VStack(spacing: 8) {
                        HStack {
                            Text("❓ \(item.questionPrompt.isEmpty ? "Posez-moi une question !" : item.questionPrompt)")
                                .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            Spacer()
                            Button {
                                sendQuestionAnonymously.toggle()
                            } label: {
                                Text(sendQuestionAnonymously ? "🎭 Anonyme" : "👤 Signé")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(ChatMePalette.violetPulse, in: Capsule())
                            }
                        }
                        HStack(spacing: 8) {
                            TextField("Écrire une question…", text: $anonQuestionDraft)
                                .focused($isReplyFocused)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.18), in: Capsule())
                                .foregroundStyle(.white)
                            Button("Envoyer") {
                                let q = anonQuestionDraft
                                anonQuestionDraft = ""
                                isReplyFocused = false
                                Task { _ = await vm.submitStoryQuestion(storyId: item.id, questionText: q, isAnonymous: sendQuestionAnonymously) }
                            }
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white, in: Capsule())
                            .disabled(anonQuestionDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                    .padding(14)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 18)
                }

                if let item = currentItem, item.kind == "image", !item.caption.isEmpty {
                    Text(item.caption)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .padding(.horizontal, 20)
                }

                // Barre inférieure : Réponse + Réactions + Bouton J'aime ❤️
                if let item = currentItem {
                    if liveGroup.author.id != vm.me.id {
                        VStack(spacing: 10) {
                            if isReplyFocused {
                                HStack(spacing: 16) {
                                    ForEach(quickReactions, id: \.self) { emoji in
                                        Button {
                                            ChatMeHaptics.medium()
                                            isReplyFocused = false
                                            Task {
                                                await vm.markStoryViewed(storyId: item.id, reactionEmoji: emoji)
                                                vm.showToast("Réaction \(emoji) envoyée")
                                            }
                                        } label: {
                                            Text(emoji).font(.system(size: 28))
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                            }

                            HStack(spacing: 12) {
                                TextField("Envoyer un message à \(liveGroup.author.firstName.isEmpty ? liveGroup.author.displayName : liveGroup.author.firstName)…", text: $replyText)
                                    .focused($isReplyFocused)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 11)
                                    .background(
                                        Capsule()
                                            .strokeBorder(Color.white.opacity(0.55), lineWidth: 1.2)
                                            .background(Capsule().fill(Color.black.opacity(0.38)))
                                    )
                                    .foregroundStyle(.white)

                                Button {
                                    toggleLikeCurrentStory(withBurst: !item.likedByMe)
                                } label: {
                                    HStack(spacing: 4) {
                                        Image(systemName: item.likedByMe ? "heart.fill" : "heart")
                                            .font(.system(size: 24, weight: .semibold))
                                            .foregroundStyle(item.likedByMe ? Color(chatMeHex: "#FF2D55") : .white)
                                        if item.likeCount > 0 {
                                            Text("\(item.likeCount)")
                                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .padding(.horizontal, 6)
                                }

                                if !replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                    Button {
                                        let txt = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
                                        replyText = ""
                                        isReplyFocused = false
                                        Task {
                                            await vm.markStoryViewed(storyId: item.id, replyText: txt)
                                            vm.showToast("Réponse envoyée")
                                        }
                                    } label: {
                                        Image(systemName: "paperplane.fill")
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 42, height: 42)
                                            .background(Circle().fill(ChatMePalette.electricBlue))
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    } else {
                        // Ma propre Story (ou @chatme en Mode Admin) : statistiques Vues & J'aime + bouton J'aime
                        HStack(spacing: 18) {
                            HStack(spacing: 6) {
                                Image(systemName: "eye.fill")
                                    .font(.system(size: 14))
                                Text("\(item.viewCount) vue\(item.viewCount > 1 ? "s" : "")")
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.black.opacity(0.48)))

                            Button {
                                toggleLikeCurrentStory(withBurst: !item.likedByMe)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: item.likedByMe ? "heart.fill" : "heart")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(item.likedByMe ? Color(chatMeHex: "#FF2D55") : .white)
                                    Text("\(item.likeCount) j'aime")
                                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(.white)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(Color.black.opacity(0.48)))
                            }

                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.bottom, 16)
                    }
                }
            }
        }
        .task(id: "\(currentGroupId)-\(currentIndex)-\(liveGroup.items.count)") {
            storyProgress = 0.0
            guard let item = currentItem else { return }

            if !item.musicPreviewUrl.isEmpty {
                audioPlayer.play(urlString: item.musicPreviewUrl, hasActiveVoipCall: vm.activeCall != nil)
            } else {
                audioPlayer.stop()
            }

            Task {
                await vm.markStoryViewed(storyId: item.id)
            }

            let tickSeconds = 0.05
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 50_000_000)
                guard !Task.isCancelled else { return }
                if isHoldingPause || isReplyFocused { continue }

                let step = CGFloat(tickSeconds / currentSlideDurationSeconds)
                if storyProgress + step >= 1.0 {
                    storyProgress = 1.0
                    advanceToNextStory()
                    return
                } else {
                    storyProgress += step
                }
            }
        }
        .onDisappear {
            audioPlayer.stop()
        }
    }

    private func barWidth(for index: Int, totalWidth: CGFloat) -> CGFloat {
        if index < currentIndex { return totalWidth }
        if index > currentIndex { return 0 }
        return totalWidth * min(max(storyProgress, 0), 1)
    }

    private func handleHoldPress(_ pressing: Bool) {
        isHoldingPause = pressing
        if pressing {
            audioPlayer.pause()
        } else if let item = currentItem, !item.musicPreviewUrl.isEmpty {
            audioPlayer.resume()
        }
    }

    private func advanceToNextStory() {
        ChatMeHaptics.light()
        if currentIndex + 1 < liveGroup.items.count {
            storyProgress = 0
            currentIndex += 1
        } else if let gIdx = vm.stories.firstIndex(where: { $0.id == currentGroupId }),
                  gIdx + 1 < vm.stories.count {
            storyProgress = 0
            currentIndex = 0
            currentGroupId = vm.stories[gIdx + 1].id
        } else {
            audioPlayer.stop()
            dismiss()
        }
    }

    private func goToPreviousStory() {
        ChatMeHaptics.light()
        if currentIndex > 0 {
            storyProgress = 0
            currentIndex -= 1
        } else if let gIdx = vm.stories.firstIndex(where: { $0.id == currentGroupId }),
                  gIdx > 0 {
            let prevGroup = vm.stories[gIdx - 1]
            storyProgress = 0
            currentGroupId = prevGroup.id
            currentIndex = max(0, prevGroup.items.count - 1)
        } else {
            storyProgress = 0
        }
    }

    private func triggerDoubleTapLike() {
        guard let item = currentItem else { return }
        if !item.likedByMe {
            toggleLikeCurrentStory(withBurst: true)
        } else {
            presentBurstHeart()
        }
    }

    private func toggleLikeCurrentStory(withBurst: Bool) {
        guard let item = currentItem else { return }
        if withBurst {
            presentBurstHeart()
        }
        Task {
            await vm.toggleStoryLike(storyId: item.id)
        }
    }

    private func presentBurstHeart() {
        ChatMeHaptics.medium()
        withAnimation(.spring(response: 0.28, dampingFraction: 0.62)) {
            showHeartBurst = true
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            withAnimation(.easeOut(duration: 0.22)) {
                showHeartBurst = false
            }
        }
    }
}

// MARK: - Studio de Création de Story type Instagram (Photo, Texte stylisé, Dessin, Autocollants Heure/Lieu/Emojis & Musique)

private enum StoryTextBackdropStyle: String, CaseIterable, Sendable {
    case classic = "Classique"
    case whitePill = "Fond blanc"
    case darkPill = "Fond noir"
    case neon = "Néon"
}

private struct StoryOverlayElement: Identifiable, Sendable {
    enum Kind: Sendable {
        case text(String, colorHex: String, style: StoryTextBackdropStyle)
        case emoji(String)
        case timeBadge(String, darkStyle: Bool)
        case locationBadge(String)
        case moodBadge(String)
    }

    let id: UUID
    var kind: Kind
    var normalizedPosition: CGPoint // (0...1, 0...1) dans le canevas 9:16
    var scale: CGFloat

    init(id: UUID = UUID(), kind: Kind, normalizedPosition: CGPoint = CGPoint(x: 0.5, y: 0.46), scale: CGFloat = 1.0) {
        self.id = id
        self.kind = kind
        self.normalizedPosition = normalizedPosition
        self.scale = scale
    }
}

private struct StoryDrawStroke: Identifiable, Sendable {
    let id = UUID()
    var points: [CGPoint] // points normalisés (0...1, 0...1)
    var colorHex: String
    var lineWidth: CGFloat
}

public struct StoryComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    // Arrière-plan (Photo importée ou Dégradé)
    @State private var pickedPhotoItem: PhotosPickerItem? = nil
    #if canImport(UIKit)
    @State private var backgroundUIImage: UIImage? = nil
    @State private var selectedMusicCoverImage: UIImage? = nil
    #endif
    @State private var selectedThemeId: String = "viple_cobalt"
    @State private var photoScale: CGFloat = 1.0
    @State private var lastPhotoScale: CGFloat = 1.0
    @State private var photoOffset: CGSize = .zero
    @State private var lastPhotoOffset: CGSize = .zero

    // Éléments superposés (Textes, Autocollants Heure/Lieu/Humeur, Emojis)
    @State private var overlays: [StoryOverlayElement] = []
    @State private var selectedOverlayId: UUID? = nil

    // Dessin à main levée
    @State private var isDrawingMode: Bool = false
    @State private var drawColorHex: String = "#FFFFFF"
    @State private var drawStrokes: [StoryDrawStroke] = []
    @State private var activeStrokePoints: [CGPoint] = []

    // Éditeur de texte plein écran
    @State private var showingTextEditor: Bool = false
    @State private var editingOverlayId: UUID? = nil
    @State private var draftText: String = ""
    @State private var draftTextColorHex: String = "#FFFFFF"
    @State private var draftTextStyle: StoryTextBackdropStyle = .whitePill

    // Tiroirs Autocollants, Lieu & Musique
    @State private var showingStickerTray: Bool = false
    @State private var showingLocationAlert: Bool = false
    @State private var draftLocationName: String = ""
    @State private var attachedLocationLabel: String = ""

    @State private var showingMusicPicker: Bool = false
    @State private var selectedMusic: ChatMeStoryMusicTrack? = nil
    @State private var musicStickerNormalizedPos: CGPoint = CGPoint(x: 0.5, y: 0.80)
    @StateObject private var studioAudio = StoryAudioPreviewController()

    @State private var storyAudience: String = "everyone"
    @State private var hasQuestionBox: Bool = false
    @State private var questionPrompt: String = "Posez-moi une question !"
    @State private var selectedFilterPreset: ChatMeCameraFilterPreset = .none
    @State private var isPublishing: Bool = false

    private let colorPaletteHex = [
        "#FFFFFF", "#111827", "#1A66FF", "#00C4A7",
        "#FF2D55", "#FF8A00", "#FACC15", "#A855F7", "#22C55E"
    ]

    public init() {}

    public var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 12) {
                topStudioToolbar

                // Canevas Story 9:16
                GeometryReader { outerGeo in
                    let canvasWidth = min(outerGeo.size.width, outerGeo.size.height * (9.0 / 16.0))
                    let canvasHeight = min(outerGeo.size.height, canvasWidth * (16.0 / 9.0))
                    let canvasSize = CGSize(width: max(260, canvasWidth), height: max(420, canvasHeight))

                    ZStack {
                        interactiveStoryCanvas(size: canvasSize)
                            .frame(width: canvasSize.width, height: canvasSize.height)
                            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 26, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                            )
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(.horizontal, 10)

                if isDrawingMode {
                    drawingPaletteBar
                } else {
                    bottomPublishBar
                }
            }

            if showingTextEditor {
                textEditorOverlay
            }
        }
        .onChange(of: pickedPhotoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    #if canImport(UIKit)
                    if let img = UIImage(data: data) {
                        backgroundUIImage = img
                        photoScale = 1.0
                        lastPhotoScale = 1.0
                        photoOffset = .zero
                        lastPhotoOffset = .zero
                    }
                    #endif
                }
                pickedPhotoItem = nil
            }
        }
        .sheet(isPresented: $showingStickerTray) {
            StoryStickerAndEmojiSheet(
                onAddTimeSticker: { addCurrentTimeSticker() },
                onRequestLocationSticker: {
                    showingStickerTray = false
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 250_000_000)
                        showingLocationAlert = true
                    }
                },
                onAddMoodSticker: { mood in
                    overlays.append(StoryOverlayElement(kind: .moodBadge(mood), normalizedPosition: CGPoint(x: 0.5, y: 0.34)))
                    showingStickerTray = false
                },
                onAddEmoji: { emoji in
                    overlays.append(StoryOverlayElement(kind: .emoji(emoji), normalizedPosition: CGPoint(x: 0.5, y: 0.52), scale: 1.25))
                    showingStickerTray = false
                }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showingMusicPicker) {
            StoryMusicPickerSheet(
                selectedTrack: selectedMusic,
                onSelectTrack: { track in
                    applySelectedMusic(track)
                }
            )
            .environmentObject(vm)
        }
        .alert("Ajouter un autocollant Lieu", isPresented: $showingLocationAlert) {
            TextField("Ex : Paris, Tour Eiffel, Lyon…", text: $draftLocationName)
            Button("Annuler", role: .cancel) {}
            Button("Ajouter") {
                let clean = draftLocationName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !clean.isEmpty else { return }
                attachedLocationLabel = clean
                overlays.removeAll {
                    if case .locationBadge = $0.kind { return true }
                    return false
                }
                overlays.append(StoryOverlayElement(kind: .locationBadge(clean), normalizedPosition: CGPoint(x: 0.5, y: 0.26)))
                draftLocationName = ""
            }
        } message: {
            Text("Ce lieu s'affichera sous forme d'autocollant sur votre Story.")
        }
        .onDisappear {
            studioAudio.stop()
        }
    }

    // MARK: - Barre d'outils supérieure

    private var topStudioToolbar: some View {
        HStack(spacing: 10) {
            Button {
                studioAudio.stop()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }

            Spacer()

            Menu {
                Section("Audience de la Story") {
                    Button("🌐 Tout le monde") { storyAudience = "everyone" }
                    Button("🟢 Cercle Amis proches") { storyAudience = "close_friends" }
                    Button("📍 Moment public Carte") { storyAudience = "public_map" }
                }
                Section("Filtre Caméra") {
                    ForEach(ChatMeCameraFilterPreset.allCases) { f in
                        Button(f.title) { selectedFilterPreset = f }
                    }
                }
                Section("Autocollant Q&A") {
                    Button(hasQuestionBox ? "✓ Retirer la Boîte à questions" : "❓ Ajouter une Boîte à questions anonyme") {
                        hasQuestionBox.toggle()
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: storyAudience == "close_friends" ? "person.2.circle.fill" : (storyAudience == "public_map" ? "mappin.circle.fill" : "sparkles"))
                        .foregroundStyle(storyAudience == "close_friends" ? ChatMePalette.onlineGreen : .white)
                    if hasQuestionBox {
                        Text("❓").font(.system(size: 12))
                    }
                }
                .padding(.horizontal, 10)
                .frame(height: 38)
                .background(Capsule().fill(Color.white.opacity(0.16)))
            }

            PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }

            Button {
                isDrawingMode = false
                editingOverlayId = nil
                draftText = ""
                draftTextColorHex = "#FFFFFF"
                draftTextStyle = .whitePill
                showingTextEditor = true
            } label: {
                Text("Aa")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }

            Button {
                isDrawingMode = false
                showingStickerTray = true
            } label: {
                Image(systemName: "face.smiling.inverse")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }

            Button {
                isDrawingMode = false
                showingMusicPicker = true
            } label: {
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(selectedMusic != nil ? ChatMePalette.aquaMint : .white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(selectedMusic != nil ? ChatMePalette.electricBlue.opacity(0.45) : Color.white.opacity(0.16)))
            }

            Button {
                isDrawingMode.toggle()
                selectedOverlayId = nil
            } label: {
                Image(systemName: "scribble.variable")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isDrawingMode ? .black : .white)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(isDrawingMode ? Color.white : Color.white.opacity(0.16)))
            }

            if let selId = selectedOverlayId {
                Button(role: .destructive) {
                    overlays.removeAll { $0.id == selId }
                    selectedOverlayId = nil
                } label: {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(ChatMePalette.dangerRed))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
    }

    // MARK: - Canevas Interactif & Canevas d'Export Haute Définition

    @ViewBuilder
    private func storyBaseBackground(size: CGSize) -> some View {
        let preset = ChatMeThemePreset.resolve(selectedThemeId)
        ZStack {
            preset.bubbleGradient
                .frame(width: size.width, height: size.height)

            #if canImport(UIKit)
            if let uiImg = backgroundUIImage {
                Image(uiImage: uiImg)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(photoScale)
                    .offset(photoOffset)
                    .frame(width: size.width, height: size.height)
                    .clipped()
            }
            #endif
        }
    }

    @ViewBuilder
    private func strokesVectorLayer(size: CGSize) -> some View {
        ZStack {
            ForEach(drawStrokes) { stroke in
                Path { path in
                    guard let first = stroke.points.first else { return }
                    path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                    for pt in stroke.points.dropFirst() {
                        path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                    }
                }
                .stroke(Color(chatMeHex: stroke.colorHex), style: StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round))
            }

            if !activeStrokePoints.isEmpty {
                Path { path in
                    if let first = activeStrokePoints.first {
                        path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                        for pt in activeStrokePoints.dropFirst() {
                            path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                        }
                    }
                }
                .stroke(Color(chatMeHex: drawColorHex), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
        }
    }

    @ViewBuilder
    private func interactiveStoryCanvas(size: CGSize) -> some View {
        ZStack {
            storyBaseBackground(size: size)
                .contentShape(Rectangle())
                .onTapGesture {
                    selectedOverlayId = nil
                }
                .gesture(
                    isDrawingMode ? nil : SimultaneousGesture(
                        MagnificationGesture()
                            .onChanged { val in
                                guard backgroundUIImage != nil else { return }
                                photoScale = min(max(1.0, lastPhotoScale * val), 3.5)
                            }
                            .onEnded { _ in
                                lastPhotoScale = photoScale
                            },
                        DragGesture()
                            .onChanged { val in
                                guard backgroundUIImage != nil, selectedOverlayId == nil else { return }
                                photoOffset = CGSize(
                                    width: lastPhotoOffset.width + val.translation.width,
                                    height: lastPhotoOffset.height + val.translation.height
                                )
                            }
                            .onEnded { _ in
                                lastPhotoOffset = photoOffset
                            }
                    )
                )

            // Invite rapide si aucune photo et aucun texte/autocollant
            if backgroundUIImage == nil && overlays.isEmpty && drawStrokes.isEmpty && !isDrawingMode {
                PhotosPicker(selection: $pickedPhotoItem, matching: .images) {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.badge.plus.fill")
                            .font(.system(size: 38, weight: .bold))
                            .foregroundStyle(.white)
                        Text("Importer une photo")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("ou utilisez Aa, les autocollants et les couleurs ci-dessous")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                    }
                    .padding(24)
                    .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black.opacity(0.28)))
                    .padding(28)
                }
            }

            strokesVectorLayer(size: size)
                .allowsHitTesting(false)

            if isDrawingMode {
                Color.white.opacity(0.001)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                let nx = min(max(0, val.location.x / max(1, size.width)), 1)
                                let ny = min(max(0, val.location.y / max(1, size.height)), 1)
                                activeStrokePoints.append(CGPoint(x: nx, y: ny))
                            }
                            .onEnded { _ in
                                if activeStrokePoints.count > 1 {
                                    drawStrokes.append(StoryDrawStroke(points: activeStrokePoints, colorHex: drawColorHex, lineWidth: 5))
                                }
                                activeStrokePoints = []
                            }
                    )
            }

            // Autocollants, Textes & Emojis déplaçables et zoomables
            ForEach($overlays) { $item in
                overlayElementView(item, isSelected: selectedOverlayId == item.id)
                    .scaleEffect(item.scale)
                    .position(
                        x: item.normalizedPosition.x * size.width,
                        y: item.normalizedPosition.y * size.height
                    )
                    .onTapGesture {
                        guard !isDrawingMode else { return }
                        selectedOverlayId = item.id
                        switch item.kind {
                        case .text(let txt, let hex, let st):
                            editingOverlayId = item.id
                            draftText = txt
                            draftTextColorHex = hex
                            draftTextStyle = st
                            showingTextEditor = true
                        case .timeBadge(let t, let dark):
                            item.kind = .timeBadge(t, darkStyle: !dark)
                        default:
                            break
                        }
                    }
                    .gesture(
                        isDrawingMode ? nil : DragGesture()
                            .onChanged { val in
                                selectedOverlayId = item.id
                                let nx = min(max(0.08, val.location.x / max(1, size.width)), 0.92)
                                let ny = min(max(0.08, val.location.y / max(1, size.height)), 0.92)
                                item.normalizedPosition = CGPoint(x: nx, y: ny)
                            }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { mag in
                                item.scale = min(max(0.55, mag), 3.0)
                            }
                    )
            }

            // Autocollant Musique déplaçable
            if let music = selectedMusic {
                musicStickerBadge(music, showRemoveButton: true)
                    .position(
                        x: musicStickerNormalizedPos.x * size.width,
                        y: musicStickerNormalizedPos.y * size.height
                    )
                    .gesture(
                        isDrawingMode ? nil : DragGesture()
                            .onChanged { val in
                                let nx = min(max(0.18, val.location.x / max(1, size.width)), 0.82)
                                let ny = min(max(0.12, val.location.y / max(1, size.height)), 0.88)
                                musicStickerNormalizedPos = CGPoint(x: nx, y: ny)
                            }
                    )
            }
        }
    }

    @ViewBuilder
    private func exportableStoryCanvas(size: CGSize) -> some View {
        ZStack {
            storyBaseBackground(size: size)
            strokesVectorLayer(size: size)

            ForEach(overlays) { item in
                overlayElementView(item, isSelected: false)
                    .scaleEffect(item.scale)
                    .position(
                        x: item.normalizedPosition.x * size.width,
                        y: item.normalizedPosition.y * size.height
                    )
            }

            if let music = selectedMusic {
                musicStickerBadge(music, showRemoveButton: false)
                    .position(
                        x: musicStickerNormalizedPos.x * size.width,
                        y: musicStickerNormalizedPos.y * size.height
                    )
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    @ViewBuilder
    private func overlayElementView(_ item: StoryOverlayElement, isSelected: Bool) -> some View {
        Group {
            switch item.kind {
            case .text(let str, let colorHex, let style):
                let fgColor = Color(chatMeHex: colorHex)
                switch style {
                case .classic:
                    Text(str)
                        .font(.system(size: 24, weight: .black, design: .rounded))
                        .foregroundStyle(fgColor)
                        .multilineTextAlignment(.center)
                        .shadow(color: .black.opacity(0.65), radius: 5, y: 2)
                        .padding(.horizontal, 12)
                case .whitePill:
                    Text(str)
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .foregroundStyle(colorHex.uppercased() == "#FFFFFF" ? Color(chatMeHex: "#111827") : fgColor)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white))
                case .darkPill:
                    Text(str)
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .foregroundStyle(fgColor)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.78)))
                case .neon:
                    Text(str)
                        .font(.system(size: 25, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .shadow(color: fgColor, radius: 8)
                        .shadow(color: fgColor, radius: 16)
                        .padding(.horizontal, 12)
                }

            case .emoji(let emoji):
                Text(emoji)
                    .font(.system(size: 56))

            case .timeBadge(let timeStr, let darkStyle):
                HStack(spacing: 6) {
                    Image(systemName: "clock.fill")
                        .font(.system(size: 14, weight: .bold))
                    Text(timeStr)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(darkStyle ? Color.black.opacity(0.72) : Color.white.opacity(0.92))
                )
                .foregroundStyle(darkStyle ? Color.white : Color.black)

            case .locationBadge(let place):
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(chatMeHex: "#FF2D55"))
                    Text(place.uppercased())
                        .font(.system(size: 13.5, weight: .black, design: .rounded))
                        .foregroundStyle(Color(chatMeHex: "#111827"))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.95))
                        .shadow(color: .black.opacity(0.22), radius: 6, y: 3)
                )

            case .moodBadge(let label):
                Text(label)
                    .font(.system(size: 15, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: [ChatMePalette.electricBlue, ChatMePalette.violetPulse],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isSelected ? Color.white : Color.clear, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                .padding(-4)
        )
    }

    @ViewBuilder
    private func musicStickerBadge(_ track: ChatMeStoryMusicTrack, showRemoveButton: Bool) -> some View {
        HStack(spacing: 10) {
            #if canImport(UIKit)
            if let coverImg = selectedMusicCoverImage {
                Image(uiImage: coverImg)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 38, height: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(ChatMePalette.brandGradient)
                        .frame(width: 38, height: 38)
                    Image(systemName: "music.note")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            #endif

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }
            .frame(maxWidth: 155, alignment: .leading)

            Image(systemName: "waveform")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(ChatMePalette.aquaMint)

            if showRemoveButton {
                Button {
                    studioAudio.stop()
                    selectedMusic = nil
                    #if canImport(UIKit)
                    selectedMusicCoverImage = nil
                    #endif
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.black.opacity(0.76))
                .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
        )
    }

    // MARK: - Barres Dessin & Publication

    private var drawingPaletteBar: some View {
        HStack(spacing: 12) {
            Button {
                if !drawStrokes.isEmpty {
                    _ = drawStrokes.removeLast()
                }
            } label: {
                Image(systemName: "arrow.uturn.backward.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(.white.opacity(drawStrokes.isEmpty ? 0.35 : 0.95))
            }
            .disabled(drawStrokes.isEmpty)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(colorPaletteHex, id: \.self) { hex in
                        Button {
                            drawColorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(chatMeHex: hex))
                                .frame(width: 28, height: 28)
                                .overlay(
                                    Circle().stroke(Color.white, lineWidth: drawColorHex == hex ? 3 : 1)
                                )
                        }
                    }
                }
            }

            Button("OK") {
                isDrawingMode = false
            }
            .font(.system(size: 15, weight: .black, design: .rounded))
            .foregroundStyle(.black)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.white))
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private var bottomPublishBar: some View {
        HStack(spacing: 12) {
            if backgroundUIImage == nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(vm.themes) { th in
                            Button {
                                selectedThemeId = th.id
                            } label: {
                                Circle()
                                    .fill(th.bubbleGradient)
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(Color.white, lineWidth: selectedThemeId == th.id ? 2.5 : 0.5))
                            }
                        }
                    }
                }
            } else {
                Button {
                    #if canImport(UIKit)
                    backgroundUIImage = nil
                    #endif
                } label: {
                    Label("Fond couleur", systemImage: "paintpalette.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(Capsule().fill(Color.white.opacity(0.16)))
                }
                Spacer()
            }

            Button {
                publishCompositeStory()
            } label: {
                HStack(spacing: 8) {
                    if isPublishing {
                        ProgressView().tint(.black)
                    } else {
                        ChatMeAvatarView(
                            name: vm.me.displayName,
                            avatarUrl: vm.me.avatarUrl,
                            colorHex: vm.me.avatarColor,
                            size: 24
                        )
                        Text(vm.isAdminModeActive ? "Publier (@chatme)" : "Votre Story")
                            .font(.system(size: 14.5, weight: .black, design: .rounded))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                }
                .foregroundStyle(.black)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(Color.white))
            }
            .disabled(isPublishing || !canPublishStory)
            .opacity(canPublishStory ? 1.0 : 0.45)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
    }

    private var canPublishStory: Bool {
        #if canImport(UIKit)
        if backgroundUIImage != nil { return true }
        #endif
        return !overlays.isEmpty || !drawStrokes.isEmpty || selectedMusic != nil
    }

    // MARK: - Éditeur de Texte Plein Écran

    private var textEditorOverlay: some View {
        ZStack {
            Color.black.opacity(0.78)
                .ignoresSafeArea()
                .onTapGesture {
                    commitTextOverlay()
                }

            VStack(spacing: 18) {
                HStack {
                    Button {
                        let all = StoryTextBackdropStyle.allCases
                        if let idx = all.firstIndex(of: draftTextStyle) {
                            draftTextStyle = all[(idx + 1) % all.count]
                        }
                    } label: {
                        Text(draftTextStyle.rawValue)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().strokeBorder(Color.white.opacity(0.7), lineWidth: 1.2))
                    }

                    Spacer()

                    Button("Terminé") {
                        commitTextOverlay()
                    }
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer()

                TextField("Écrivez sur votre Story…", text: $draftText, axis: .vertical)
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .foregroundStyle(Color(chatMeHex: draftTextColorHex))
                    .multilineTextAlignment(.center)
                    .padding(24)

                Spacer()

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(colorPaletteHex, id: \.self) { hex in
                            Button {
                                draftTextColorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(chatMeHex: hex))
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(Color.white, lineWidth: draftTextColorHex == hex ? 3 : 1))
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.bottom, 18)
            }
        }
    }

    // MARK: - Actions Studio

    private func commitTextOverlay() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let editId = editingOverlayId {
            if trimmed.isEmpty {
                overlays.removeAll { $0.id == editId }
            } else if let idx = overlays.firstIndex(where: { $0.id == editId }) {
                overlays[idx].kind = .text(trimmed, colorHex: draftTextColorHex, style: draftTextStyle)
            }
        } else if !trimmed.isEmpty {
            overlays.append(
                StoryOverlayElement(
                    kind: .text(trimmed, colorHex: draftTextColorHex, style: draftTextStyle),
                    normalizedPosition: CGPoint(x: 0.5, y: 0.45)
                )
            )
        }
        editingOverlayId = nil
        draftText = ""
        showingTextEditor = false
    }

    private func addCurrentTimeSticker() {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "fr_FR")
        fmt.dateFormat = "HH:mm"
        let nowText = fmt.string(from: Date())
        overlays.append(
            StoryOverlayElement(
                kind: .timeBadge(nowText, darkStyle: true),
                normalizedPosition: CGPoint(x: 0.5, y: 0.20)
            )
        )
        showingStickerTray = false
    }

    private func applySelectedMusic(_ track: ChatMeStoryMusicTrack?) {
        guard let track else {
            studioAudio.stop()
            selectedMusic = nil
            #if canImport(UIKit)
            selectedMusicCoverImage = nil
            #endif
            return
        }
        selectedMusic = track
        studioAudio.play(urlString: track.previewUrl, hasActiveVoipCall: vm.activeCall != nil)

        #if canImport(UIKit)
        if let coverURL = URL(string: track.coverUrl), !track.coverUrl.isEmpty {
            Task {
                if let (data, _) = try? await URLSession.shared.data(from: coverURL),
                   let img = UIImage(data: data) {
                    self.selectedMusicCoverImage = img
                }
            }
        }
        #endif
    }

    private func publishCompositeStory() {
        guard !isPublishing else { return }
        selectedOverlayId = nil
        isDrawingMode = false
        isPublishing = true

        Task { @MainActor in
            let exportSize = CGSize(width: 432, height: 768)
            let renderer = ImageRenderer(content: exportableStoryCanvas(size: exportSize))
            renderer.scale = 2.5

            #if canImport(UIKit)
            if let renderedImage = renderer.uiImage {
                let filtered = selectedFilterPreset.apply(to: renderedImage)
                if let jpegData = filtered.jpegData(compressionQuality: 0.88) {
                    studioAudio.stop()
                    await vm.publishPhotoStory(
                        imageData: jpegData,
                        caption: "",
                        music: selectedMusic,
                        locationLabel: attachedLocationLabel,
                        audience: storyAudience,
                        hasQuestionBox: hasQuestionBox,
                        questionPrompt: questionPrompt,
                        latitude: storyAudience == "public_map" ? (ChatMeLocationCoordinator.shared.myCoordinate?.latitude ?? 48.8566) : nil,
                        longitude: storyAudience == "public_map" ? (ChatMeLocationCoordinator.shared.myCoordinate?.longitude ?? 2.3522) : nil,
                        filterPreset: selectedFilterPreset.rawValue
                    )
                    isPublishing = false
                    dismiss()
                    return
                }
            }
            #endif
            isPublishing = false
        }
    }
}

// MARK: - Tiroir Autocollants (Heure, Lieu, Humeurs) & Emojis

private struct StoryStickerAndEmojiSheet: View {
    @Environment(\.dismiss) private var dismiss

    let onAddTimeSticker: () -> Void
    let onRequestLocationSticker: () -> Void
    let onAddMoodSticker: (String) -> Void
    let onAddEmoji: (String) -> Void

    private let moodPills = [
        "🔥 En feu", "✨ Good vibes", "☕ Pause café", "🎉 Soirée",
        "📸 Moment du jour", "💪 Motivation", "🎶 En musique", "🚀 Let's go"
    ]

    private let storyEmojis = [
        "❤️", "🔥", "😂", "😍", "🥳", "😎", "🤩", "🙌",
        "💯", "✨", "🚀", "🎉", "🫶", "😭", "🤯", "👀",
        "💪", "🎶", "🍕", "🥂", "☀️", "🌙", "💎", "👑",
        "👏", "🤝", "⚡", "🌈", "🍀", "🦋", "🐱", "🐶"
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Autocollants interactifs")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 12) {
                        Button(action: onAddTimeSticker) {
                            HStack(spacing: 8) {
                                Image(systemName: "clock.fill")
                                    .foregroundStyle(ChatMePalette.aquaMint)
                                Text(Self.currentHourText())
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.secondary.opacity(0.14)))
                        }
                        .buttonStyle(.plain)

                        Button(action: onRequestLocationSticker) {
                            HStack(spacing: 8) {
                                Image(systemName: "mappin.and.ellipse")
                                    .foregroundStyle(Color(chatMeHex: "#FF2D55"))
                                Text("LIEU")
                                    .font(.system(size: 15, weight: .black, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.secondary.opacity(0.14)))
                        }
                        .buttonStyle(.plain)
                    }

                    Text("Autocollants d'ambiance")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(moodPills, id: \.self) { mood in
                            Button {
                                onAddMoodSticker(mood)
                            } label: {
                                Text(mood)
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.electricBlue.opacity(0.14)))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text("Emojis")
                        .font(.system(size: 14, weight: .black, design: .rounded))
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                        ForEach(storyEmojis, id: \.self) { emoji in
                            Button {
                                onAddEmoji(emoji)
                            } label: {
                                Text(emoji)
                                    .font(.system(size: 34))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)
            }
            .navigationTitle("Autocollants & Emojis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    private static func currentHourText() -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return fmt.string(from: Date())
    }
}

// MARK: - Sélecteur de Musique pour Story (Recherche + Écoute Extrait 30s)

private struct StoryMusicPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    let selectedTrack: ChatMeStoryMusicTrack?
    let onSelectTrack: (ChatMeStoryMusicTrack?) -> Void

    @StateObject private var previewAudio = StoryAudioPreviewController()
    @State private var query: String = ""
    @State private var tracks: [ChatMeStoryMusicTrack] = []
    @State private var isLoading: Bool = true
    @State private var searchDebounceTask: Task<Void, Never>? = nil

    var body: some View {
        NavigationStack {
            List {
                if let current = selectedTrack {
                    Section("Musique sélectionnée") {
                        HStack(spacing: 12) {
                            Image(systemName: "music.quarternote.3")
                                .foregroundStyle(ChatMePalette.aquaMint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(current.title).font(.system(size: 14.5, weight: .bold))
                                Text(current.artist).font(.system(size: 12.5)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Retirer", role: .destructive) {
                                previewAudio.stop()
                                onSelectTrack(nil)
                                dismiss()
                            }
                            .font(.system(size: 13, weight: .bold))
                        }
                    }
                }

                Section(query.isEmpty ? "Tendances musicales" : "Résultats") {
                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Recherche de titres…")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        }
                    } else if tracks.isEmpty {
                        Text("Aucun morceau trouvé pour cette recherche.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(tracks) { track in
                            HStack(spacing: 12) {
                                AsyncImage(url: URL(string: track.coverUrl)) { phase in
                                    if case .success(let img) = phase {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.secondary.opacity(0.2)
                                    }
                                }
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                Button {
                                    previewAudio.stop()
                                    onSelectTrack(track)
                                    dismiss()
                                } label: {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(track.title)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(track.artist)
                                            .font(.system(size: 13))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                if !track.previewUrl.isEmpty {
                                    let isThisPlaying = previewAudio.isPlaying && previewAudio.playingUrlString == track.previewUrl
                                    Button {
                                        if isThisPlaying {
                                            previewAudio.stop()
                                        } else {
                                            previewAudio.play(urlString: track.previewUrl, hasActiveVoipCall: vm.activeCall != nil)
                                        }
                                    } label: {
                                        Image(systemName: isThisPlaying ? "pause.circle.fill" : "play.circle.fill")
                                            .font(.system(size: 28))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .navigationTitle("Ajouter une musique")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou artiste…")
            .onChange(of: query) { _, newValue in
                searchDebounceTask?.cancel()
                searchDebounceTask = Task {
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    guard !Task.isCancelled else { return }
                    isLoading = true
                    tracks = await vm.searchStoryMusic(query: newValue)
                    isLoading = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") {
                        previewAudio.stop()
                        dismiss()
                    }
                }
            }
            .task {
                tracks = await vm.searchStoryMusic(query: "")
                isLoading = false
            }
            .onDisappear {
                previewAudio.stop()
            }
        }
    }
}
