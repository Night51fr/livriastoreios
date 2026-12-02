import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 2 : Le « Fil » (Publications texte, photos, réactions horizontales, commentaires, Stories 24h & Actualités)

public struct ChatMeFeedView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @State private var showingPostComposer: Bool = false
    @State private var openComposerWithPhotoPicker: Bool = false
    @State private var showingStoryComposer: Bool = false
    @State private var activeStoryGroup: ChatMeStoryGroup? = nil
    @State private var selectedProfileUser: ChatMeUser? = nil
    @State private var commentsSheetPostId: Int? = nil
    @State private var fullScreenPhotoURL: URL? = nil
    @State private var reactionPickerPostId: Int? = nil

    private let filterOptions: [(id: String, label: String, icon: String)] = [
        ("all", "Tout", "sparkles"),
        ("posts", "Publications", "bubble.left.and.text.bubble.right.fill"),
        ("news", "Actualités", "newspaper.fill"),
        ("friends", "Amis", "person.2.fill")
    ]

    private let quickReactions = ["❤️", "🔥", "😂", "👏", "😮", "👍"]

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 14) {
                        storiesHorizontalStrip
                        quickComposerCard
                        filterPillsBar

                        if vm.feedPosts.isEmpty {
                            emptyFeedPlaceholder
                        } else {
                            ForEach(vm.feedPosts) { post in
                                feedPostCard(post)
                                    .padding(.horizontal, 14)
                            }
                        }
                    }
                    .padding(.vertical, 12)
                }
                .refreshable {
                    await vm.reloadStories()
                    await vm.reloadFeed(filter: vm.activeFeedFilter)
                }
            }
            .navigationTitle("Fil")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        openComposerWithPhotoPicker = false
                        showingPostComposer = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 16.5, weight: .bold))
                    }
                    .accessibilityLabel("Nouvelle publication")
                }
            }
            .task {
                await vm.reloadStories()
                await vm.reloadFeed(filter: vm.activeFeedFilter)

                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 8_000_000_000)
                    guard !Task.isCancelled, scenePhase == .active, vm.selectedTab == .feed else { continue }
                    await vm.reloadStories()
                    await vm.reloadFeed(filter: vm.activeFeedFilter)
                }
            }
            .onChange(of: vm.selectedTab) { _, tab in
                if tab == .feed {
                    Task {
                        await vm.reloadStories()
                        await vm.reloadFeed(filter: vm.activeFeedFilter)
                    }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active && vm.selectedTab == .feed {
                    Task {
                        await vm.reloadStories()
                        await vm.reloadFeed(filter: vm.activeFeedFilter)
                    }
                }
            }
            .sheet(isPresented: $showingPostComposer) {
                FeedPostComposerSheet(autoOpenPhotoPicker: openComposerWithPhotoPicker)
                    .environmentObject(vm)
            }
            .fullScreenCover(isPresented: $showingStoryComposer) {
                StoryComposerSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $activeStoryGroup) { group in
                StoryPlayerFullScreenView(storyGroup: group)
                    .environmentObject(vm)
            }
            .sheet(item: $selectedProfileUser) { user in
                NavigationStack {
                    UserProfileDetailView(initialUser: user)
                        .environmentObject(vm)
                }
            }
            .sheet(isPresented: Binding(
                get: { commentsSheetPostId != nil },
                set: { if !$0 { commentsSheetPostId = nil } }
            )) {
                if let postId = commentsSheetPostId {
                    FeedCommentsSheet(postId: postId)
                        .environmentObject(vm)
                }
            }
            .fullScreenCover(isPresented: Binding(
                get: { fullScreenPhotoURL != nil },
                set: { if !$0 { fullScreenPhotoURL = nil } }
            )) {
                if let url = fullScreenPhotoURL {
                    FeedPhotoZoomOverlay(url: url) {
                        fullScreenPhotoURL = nil
                    }
                }
            }
        }
    }

    // MARK: - Bandeau Stories 24h (Votre Story + Toutes les autres Stories actives)

    private var storiesHorizontalStrip: some View {
        let myStoryGroup = vm.stories.first(where: { $0.author.id == vm.me.id })
        let otherStoryGroups = vm.stories.filter { $0.author.id != vm.me.id }

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 13) {
                VStack(spacing: 6) {
                    ZStack(alignment: .bottomTrailing) {
                        Button {
                            if let myStoryGroup {
                                activeStoryGroup = myStoryGroup
                            } else {
                                showingStoryComposer = true
                            }
                        } label: {
                            ZStack {
                                if let myStoryGroup {
                                    Circle()
                                        .strokeBorder(
                                            myStoryGroup.hasUnseen
                                                ? AnyShapeStyle(ChatMePalette.brandGradient)
                                                : AnyShapeStyle(ChatMePalette.electricBlue.opacity(0.65)),
                                            lineWidth: 2.6
                                        )
                                        .frame(width: 62, height: 62)
                                }

                                ChatMeAvatarView(
                                    name: vm.me.displayName.isEmpty ? "Moi" : vm.me.displayName,
                                    avatarUrl: vm.me.avatarUrl,
                                    colorHex: vm.me.avatarColor,
                                    size: myStoryGroup == nil ? 56 : 54
                                )
                            }
                        }
                        .buttonStyle(.plain)

                        Button {
                            showingStoryComposer = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(ChatMePalette.electricBlue)
                                .background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))
                        }
                        .buttonStyle(.plain)
                    }
                    Text(vm.isAdminModeActive ? "@chatme" : "Ma Story")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .lineLimit(1)
                }
                .frame(width: 72)

                ForEach(otherStoryGroups) { group in
                    Button {
                        activeStoryGroup = group
                    } label: {
                        VStack(spacing: 6) {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        group.hasUnseen
                                            ? AnyShapeStyle(ChatMePalette.brandGradient)
                                            : AnyShapeStyle(Color.secondary.opacity(0.32)),
                                        lineWidth: 2.6
                                    )
                                    .frame(width: 62, height: 62)

                                ChatMeAvatarView(
                                    name: group.author.displayName,
                                    avatarUrl: group.author.avatarUrl,
                                    colorHex: group.author.avatarColor,
                                    size: 54
                                )
                            }
                            HStack(spacing: 2) {
                                Text(group.author.displayName)
                                    .font(.system(size: 11.5, weight: group.hasUnseen ? .bold : .medium, design: .rounded))
                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    .lineLimit(1)
                                if group.author.isVerified {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                        .frame(width: 72)
                    }
                    .buttonStyle(.plain)
                }

                let storyAuthorIds = Set(vm.stories.map(\.author.id))
                ForEach(vm.contacts.filter { !storyAuthorIds.contains($0.id) && $0.id != vm.me.id }) { friend in
                    Button {
                        selectedProfileUser = friend
                    } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .top) {
                                ChatMeAvatarView(
                                    name: friend.displayName,
                                    avatarUrl: friend.avatarUrl,
                                    colorHex: friend.avatarColor,
                                    size: 56,
                                    isOnline: friend.isOnline
                                )

                                if !friend.noteText.isEmpty {
                                    Text(friend.noteText)
                                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule()
                                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                                                .shadow(color: .black.opacity(0.14), radius: 4, y: 1)
                                        )
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        .offset(y: -8)
                                }
                            }
                            HStack(spacing: 2) {
                                Text(friend.firstName.isEmpty ? friend.displayName : friend.firstName)
                                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                    .lineLimit(1)
                                if friend.isVerified {
                                    Image(systemName: "checkmark.seal.fill")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                        .frame(width: 72)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Carte Rapide « Publier dans le Fil »

    private var quickComposerCard: some View {
        HStack(spacing: 12) {
            ChatMeAvatarView(
                name: vm.me.displayName.isEmpty ? "Moi" : vm.me.displayName,
                avatarUrl: vm.me.avatarUrl,
                colorHex: vm.me.avatarColor,
                size: 42
            )

            Button {
                openComposerWithPhotoPicker = false
                showingPostComposer = true
            } label: {
                HStack {
                    Text("Partagez un message, une photo ou une actu…")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    Capsule()
                        .fill(ChatMePalette.subtleFill(for: colorScheme))
                )
            }
            .buttonStyle(.plain)

            Button {
                openComposerWithPhotoPicker = true
                showingPostComposer = true
            } label: {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(ChatMePalette.aquaMint)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(ChatMePalette.aquaMint.opacity(0.14))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Publier une photo")
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
        .padding(.horizontal, 14)
    }

    // MARK: - Barre de Filtres (Tout · Publications · Actualités · Amis)

    private var filterPillsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filterOptions, id: \.id) { opt in
                    let isSelected = vm.activeFeedFilter == opt.id
                    Button {
                        Task { await vm.reloadFeed(filter: opt.id) }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: opt.icon)
                                .font(.system(size: 12, weight: .bold))
                            Text(opt.label)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(isSelected ? AnyShapeStyle(ChatMePalette.brandGradient) : AnyShapeStyle(ChatMePalette.cardBackground(for: colorScheme)))
                        )
                        .foregroundStyle(isSelected ? .white : ChatMePalette.primaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var emptyFeedPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "newspaper.circle.fill")
                .font(.system(size: 46))
                .foregroundStyle(ChatMePalette.electricBlue)
            Text("Aucune publication dans cette vue")
                .font(.system(size: 17, weight: .bold, design: .rounded))
            Text("Soyez le premier à partager une photo, une pensée ou une actualité avec vos amis.")
                .font(.system(size: 13.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 42)
    }

    // MARK: - Carte d'une Publication ou d'une Actualité

    private func feedPostCard(_ post: ChatMeFeedPost) -> some View {
        let author = post.author ?? ChatMeUser(displayName: post.isOfficialNews ? "Équipe ChatMe" : "Membre")

        return VStack(alignment: .leading, spacing: 12) {
            // En-tête auteur / badge actualité
            HStack(spacing: 11) {
                Button {
                    selectedProfileUser = author
                } label: {
                    ChatMeAvatarView(
                        name: author.displayName,
                        avatarUrl: author.avatarUrl,
                        colorHex: author.avatarColor,
                        size: 42,
                        isOnline: author.isOnline
                    )
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Button {
                            selectedProfileUser = author
                        } label: {
                            Text(author.displayName)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)

                        if author.isVerified || post.isOfficialNews {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12.5))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }

                        if post.isOfficialNews {
                            Text(post.category.isEmpty ? "ACTUALITÉ" : post.category.uppercased())
                                .font(.system(size: 9.5, weight: .black, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }

                    HStack(spacing: 5) {
                        if !author.handle.isEmpty {
                            Text("@\(author.handle)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text("·")
                                .foregroundStyle(.secondary)
                        }
                        Text(ChatMeDateFormatter.shortRelativeTime(from: post.createdAtUtc))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Image(systemName: post.visibility == "friends" ? "person.2.fill" : "globe")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if post.canDelete || vm.isAdminModeActive {
                    Menu {
                        Button(role: .destructive) {
                            Task { await vm.deleteFeedPost(postId: post.id) }
                        } label: {
                            Label(
                                vm.isAdminModeActive && !post.canDelete
                                    ? "Supprimer (Modération Mode Admin)"
                                    : "Supprimer ma publication",
                                systemImage: "trash"
                            )
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(6)
                    }
                }
            }

            // Titre & résumé éventuels (Actualités ou post titré)
            if !post.title.isEmpty {
                Text(post.title)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            }

            if !post.summary.isEmpty && post.summary != post.body {
                Text(post.summary)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }

            if !post.body.isEmpty {
                Text(post.body)
                    .font(.system(size: 15))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    .lineSpacing(2.5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Photo / Média joint
            if !post.mediaUrl.isEmpty, let mediaURL = ChatMeAPIClient.shared.resolveMediaURL(post.mediaUrl) {
                Button {
                    fullScreenPhotoURL = mediaURL
                } label: {
                    AsyncImage(url: mediaURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 180, maxHeight: 340)
                                .clipped()
                        case .failure:
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(ChatMePalette.subtleFill(for: colorScheme))
                                .frame(height: 180)
                                .overlay(Image(systemName: "photo").font(.title2).foregroundStyle(.secondary))
                        default:
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(ChatMePalette.subtleFill(for: colorScheme))
                                .frame(height: 210)
                                .overlay(ProgressView())
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            // Barre horizontale de réactions emoji (lorsqu'ouverte sur ce post)
            if reactionPickerPostId == post.id {
                HStack(spacing: 12) {
                    ForEach(quickReactions, id: \.self) { emoji in
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                reactionPickerPostId = nil
                            }
                            Task { await vm.toggleFeedReaction(postId: post.id, emoji: emoji) }
                        } label: {
                            Text(emoji)
                                .font(.system(size: 24))
                                .padding(.horizontal, 5)
                                .padding(.vertical, 3)
                                .background(
                                    Circle()
                                        .fill(post.myReactionEmoji == emoji ? ChatMePalette.electricBlue.opacity(0.2) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(ChatMePalette.subtleFill(for: colorScheme))
                )
                .transition(.scale.combined(with: .opacity))
            }

            // Pastilles des réactions existantes
            if !post.reactions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(post.reactions, id: \.emoji) { r in
                            Button {
                                Task { await vm.toggleFeedReaction(postId: post.id, emoji: r.emoji) }
                            } label: {
                                HStack(spacing: 4) {
                                    Text(r.emoji)
                                        .font(.system(size: 13))
                                    Text("\(r.count)")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4.5)
                                .background(
                                    Capsule()
                                        .fill(r.reactedByMe ? ChatMePalette.electricBlue.opacity(0.18) : ChatMePalette.subtleFill(for: colorScheme))
                                )
                                .foregroundStyle(r.reactedByMe ? ChatMePalette.electricBlue : ChatMePalette.primaryText(for: colorScheme))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            Divider()
                .opacity(0.45)

            // Barre d'actions bas de carte (J'aime / Réagir horizontalement · Commenter)
            HStack(spacing: 18) {
                Button {
                    let targetEmoji = post.likedByMe ? post.myReactionEmoji : "❤️"
                    Task { await vm.toggleFeedReaction(postId: post.id, emoji: targetEmoji.isEmpty ? "❤️" : targetEmoji) }
                } label: {
                    HStack(spacing: 6) {
                        if post.likedByMe && !post.myReactionEmoji.isEmpty && post.myReactionEmoji != "❤️" {
                            Text(post.myReactionEmoji)
                                .font(.system(size: 15))
                        } else {
                            Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(post.likedByMe ? ChatMePalette.dangerRed : .secondary)
                        }
                        Text(post.likesCount > 0 ? "\(post.likesCount)" : "J'aime")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(post.likedByMe ? ChatMePalette.primaryText(for: colorScheme) : .secondary)
                    }
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.8)) {
                        reactionPickerPostId = (reactionPickerPostId == post.id) ? nil : post.id
                    }
                } label: {
                    Image(systemName: "face.smiling")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(reactionPickerPostId == post.id ? ChatMePalette.electricBlue : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choisir une réaction")

                Button {
                    commentsSheetPostId = post.id
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bubble.right")
                            .font(.system(size: 14.5, weight: .semibold))
                        Text(post.commentsCount > 0 ? "\(post.commentsCount) commentaire\(post.commentsCount > 1 ? "s" : "")" : "Commenter")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)

                Spacer()
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(
                            post.isOfficialNews ? ChatMePalette.electricBlue.opacity(0.28) : Color.clear,
                            lineWidth: 1.2
                        )
                )
        )
    }
}

// MARK: - Feuille de Rédaction d'une Publication dans le Fil (Texte + Photo + Visibilité)

private struct FeedPostComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let autoOpenPhotoPicker: Bool

    @State private var postBody: String = ""
    @State private var visibility: String = "everyone"
    @State private var publishAsOfficialNews: Bool = false
    @State private var newsTitle: String = ""
    @State private var newsCategory: String = "Actualité"
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var selectedImageData: Data? = nil
    @State private var isPublishing: Bool = false
    @State private var showingDirectPhotoPicker: Bool = false
    @State private var didTriggerAutoPhotoPicker: Bool = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        ChatMeAvatarView(
                            name: vm.me.displayName,
                            avatarUrl: vm.me.avatarUrl,
                            colorHex: vm.me.avatarColor,
                            size: 44
                        )

                        VStack(alignment: .leading, spacing: 4) {
                            Text(publishAsOfficialNews ? "Équipe ChatMe (@chatme)" : vm.me.displayName)
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))

                            Menu {
                                Button {
                                    visibility = "everyone"
                                } label: {
                                    Label("Tout ChatMe", systemImage: "globe")
                                }
                                Button {
                                    visibility = "friends"
                                } label: {
                                    Label("Mes amis uniquement", systemImage: "person.2.fill")
                                }
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: visibility == "friends" ? "person.2.fill" : "globe")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(visibility == "friends" ? "Amis uniquement" : "Tout ChatMe")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 10, weight: .bold))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.14)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }

                        Spacer()
                    }

                    if vm.isAdmin {
                        Toggle(isOn: $publishAsOfficialNews) {
                            Label("Publier comme Actualité officielle", systemImage: "megaphone.fill")
                                .font(.system(size: 13.5, weight: .semibold))
                        }
                        .tint(ChatMePalette.electricBlue)

                        if publishAsOfficialNews {
                            TextField("Titre de l'actualité", text: $newsTitle)
                                .font(.system(size: 16, weight: .bold))
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(ChatMePalette.subtleFill(for: colorScheme)))

                            TextField("Catégorie (ex : Actualité, Nouveauté)", text: $newsCategory)
                                .font(.system(size: 14))
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(ChatMePalette.subtleFill(for: colorScheme)))
                        }
                    }

                    TextField(
                        publishAsOfficialNews ? "Contenu de l'actualité…" : "Exprimez-vous, partagez un moment ou une nouvelle…",
                        text: $postBody,
                        axis: .vertical
                    )
                    .font(.system(size: 16))
                    .lineLimit(4...12)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(ChatMePalette.subtleFill(for: colorScheme))
                    )

                    if let data = selectedImageData {
                        #if canImport(UIKit)
                        if let uiImg = UIImage(data: data) {
                            ZStack(alignment: .topTrailing) {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 230)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                Button {
                                    selectedImageData = nil
                                    selectedPhotoItem = nil
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 26))
                                        .foregroundStyle(.white)
                                        .shadow(radius: 4)
                                        .padding(10)
                                }
                            }
                        }
                        #endif
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        HStack(spacing: 8) {
                            Image(systemName: "photo.fill.on.rectangle.fill")
                                .font(.system(size: 16, weight: .bold))
                            Text(selectedImageData == nil ? "Ajouter une photo" : "Changer la photo")
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            Spacer()
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(ChatMePalette.aquaMint.opacity(0.14))
                        )
                        .foregroundStyle(ChatMePalette.aquaMint)
                    }
                }
                .padding(18)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle(publishAsOfficialNews ? "Nouvelle actualité" : "Nouvelle publication")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await submitPost() }
                    } label: {
                        if isPublishing {
                            ProgressView()
                        } else {
                            Text("Publier")
                                .fontWeight(.bold)
                        }
                    }
                    .disabled(isPublishing || (postBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && selectedImageData == nil))
                }
            }
            .onChange(of: selectedPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    if let raw = try? await item.loadTransferable(type: Data.self), !raw.isEmpty {
                        #if canImport(UIKit)
                        selectedImageData = UIImage(data: raw)?.jpegData(compressionQuality: 0.86) ?? raw
                        #else
                        selectedImageData = raw
                        #endif
                    }
                }
            }
            .photosPicker(isPresented: $showingDirectPhotoPicker, selection: $selectedPhotoItem, matching: .images)
            .task {
                guard autoOpenPhotoPicker, !didTriggerAutoPhotoPicker, selectedImageData == nil else { return }
                didTriggerAutoPhotoPicker = true
                try? await Task.sleep(nanoseconds: 150_000_000)
                if !Task.isCancelled {
                    showingDirectPhotoPicker = true
                }
            }
        }
    }

    private func submitPost() async {
        isPublishing = true
        defer { isPublishing = false }

        if publishAsOfficialNews && vm.isAdmin {
            var coverUrl = ""
            if let data = selectedImageData,
               let up = try? await ChatMeAPIClient.shared.uploadMediaMultipart(
                   fileData: data,
                   fileName: "news_\(Int(Date().timeIntervalSince1970)).jpg",
                   mimeType: "image/jpeg"
               ) {
                coverUrl = up.mediaUrl ?? ""
            }
            let ok = await vm.publishAdminNews(
                title: newsTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Actualité ChatMe" : newsTitle,
                summary: "",
                body: postBody,
                category: newsCategory,
                coverUrl: coverUrl
            )
            if ok {
                await vm.reloadFeed(filter: vm.activeFeedFilter)
                dismiss()
            }
            return
        }

        let ok = await vm.publishFeedPost(
            body: postBody,
            imageData: selectedImageData,
            visibility: visibility
        )
        if ok {
            dismiss()
        }
    }
}

