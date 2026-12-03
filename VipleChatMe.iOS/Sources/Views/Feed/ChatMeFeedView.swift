import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 2 : Super-Hub Social & Reddit « Fil » (`ChatMe 2026.12.4` — Pour toi, Suivis, c/Communautés, Clips, Instant Live, Lives & Photodump)

private enum FeedHubTab: String, CaseIterable, Identifiable {
    case forYou = "for_you"
    case following = "following"
    case communities = "communities"
    case clips = "clips"
    case instantLive = "instant_live"
    case liveSpaces = "lives"
    case photodump = "photodump"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .forYou: return "✨ Pour toi"
        case .following: return "👥 Suivis"
        case .communities: return "🌐 c/Communautés"
        case .clips: return "🎬 Clips"
        case .instantLive: return "⚡ Instant Live"
        case .liveSpaces: return "🎙️ Lives"
        case .photodump: return "📸 Photodump"
        }
    }
}

private enum FeedSheetModalRoute: Identifiable {
    case composePost(quote: ChatMeFeedPost?, crosspost: Bool)
    case postThread(ChatMeFeedPost)
    case profile(ChatMeUser)
    case community(ChatMeCommunity)
    case note24h
    case storyQuestionsInbox
    case friendshipPlanet

    var id: String {
        switch self {
        case .composePost(let q, let cp): return "comp_\(q?.id ?? 0)_\(cp)"
        case .postThread(let p): return "thr_\(p.id)"
        case .profile(let u): return "prof_\(u.id)"
        case .community(let c): return "comm_\(c.id)"
        case .note24h: return "note24h"
        case .storyQuestionsInbox: return "sqinbox"
        case .friendshipPlanet: return "planet"
        }
    }
}

private enum FeedFullScreenRoute: Identifiable {
    case storyComposer
    case storyPlayer(ChatMeStoryGroup)
    case clipsFullscreen

    var id: String {
        switch self {
        case .storyComposer: return "story_comp"
        case .storyPlayer(let g): return "story_play_\(g.id)"
        case .clipsFullscreen: return "clips_fs"
        }
    }
}