// MARK: - Feuille des Commentaires d'une Publication du Fil

private struct FeedCommentsSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let postId: Int
    @State private var draftComment: String = ""
    @State private var isSending: Bool = false

    private var post: ChatMeFeedPost? {
        vm.feedPosts.first(where: { $0.id == postId })
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let comments = post?.comments, !comments.isEmpty {
                    List {
                        ForEach(comments) { comment in
                            let author = comment.author ?? ChatMeUser(displayName: "Membre")
                            HStack(alignment: .top, spacing: 10) {
                                ChatMeAvatarView(
                                    name: author.displayName,
                                    avatarUrl: author.avatarUrl,
                                    colorHex: author.avatarColor,
                                    size: 34
                                )

                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(author.displayName)
                                            .font(.system(size: 13.5, weight: .bold))
                                        Text(ChatMeDateFormatter.shortRelativeTime(from: comment.createdAtUtc))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(comment.body)
                                        .font(.system(size: 14.5))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.vertical, 4)
                            .listRowBackground(ChatMePalette.cardBackground(for: colorScheme))
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                } else {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 36))
                            .foregroundStyle(.secondary)
                        Text("Aucun commentaire pour le moment")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                Divider()

                HStack(spacing: 10) {
                    TextField("Ajouter un commentaire…", text: $draftComment, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(ChatMePalette.subtleFill(for: colorScheme))
                        )

                    Button {
                        let text = draftComment
                        draftComment = ""
                        isSending = true
                        Task {
                            _ = await vm.addFeedComment(postId: postId, body: text)
                            isSending = false
                        }
                    } label: {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(ChatMePalette.electricBlue))
                    }
                    .disabled(isSending || draftComment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(ChatMePalette.cardBackground(for: colorScheme))
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Commentaires")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct FeedPhotoZoomOverlay: View {
    let url: URL
    let onClose: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ProgressView().tint(.white)
                }
            }

            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.9))
                    .padding(20)
            }
        }
    }
}