public struct ChatMeFeedView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @State private var selectedHubTab: FeedHubTab = .forYou
    @State private var activeModal: FeedSheetModalRoute? = nil
    @State private var activeFullScreen: FeedFullScreenRoute? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    LazyVStack(spacing: 14) {
                        hubModeSwitcherBar

                        switch selectedHubTab {
                        case .forYou, .following:
                            storiesAndNotesStrip
                            trendingHashtagsAndSortBar
                            quickComposerBanner
                            postsStreamList
                        case .communities:
                            ChatMeCommunitiesSectionView()
                        case .clips:
                            ChatMeClipsFeedView(embeddedInFeed: true)
                                .padding(.horizontal, 12)
                        case .instantLive:
                            ChatMeInstantLiveSectionView()
                        case .liveSpaces:
                            ChatMeLiveSpacesSectionView()
                        case .photodump:
                            ChatMePhotodumpSectionView()
                        }
                    }
                    .padding(.vertical, 10)
                }
                .refreshable {
                    await refreshCurrentFeedSurface()
                }
            }
            .navigationTitle("Fil Social")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        activeFullScreen = .clipsFullscreen
                    } label: {
                        Image(systemName: "play.rectangle.on.rectangle.fill")
                            .font(.system(size: 15.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                    .accessibilityLabel("Ouvrir ChatMe Clips plein écran")

                    Button {
                        activeModal = .storyQuestionsInbox
                    } label: {
                        Image(systemName: "questionmark.bubble.fill")
                            .font(.system(size: 15.5, weight: .bold))
                    }
                    .accessibilityLabel("Boîte à questions Story")

                    Button {
                        activeModal = .composePost(quote: nil, crosspost: false)
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 16.5, weight: .bold))
                    }
                    .accessibilityLabel("Nouvelle publication")
                }
            }
            .task {
                await refreshCurrentFeedSurface()
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 12_000_000_000)
                    guard !Task.isCancelled, scenePhase == .active, vm.selectedTab == .feed else { continue }
                    if selectedHubTab == .forYou || selectedHubTab == .following {
                        await vm.reloadStories()
                        _ = await vm.reloadDiscoverFeed()
                    }
                }
            }
            .sheet(item: $activeModal) { route in
                FeedSheetRouterHost(route: route)
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $activeFullScreen) { route in
                FeedFullScreenRouterHost(route: route)
                    .environmentObject(vm)
            }
        }
    }

    private func refreshCurrentFeedSurface() async {
        await vm.reloadStories()
        switch selectedHubTab {
        case .forYou:
            vm.activeDiscoverMode = "for_you"
            _ = await vm.reloadDiscoverFeed(mode: "for_you")
        case .following:
            vm.activeDiscoverMode = "following"
            _ = await vm.reloadDiscoverFeed(mode: "following")
        case .communities:
            await vm.reloadCommunities()
            await vm.reloadCustomFeeds()
        case .clips:
            await vm.reloadClips()
        case .instantLive:
            await vm.reloadInstantLive()
        case .liveSpaces:
            await vm.reloadLiveRooms()
        case .photodump:
            await vm.reloadCollabAlbums()
        }
    }

    // MARK: - 1. Sélecteur de Modes Social & Reddit

    private var hubModeSwitcherBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FeedHubTab.allCases) { tab in
                    let isSelected = selectedHubTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selectedHubTab = tab
                        }
                        Task { await refreshCurrentFeedSurface() }
                    } label: {
                        Text(tab.label)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(isSelected ? .white : ChatMePalette.primaryText(for: colorScheme))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                isSelected ? AnyShapeStyle(ChatMePalette.brandGradient) : AnyShapeStyle(ChatMePalette.cardBackground(for: colorScheme)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 2. Bandeau Stories 24h (Anneau Vert Amis Proches + Bulles Notes Musicales)

    private var storiesAndNotesStrip: some View {
        let myStoryGroup = vm.stories.first(where: { $0.author.id == vm.me.id })
        let otherStoryGroups = vm.stories.filter { $0.author.id != vm.me.id }

        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 13) {
                // Ma Story + Ma Note 24h musicale
                VStack(spacing: 5) {
                    ZStack(alignment: .top) {
                        ZStack(alignment: .bottomTrailing) {
                            Button {
                                if let myStoryGroup {
                                    activeFullScreen = .storyPlayer(myStoryGroup)
                                } else {
                                    activeFullScreen = .storyComposer
                                }
                            } label: {
                                ZStack {
                                    if let myStoryGroup {
                                        Circle()
                                            .strokeBorder(
                                                myStoryGroup.hasCloseFriendsStory
                                                    ? AnyShapeStyle(ChatMePalette.onlineGreen)
                                                    : AnyShapeStyle(ChatMePalette.brandGradient),
                                                lineWidth: 2.8
                                            )
                                            .frame(width: 62, height: 62)
                                    }
                                    ChatMeFramedAvatarView(user: vm.me, size: 54)
                                }
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeFullScreen = .storyComposer
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 14)

                        Button {
                            activeModal = .note24h
                        } label: {
                            let labelText = !vm.me.noteMusicTitle.isEmpty
                                ? "🎵 \(vm.me.noteMusicTitle)"
                                : (vm.me.noteText.isEmpty ? "+ Note 24h" : vm.me.noteText)
                            Text(labelText)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(ChatMePalette.cardBackground(for: colorScheme), in: Capsule())
                                .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                        }
                        .buttonStyle(.plain)
                    }

                    Text(vm.isAdminModeActive ? "@chatme" : "Ma Story")
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                }
                .frame(width: 78)

                // Stories actives des autres membres (Anneau vert si Cercle Amis proches)
                ForEach(otherStoryGroups) { group in
                    Button {
                        activeFullScreen = .storyPlayer(group)
                    } label: {
                        VStack(spacing: 5) {
                            ZStack(alignment: .top) {
                                ZStack {
                                    Circle()
                                        .strokeBorder(
                                            group.hasCloseFriendsStory
                                                ? AnyShapeStyle(ChatMePalette.onlineGreen)
                                                : (group.hasUnseen ? AnyShapeStyle(ChatMePalette.brandGradient) : AnyShapeStyle(Color.secondary.opacity(0.32))),
                                            lineWidth: 2.8
                                        )
                                        .frame(width: 62, height: 62)

                                    ChatMeAvatarView(
                                        name: group.author.displayName,
                                        avatarUrl: group.author.avatarUrl,
                                        colorHex: group.author.avatarColor,
                                        size: 54
                                    )
                                }
                                .padding(.top, 14)

                                if !group.author.noteMusicTitle.isEmpty || !group.author.noteText.isEmpty {
                                    Text(!group.author.noteMusicTitle.isEmpty ? "🎵 \(group.author.noteMusicTitle)" : group.author.noteText)
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(ChatMePalette.cardBackground(for: colorScheme), in: Capsule())
                                        .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                                }
                            }
                            Text(group.author.displayName)
                                .font(.system(size: 11.5, weight: group.hasUnseen ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .frame(width: 78)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    // MARK: - 3. Hashtags # Tendances & Tris Reddit (Hot / Récents / Top / Controversés)

    private var trendingHashtagsAndSortBar: some View {
        VStack(spacing: 8) {
            if !vm.trendingHashtags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        if let activeTag = vm.activeHashtagFilter {
                            Button {
                                vm.activeHashtagFilter = nil
                                Task { _ = await vm.reloadDiscoverFeed() }
                            } label: {
                                Label("\(activeTag) ✕", systemImage: "number")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
                                    .background(ChatMePalette.electricBlue, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        ForEach(vm.trendingHashtags) { item in
                            Button {
                                vm.activeHashtagFilter = (vm.activeHashtagFilter == item.tag) ? nil : item.tag
                                Task { _ = await vm.reloadDiscoverFeed() }
                            } label: {
                                Text(item.tag)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5.5)
                                    .background(ChatMePalette.electricBlue.opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([
                        ("hot", "🔥 Tendances"),
                        ("new", "🆕 Récents"),
                        ("top", "⬆️ Top"),
                        ("controversial", "⚡ Controversés")
                    ], id: \.0) { sId, sLabel in
                        let selected = vm.activeRedditSort == sId
                        Button {
                            vm.activeRedditSort = sId
                            Task { _ = await vm.reloadDiscoverFeed(sort: sId) }
                        } label: {
                            Text(sLabel)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(selected ? ChatMePalette.electricBlue : .secondary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    selected ? ChatMePalette.electricBlue.opacity(0.15) : ChatMePalette.subtleFill(for: colorScheme),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        activeModal = .friendshipPlanet
                    } label: {
                        Text("🪐 Planète & Flammes")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(ChatMePalette.starAmber)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(ChatMePalette.starAmber.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
            }
        }
    }

    // MARK: - 4. Carte de Publication Rapide & Flux Social / Reddit

    private var quickComposerBanner: some View {
        Button {
            activeModal = .composePost(quote: nil, crosspost: false)
        } label: {
            HStack(spacing: 11) {
                ChatMeAvatarView(name: vm.me.displayName, avatarUrl: vm.me.avatarUrl, colorHex: vm.me.avatarColor, size: 38)
                Text("Publier un post, un fil Markdown, un AMA ou dans c/…")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "photo.on.rectangle.angled")
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
            .padding(12)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 14)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var postsStreamList: some View {
        if vm.feedPosts.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(ChatMePalette.brandGradient)
                Text("Aucune publication pour ce filtre")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Text("Lancez la conversation dans votre Fil ou rejoignez une communauté c/general, c/lislife ou c/lecture !")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            .padding(28)
        } else {
            ForEach(vm.feedPosts) { post in
                ChatMeSocialRedditPostCard(
                    post: post,
                    onOpenThread: { activeModal = .postThread($0) },
                    onOpenCommunity: { cid in
                        if let c = vm.communities.first(where: { $0.id == cid }) {
                            activeModal = .community(c)
                        }
                    },
                    onOpenAuthor: { activeModal = .profile($0) },
                    onQuoteOrCrosspost: { p, cp in
                        activeModal = .composePost(quote: p, crosspost: cp)
                    },
                    onHashtagTap: { tag in
                        vm.activeHashtagFilter = tag
                        Task { _ = await vm.reloadDiscoverFeed(hashtag: tag) }
                    }
                )
                .padding(.horizontal, 14)
            }
        }
    }
}

private struct FeedSheetRouterHost: View {
    @EnvironmentObject var vm: ChatMeViewModel
    let route: FeedSheetModalRoute

    var body: some View {
        switch route {
        case .composePost(let quote, let crosspost):
            ChatMeAdvancedPostComposerSheet(
                quotedPost: crosspost ? nil : quote,
                crosspostSource: crosspost ? quote : nil
            )
            .environmentObject(vm)
        case .postThread(let post):
            ChatMeRedditPostThreadSheet(initialPost: post)
                .environmentObject(vm)
        case .profile(let user):
            NavigationStack {
                UserProfileDetailView(initialUser: user)
                    .environmentObject(vm)
            }
        case .community(let comm):
            ChatMeCommunityDetailSheet(initialCommunity: comm)
                .environmentObject(vm)
        case .note24h:
            ChatMeNote24hComposerSheet()
                .environmentObject(vm)
        case .storyQuestionsInbox:
            ChatMeStoryQuestionsInboxSheet()
                .environmentObject(vm)
        case .friendshipPlanet:
            ChatMeFriendshipPlanetSheet()
                .environmentObject(vm)
        }
    }
}

private struct FeedFullScreenRouterHost: View {
    @EnvironmentObject var vm: ChatMeViewModel
    let route: FeedFullScreenRoute

    var body: some View {
        switch route {
        case .storyComposer:
            StoryComposerSheet()
                .environmentObject(vm)
        case .storyPlayer(let group):
            StoryPlayerFullScreenView(storyGroup: group)
                .environmentObject(vm)
        case .clipsFullscreen:
            ChatMeClipsFeedView(embeddedInFeed: false)
                .environmentObject(vm)
        }
    }
}
