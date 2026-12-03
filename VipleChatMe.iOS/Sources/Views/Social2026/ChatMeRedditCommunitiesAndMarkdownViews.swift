import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - 1. Rendu Markdown Enrichi & Balises Spoiler (`>!spoiler!<` + Floutage Complet)

public struct ChatMeRichMarkdownView: View {
    public let text: String
    public let fontSize: CGFloat
    @State private var revealedSpoilers: Set<Int> = []

    public init(text: String, fontSize: CGFloat = 14.5) {
        self.text = text
        self.fontSize = fontSize
    }

    private enum BlockItem: Identifiable {
        case heading(Int, String)
        case quote(String)
        case code(String)
        case bullet(String)
        case spoilerLine(Int, String)
        case paragraph(Int, String)

        var id: String {
            switch self {
            case .heading(let l, let s): return "h_\(l)_\(s.hashValue)"
            case .quote(let s): return "q_\(s.hashValue)"
            case .code(let s): return "c_\(s.hashValue)"
            case .bullet(let s): return "b_\(s.hashValue)"
            case .spoilerLine(let i, _): return "sp_\(i)"
            case .paragraph(let i, _): return "p_\(i)"
            }
        }
    }

    private var parsedBlocks: [BlockItem] {
        var result: [BlockItem] = []
        let lines = text.components(separatedBy: "\n")
        var inCode = false
        var codeBuffer: [String] = []
        var idx = 0

        for rawLine in lines {
            idx += 1
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCode {
                    result.append(.code(codeBuffer.joined(separator: "\n")))
                    codeBuffer.removeAll()
                    inCode = false
                } else {
                    inCode = true
                }
                continue
            }
            if inCode {
                codeBuffer.append(rawLine)
                continue
            }
            if trimmed.isEmpty { continue }

            if trimmed.hasPrefix("### ") {
                result.append(.heading(3, String(trimmed.dropFirst(4))))
            } else if trimmed.hasPrefix("## ") {
                result.append(.heading(2, String(trimmed.dropFirst(3))))
            } else if trimmed.hasPrefix("# ") {
                result.append(.heading(1, String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix("> ") {
                result.append(.quote(String(trimmed.dropFirst(2))))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                result.append(.bullet(String(trimmed.dropFirst(2))))
            } else if let spRangeStart = trimmed.range(of: ">!"),
                      let spRangeEnd = trimmed.range(of: "!<"),
                      spRangeStart.upperBound <= spRangeEnd.lowerBound {
                let hidden = String(trimmed[spRangeStart.upperBound..<spRangeEnd.lowerBound])
                result.append(.spoilerLine(idx, hidden))
            } else {
                result.append(.paragraph(idx, rawLine))
            }
        }
        if !codeBuffer.isEmpty {
            result.append(.code(codeBuffer.joined(separator: "\n")))
        }
        return result
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(parsedBlocks) { block in
                switch block {
                case .heading(let level, let content):
                    Text(content)
                        .font(.system(size: level == 1 ? fontSize + 4 : (level == 2 ? fontSize + 2 : fontSize + 0.5), weight: .heavy, design: .rounded))
                case .quote(let q):
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(ChatMePalette.aquaMint)
                            .frame(width: 3.5)
                        inlineMarkdownText(q)
                            .italic()
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                case .code(let snippet):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(snippet)
                            .font(.system(size: fontSize - 1.5, design: .monospaced))
                            .padding(10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                case .bullet(let b):
                    HStack(alignment: .top, spacing: 6) {
                        Text("•").bold().foregroundStyle(ChatMePalette.electricBlue)
                        inlineMarkdownText(b)
                    }
                case .spoilerLine(let spIdx, let secret):
                    let shown = revealedSpoilers.contains(spIdx)
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if shown { revealedSpoilers.remove(spIdx) }
                            else { revealedSpoilers.insert(spIdx) }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: shown ? "eye.fill" : "eye.slash.fill")
                                .font(.system(size: 12))
                            Text(shown ? secret : "Spoiler masqué — toucher pour révéler")
                                .font(.system(size: fontSize - 0.5, weight: .semibold))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                case .paragraph(_, let p):
                    inlineMarkdownText(p)
                }
            }
        }
    }

    private func inlineMarkdownText(_ raw: String) -> Text {
        if let attr = try? AttributedString(markdown: raw) {
            return Text(attr).font(.system(size: fontSize))
        }
        return Text(raw).font(.system(size: fontSize))
    }
}

// MARK: - 2. Carte Unifiée Social + Reddit (`ChatMeSocialRedditPostCard`)

public struct ChatMeSocialRedditPostCard: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL

    public let post: ChatMeFeedPost
    public let onOpenThread: (ChatMeFeedPost) -> Void
    public let onOpenCommunity: ((Int) -> Void)?
    public let onOpenAuthor: (ChatMeUser) -> Void
    public let onQuoteOrCrosspost: (ChatMeFeedPost, Bool) -> Void
    public let onHashtagTap: ((String) -> Void)?

    @State private var spoilerRevealed: Bool = false

    public init(
        post: ChatMeFeedPost,
        onOpenThread: @escaping (ChatMeFeedPost) -> Void,
        onOpenCommunity: ((Int) -> Void)? = nil,
        onOpenAuthor: @escaping (ChatMeUser) -> Void,
        onQuoteOrCrosspost: @escaping (ChatMeFeedPost, Bool) -> Void,
        onHashtagTap: ((String) -> Void)? = nil
    ) {
        self.post = post
        self.onOpenThread = onOpenThread
        self.onOpenCommunity = onOpenCommunity
        self.onOpenAuthor = onOpenAuthor
        self.onQuoteOrCrosspost = onQuoteOrCrosspost
        self.onHashtagTap = onHashtagTap
    }

    private var preset: ChatMeCameraFilterPreset {
        ChatMeCameraFilterPreset(rawValue: post.filterPreset) ?? .none
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            headerBar
            badgesRow

            if !post.title.isEmpty {
                Text(post.title)
                    .font(.system(size: 16.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            }

            if post.isSpoiler && !spoilerRevealed {
                Button {
                    withAnimation(.spring(duration: 0.25)) { spoilerRevealed = true }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(ChatMePalette.starAmber)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Contenu Spoiler masqué")
                                .font(.system(size: 14, weight: .bold))
                            Text("Touchez pour afficher le texte et le média")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("Révéler")
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                    }
                    .padding(14)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            } else {
                if !post.body.isEmpty {
                    ChatMeRichMarkdownView(text: post.body, fontSize: 14.5)
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                }

                if let mediaURL = ChatMeSocialMediaURL.resolve(post.mediaUrl), !post.mediaUrl.isEmpty {
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: mediaURL) { phase in
                            if case .success(let img) = phase {
                                img.resizable().scaledToFill()
                            } else {
                                Color.secondary.opacity(0.14).frame(height: 220)
                            }
                        }
                        .frame(maxHeight: 340)
                        .clipped()
                        .overlay(preset.tintOverlay)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                        if !post.tags.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 6) {
                                    ForEach(post.tags) { tag in
                                        Button {
                                            if let u = URL(string: tag.url), !tag.url.isEmpty { openURL(u) }
                                        } label: {
                                            Label(tag.label, systemImage: tag.kind == "livria_book" ? "book.fill" : "tag.fill")
                                                .font(.system(size: 11.5, weight: .bold))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(.ultraThinMaterial, in: Capsule())
                                        }
                                    }
                                }
                                .padding(10)
                            }
                        }
                    }
                }
            }

            if let quoted = post.quotedPost {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 4) {
                        Image(systemName: post.crosspostOfPostId > 0 ? "arrow.triangle.branch" : "arrow.2.squarepath")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(ChatMePalette.aquaMint)
                        Text("\(post.crosspostOfPostId > 0 ? "Crosspost" : "Citation") · \(quoted.authorName)")
                            .font(.system(size: 12, weight: .bold))
                    }
                    if !quoted.title.isEmpty {
                        Text(quoted.title).font(.system(size: 13.5, weight: .bold))
                    }
                    if !quoted.body.isEmpty {
                        Text(quoted.body).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(3)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            if !post.awards.isEmpty {
                HStack(spacing: 6) {
                    ForEach(post.awards) { aw in
                        Text("\(aw.emoji) \(aw.count)")
                            .font(.system(size: 11.5, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(ChatMePalette.starAmber.opacity(0.16), in: Capsule())
                    }
                }
            }

            footerActionsBar
        }
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var headerBar: some View {
        HStack(spacing: 9) {
            Button {
                if !post.isAnonymous, let au = post.author, au.id > 0 {
                    onOpenAuthor(au)
                }
            } label: {
                ChatMeAvatarView(
                    name: post.author?.displayName ?? "Membre",
                    avatarUrl: post.isAnonymous ? "" : (post.author?.avatarUrl ?? ""),
                    colorHex: post.author?.avatarColor ?? "#1A66FF",
                    size: 38
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    if post.communityId > 0 && !post.communitySlug.isEmpty {
                        Button {
                            onOpenCommunity?(post.communityId)
                        } label: {
                            Text("\(post.communityEmoji) c/\(post.communitySlug)")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        .buttonStyle(.plain)
                        Text("·").foregroundStyle(.secondary)
                    }

                    Text(post.author?.displayName ?? "Membre")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .lineLimit(1)

                    if post.author?.isVerified == true && !post.isAnonymous {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }

                HStack(spacing: 6) {
                    Text(ChatMeDateFormatter.shortRelativeTime(from: post.createdAtUtc))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)

                    if !post.authorMemberFlair.isEmpty && !post.isAnonymous {
                        Text(post.authorMemberFlair)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(chatMeHex: post.authorMemberFlairColor))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color(chatMeHex: post.authorMemberFlairColor).opacity(0.14), in: Capsule())
                    }

                    if post.visibility == "close_friends" {
                        Text("🟢 Amis proches")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.onlineGreen)
                    }
                }
            }

            Spacer()

            if !post.isAnonymous, let au = post.author, au.id > 0, au.id != vm.me.id, !au.isFollowedByMe {
                Button {
                    Task { _ = await vm.toggleFollowUser(userId: au.id) }
                } label: {
                    Text("Suivre")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(ChatMePalette.electricBlue.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var badgesRow: some View {
        HStack(spacing: 6) {
            if post.isPinnedInCommunity {
                Label("Épinglé", systemImage: "pin.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.onlineGreen)
            }
            if post.isMegathread {
                Text("🔴 MÉGAFIL EN DIRECT")
                    .font(.system(size: 10, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(Color(chatMeHex: "#EF4444"), in: Capsule())
            }
            if post.isAma {
                Text("🎙️ AMA\(post.amaRole.isEmpty ? "" : " · \(post.amaRole)")")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(ChatMePalette.violetPulse, in: Capsule())
            }
            if !post.postFlair.isEmpty {
                Text(post.postFlair)
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(Color(chatMeHex: post.postFlairColor))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2.5)
                    .background(Color(chatMeHex: post.postFlairColor).opacity(0.15), in: Capsule())
            }
            if post.isResolved {
                Label("Résolu", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.onlineGreen)
            }
            if post.isLocked {
                Label("Verrouillé", systemImage: "lock.fill")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.starAmber)
            }
        }
    }

    private var footerActionsBar: some View {
        HStack(spacing: 10) {
            // Pilule Upvote / Score / Downvote façon Reddit
            HStack(spacing: 6) {
                Button {
                    Task { _ = await vm.voteFeedPost(postId: post.id, vote: 1) }
                } label: {
                    Image(systemName: post.myVote == 1 ? "arrow.up.circle.fill" : "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(post.myVote == 1 ? Color(chatMeHex: "#FF5722") : .secondary)
                }
                .buttonStyle(.plain)

                Text("\(post.voteScore)")
                    .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(post.myVote == 1 ? Color(chatMeHex: "#FF5722") : (post.myVote == -1 ? ChatMePalette.violetPulse : .primary))

                Button {
                    Task { _ = await vm.voteFeedPost(postId: post.id, vote: -1) }
                } label: {
                    Image(systemName: post.myVote == -1 ? "arrow.down.circle.fill" : "arrow.down")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(post.myVote == -1 ? ChatMePalette.violetPulse : .secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())

            // Arborescence Commentaires
            Button {
                onOpenThread(post)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "bubble.left.and.bubble.right")
                    Text("\(post.commentsCount)")
                }
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
            }
            .buttonStyle(.plain)

            // Menu Repost / Citation / Crosspost
            Menu {
                Button {
                    Task {
                        _ = await vm.publishAdvancedSocialOrRedditPost(
                            bodyText: "🔁 Reposté",
                            repostOfPostId: post.id
                        )
                    }
                } label: {
                    Label("Reposter en 1 geste", systemImage: "arrow.2.squarepath")
                }

                Button {
                    onQuoteOrCrosspost(post, false)
                } label: {
                    Label("Citer avec commentaire", systemImage: "quote.bubble.fill")
                }

                Button {
                    onQuoteOrCrosspost(post, true)
                } label: {
                    Label("Crossposter vers c/…", systemImage: "arrow.triangle.branch")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.2.squarepath")
                    if post.repostsCount > 0 {
                        Text("\(post.repostsCount)")
                    }
                }
                .font(.system(size: 12.5, weight: .bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
            }

            Spacer()

            // Menu Récompense Award rapide
            Menu {
                Button("🌟 Pépite d'Or (+15 Karma)") {
                    Task { _ = await vm.givePostOrCommentAward(targetType: "post", targetId: post.id, awardCode: "gold_star") }
                }
                Button("🧠 Coup de Génie (+20 Karma)") {
                    Task { _ = await vm.givePostOrCommentAward(targetType: "post", targetId: post.id, awardCode: "genius") }
                }
                Button("🤝 Très Utile (+10 Karma)") {
                    Task { _ = await vm.givePostOrCommentAward(targetType: "post", targetId: post.id, awardCode: "helpful") }
                }
                Button("💎 Coup de Cœur (+12 Karma)") {
                    Task { _ = await vm.givePostOrCommentAward(targetType: "post", targetId: post.id, awardCode: "heart_gem") }
                }
                Button("👑 Légendaire (+30 Karma)") {
                    Task { _ = await vm.givePostOrCommentAward(targetType: "post", targetId: post.id, awardCode: "fire_crown") }
                }
            } label: {
                Image(systemName: "medal.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(ChatMePalette.starAmber)
                    .padding(7)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: Circle())
            }
        }
    }
}

// MARK: - 3. Hub des Communautés `c/...` & Custom Feeds

private enum CommunitiesHubModal: Identifiable {
    case createCommunity
    case createCustomFeed
    case joinByCode
    case openCommunity(ChatMeCommunity)
    case openCustomFeed(ChatMeCustomFeed)

    var id: String {
        switch self {
        case .createCommunity: return "create_comm"
        case .createCustomFeed: return "create_cf"
        case .joinByCode: return "join_code"
        case .openCommunity(let c): return "comm_\(c.id)"
        case .openCustomFeed(let f): return "cf_\(f.id)"
        }
    }
}

public struct ChatMeCommunitiesSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchQuery: String = ""
    @State private var modal: CommunitiesHubModal? = nil

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ChatMeActiveCommunityVoiceBar()

            // En-tête + Création c/... & Code d'invitation
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Communautés c/… & Salons Vocaux")
                            .font(.system(size: 17, weight: .heavy, design: .rounded))
                        Text("Communautés publiques ou sur invitation, salons vocaux permanents, votes & Wiki.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Menu {
                        Button {
                            modal = .createCommunity
                        } label: {
                            Label("Créer une communauté (publique ou sur invitation)", systemImage: "plus.circle.fill")
                        }
                        Button {
                            modal = .joinByCode
                        } label: {
                            Label("Rejoindre avec un code d'invitation", systemImage: "key.fill")
                        }
                        Button {
                            modal = .createCustomFeed
                        } label: {
                            Label("Nouveau Custom Feed", systemImage: "rectangle.stack.badge.plus")
                        }
                    } label: {
                        Label("Créer", systemImage: "plus")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(ChatMePalette.brandGradient, in: Capsule())
                    }

                    Button {
                        modal = .joinByCode
                    } label: {
                        Label("Code d'invitation", systemImage: "key.fill")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundStyle(ChatMePalette.electricBlue)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(ChatMePalette.electricBlue.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()
                }
            }
            .padding(14)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            // Barre de recherche c/...
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Rechercher c/general, c/lislife, c/lecture…", text: $searchQuery)
                    .onSubmit {
                        Task { await vm.reloadCommunities(query: searchQuery) }
                    }
            }
            .padding(11)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            // Custom Feeds horizontaux
            if !vm.customFeeds.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(vm.customFeeds) { cf in
                            Button {
                                modal = .openCustomFeed(cf)
                            } label: {
                                Label("\(cf.iconEmoji) \(cf.name) (\(cf.communityIds.count))", systemImage: "square.stack.3d.up.fill")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(ChatMePalette.violetPulse.opacity(0.15), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Liste des communautés c/...
            ForEach(filteredCommunities) { comm in
                Button {
                    modal = .openCommunity(comm)
                } label: {
                    HStack(spacing: 12) {
                        Text(comm.iconEmoji)
                            .font(.system(size: 26))
                            .frame(width: 50, height: 50)
                            .background(Color(chatMeHex: comm.bannerHex).opacity(0.2), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(comm.prefixedSlug)
                                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(chatMeHex: comm.bannerHex))
                                if comm.isPrivate {
                                    Label("Sur invitation", systemImage: "lock.fill")
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.starAmber)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.16)))
                                }
                                Text("· \(comm.title)")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    .lineLimit(1)
                            }
                            Text(comm.description)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            Text("\(comm.membersCount) membre(s) · \(comm.postsCount) post(s) · 🔊 \(comm.voiceChannels.count) salon(s)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(ChatMePalette.aquaMint)
                        }
                        Spacer()

                        Button {
                            Task { _ = await vm.toggleJoinCommunity(communityId: comm.id) }
                        } label: {
                            Text(comm.isJoined ? "Membre" : "Rejoindre")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(comm.isJoined ? Color.secondary : Color.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(
                                    comm.isJoined ? AnyShapeStyle(ChatMePalette.subtleFill(for: colorScheme)) : AnyShapeStyle(ChatMePalette.electricBlue),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                    .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .task {
            await vm.reloadCommunities()
            await vm.reloadCustomFeeds()
        }
        .sheet(item: $modal) { route in
            switch route {
            case .createCommunity:
                ChatMeCreateCommunitySheet { created in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        modal = .openCommunity(created)
                    }
                }
                .environmentObject(vm)
            case .createCustomFeed:
                ChatMeCreateCustomFeedSheet()
                    .environmentObject(vm)
            case .joinByCode:
                ChatMeJoinCommunityByCodeSheet { joined in
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        modal = .openCommunity(joined)
                    }
                }
                .environmentObject(vm)
            case .openCommunity(let c):
                ChatMeCommunityDetailSheet(initialCommunity: c)
                    .environmentObject(vm)
            case .openCustomFeed(let f):
                ChatMeCustomFeedStreamSheet(customFeed: f)
                    .environmentObject(vm)
            }
        }
    }

    private var filteredCommunities: [ChatMeCommunity] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return vm.communities }
        return vm.communities.filter {
            $0.slug.lowercased().contains(q) || $0.title.lowercased().contains(q) || $0.description.lowercased().contains(q)
        }
    }
}

// MARK: - 4. Détail Complet d'une Communauté `c/...` (Posts, Tris Hot/Top/New/Controversial, Flairs, Wiki, Classement & ModQueue)

private enum CommunityDetailModal: Identifiable {
    case compose(quotePost: ChatMeFeedPost?, isCrosspost: Bool)
    case thread(ChatMeFeedPost)
    case profile(ChatMeUser)
    case editFlair
    case createVoiceChannel

    var id: String {
        switch self {
        case .compose(let q, let cp): return "comp_\(q?.id ?? 0)_\(cp)"
        case .thread(let p): return "thr_\(p.id)"
        case .profile(let u): return "prof_\(u.id)"
        case .editFlair: return "edit_flair"
        case .createVoiceChannel: return "create_voice"
        }
    }
}

public struct ChatMeCommunityDetailSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    public let initialCommunity: ChatMeCommunity

    @State private var posts: [ChatMeFeedPost] = []
    @State private var selectedSection: String = "posts" // "posts" | "voice" | "wiki" | "leaders" | "rules" | "mod"
    @State private var sortMode: String = "hot"
    @State private var topWindow: String = "all"
    @State private var selectedFlair: String = ""
    @State private var wikiDraft: String = ""
    @State private var automodText: String = ""
    @State private var modal: CommunityDetailModal? = nil

    private var comm: ChatMeCommunity {
        vm.communities.first(where: { $0.id == initialCommunity.id }) ?? initialCommunity
    }

    public init(initialCommunity: ChatMeCommunity) {
        self.initialCommunity = initialCommunity
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    bannerHeader
                    sectionTabsBar

                    if selectedSection == "posts" {
                        ChatMeCommunityVoiceChannelsSection(
                            community: comm,
                            compactPreview: true,
                            onCreateChannel: { modal = .createVoiceChannel }
                        )
                        sortAndFlairBar
                        ForEach(posts) { post in
                            ChatMeSocialRedditPostCard(
                                post: post,
                                onOpenThread: { modal = .thread($0) },
                                onOpenCommunity: nil,
                                onOpenAuthor: { modal = .profile($0) },
                                onQuoteOrCrosspost: { p, cp in modal = .compose(quotePost: p, isCrosspost: cp) }
                            )
                            .padding(.horizontal, 14)
                        }
                    } else if selectedSection == "voice" {
                        ChatMeCommunityVoiceChannelsSection(
                            community: comm,
                            compactPreview: false,
                            onCreateChannel: { modal = .createVoiceChannel }
                        )
                    } else if selectedSection == "wiki" {
                        communityWikiSection
                    } else if selectedSection == "leaders" {
                        communityLeadersSection
                    } else if selectedSection == "rules" {
                        communityRulesSection
                    } else if selectedSection == "mod" {
                        communityModSection
                    }
                }
                .padding(.bottom, 24)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle(comm.prefixedSlug)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        modal = .compose(quotePost: nil, isCrosspost: false)
                    } label: {
                        Label("Publier", systemImage: "square.and.pencil")
                    }
                }
            }
            .task {
                wikiDraft = comm.wikiPages.first?.bodyMarkdown ?? "# Wiki \(comm.prefixedSlug)"
                automodText = comm.automodKeywords.joined(separator: ", ")
                await reloadCommunityPosts()
            }
            .sheet(item: $modal) { route in
                switch route {
                case .compose(let q, let cp):
                    ChatMeAdvancedPostComposerSheet(
                        preselectedCommunityId: comm.id,
                        quotedPost: cp ? nil : q,
                        crosspostSource: cp ? q : nil,
                        onPublished: { Task { await reloadCommunityPosts() } }
                    )
                    .environmentObject(vm)
                case .thread(let p):
                    ChatMeRedditPostThreadSheet(initialPost: p)
                        .environmentObject(vm)
                case .profile(let u):
                    NavigationStack {
                        UserProfileDetailView(initialUser: u)
                            .environmentObject(vm)
                    }
                case .editFlair:
                    ChatMeMemberFlairSheet(community: comm)
                        .environmentObject(vm)
                case .createVoiceChannel:
                    ChatMeCreateVoiceChannelSheet(community: comm)
                        .environmentObject(vm)
                }
            }
        }
    }

    private func reloadCommunityPosts() async {
        posts = await vm.reloadDiscoverFeed(
            mode: "for_you",
            sort: sortMode,
            topWindow: topWindow,
            communityId: comm.id,
            flair: selectedFlair.isEmpty ? nil : selectedFlair,
            modQueueOnly: selectedSection == "mod"
        )
    }

    private var bannerHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(comm.iconEmoji)
                    .font(.system(size: 34))
                    .frame(width: 62, height: 62)
                    .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(comm.prefixedSlug)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                    Text(comm.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                    Text("\(comm.membersCount) membres · \(comm.allowAnonymous ? "Anonymat autorisé 🎭" : "Profils publics")")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.8))
                }
                Spacer()
            }
            Text(comm.description)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.92))

            ChatMeCommunityInviteCodeBanner(community: comm)

            HStack(spacing: 10) {
                if !comm.isPrivate || comm.isJoined {
                    Button {
                        Task { _ = await vm.toggleJoinCommunity(communityId: comm.id) }
                    } label: {
                        Text(comm.isJoined ? "✓ Membre" : "Rejoindre")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.white, in: Capsule())
                    }
                }
                Button {
                    modal = .editFlair
                } label: {
                    Label(comm.myMemberFlair.isEmpty ? "Choisir mon Flair" : "Flair : \(comm.myMemberFlair)", systemImage: "tag.fill")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.white.opacity(0.2), in: Capsule())
                }
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [Color(chatMeHex: comm.bannerHex), Color(chatMeHex: "#0B1933")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    private var sectionTabsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach([
                    ("posts", "Publications"),
                    ("voice", "Salons vocaux 🔊 (\(comm.voiceChannels.count))"),
                    ("wiki", "Wiki 📚"),
                    ("leaders", "Top Contributeurs 🏆"),
                    ("rules", "Règles 📜"),
                    comm.isModerator ? ("mod", "ModQueue (\(comm.modQueueCount)) 🛡️") : nil
                ].compactMap { $0 }, id: \.0) { id, label in
                    Button {
                        selectedSection = id
                        if id == "posts" || id == "mod" {
                            Task { await reloadCommunityPosts() }
                        }
                    } label: {
                        Text(label)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(selectedSection == id ? .white : .primary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                selectedSection == id ? AnyShapeStyle(ChatMePalette.electricBlue) : AnyShapeStyle(ChatMePalette.cardBackground(for: colorScheme)),
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
        }
    }

    private var sortAndFlairBar: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([
                        ("hot", "🔥 Tendances (Hot)"),
                        ("new", "🆕 Récents"),
                        ("top", "⬆️ Top"),
                        ("controversial", "⚡ Controversés")
                    ], id: \.0) { sId, sLabel in
                        Button {
                            sortMode = sId
                            Task { await reloadCommunityPosts() }
                        } label: {
                            Text(sLabel)
                                .font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(sortMode == sId ? ChatMePalette.electricBlue.opacity(0.18) : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    if sortMode == "top" {
                        Menu("Période : \(topWindow.uppercased())") {
                            ForEach(["24h", "week", "month", "all"], id: \.self) { w in
                                Button(w.uppercased()) {
                                    topWindow = w
                                    Task { await reloadCommunityPosts() }
                                }
                            }
                        }
                        .font(.system(size: 12, weight: .bold))
                    }
                }
                .padding(.horizontal, 14)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button {
                        selectedFlair = ""
                        Task { await reloadCommunityPosts() }
                    } label: {
                        Text("Tous les Flairs")
                            .font(.system(size: 11.5, weight: .bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selectedFlair.isEmpty ? ChatMePalette.aquaMint.opacity(0.22) : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    ForEach(comm.flairs, id: \.self) { fl in
                        Button {
                            selectedFlair = fl
                            Task { await reloadCommunityPosts() }
                        } label: {
                            Text(fl)
                                .font(.system(size: 11.5, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(selectedFlair == fl ? ChatMePalette.aquaMint.opacity(0.22) : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
            }
        }
    }

    private var communityWikiSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(comm.wikiPages) { page in
                VStack(alignment: .leading, spacing: 8) {
                    Text(page.title).font(.system(size: 17, weight: .heavy, design: .rounded))
                    ChatMeRichMarkdownView(text: page.bodyMarkdown)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            if comm.isModerator {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Éditer le Wiki Markdown (Modérateur)")
                        .font(.system(size: 14, weight: .bold))
                    TextEditor(text: $wikiDraft)
                        .frame(minHeight: 130)
                        .padding(6)
                        .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))
                    Button("Enregistrer le Wiki") {
                        Task {
                            _ = await vm.updateCommunitySettingsAndWiki(
                                communityId: comm.id,
                                wikiTitle: "Guide de \(comm.prefixedSlug)",
                                wikiMarkdown: wikiDraft
                            )
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(14)
                .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .padding(.horizontal, 14)
    }

    private var communityLeadersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Meilleurs contributeurs de \(comm.prefixedSlug)")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
            if comm.topContributors.isEmpty {
                Text("Publiez dans \(comm.prefixedSlug) pour apparaître en tête du classement !")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(comm.topContributors.enumerated()), id: \.element.id) { idx, item in
                    HStack(spacing: 12) {
                        Text("#\(idx + 1)")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.starAmber)
                        ChatMeAvatarView(name: item.user.displayName, avatarUrl: item.user.avatarUrl, colorHex: item.user.avatarColor, size: 38)
                        Text(item.user.displayName).font(.system(size: 14.5, weight: .bold))
                        Spacer()
                        Text("\(item.postsCount) post(s) · \(item.user.totalKarma) Karma")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 14)
    }

    private var communityRulesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Charte & Règles de \(comm.prefixedSlug)")
                .font(.system(size: 16, weight: .heavy, design: .rounded))
            ForEach(Array(comm.rules.enumerated()), id: \.offset) { idx, rule in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(idx + 1).")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(ChatMePalette.electricBlue)
                    Text(rule).font(.system(size: 14))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 14)
    }

    private var communityModSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Auto-Modérateur (Mots-clés filtrés vers ModQueue)")
                    .font(.system(size: 14.5, weight: .bold))
                TextField("Mots séparés par une virgule…", text: $automodText)
                    .textFieldStyle(.roundedBorder)
                Button("Mettre à jour l'AutoMod") {
                    let words = automodText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    Task {
                        _ = await vm.updateCommunitySettingsAndWiki(communityId: comm.id, automodKeywords: words)
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(14)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18))

            Text("File d'attente ModQueue (\(posts.count))")
                .font(.system(size: 15, weight: .heavy))
            ForEach(posts) { p in
                VStack(alignment: .leading, spacing: 8) {
                    Text(p.title.isEmpty ? p.body : p.title).font(.system(size: 14, weight: .bold))
                    HStack {
                        Button("Approuver") {
                            Task {
                                _ = await vm.moderateCommunityPost(postId: p.id, action: "approve")
                                await reloadCommunityPosts()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        Button("Retirer", role: .destructive) {
                            Task {
                                _ = await vm.moderateCommunityPost(postId: p.id, action: "remove")
                                await reloadCommunityPosts()
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(12)
                .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.horizontal, 14)
    }
}

private struct ChatMeMemberFlairSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    let community: ChatMeCommunity
    @State private var flairText: String = ""
    @State private var flairColor: String = "#00C9B1"

    var body: some View {
        NavigationStack {
            Form {
                Section("Votre Flair de membre dans \(community.prefixedSlug)") {
                    TextField("Ex: Passionné SF, Dev iOS, Vétéran RP…", text: $flairText)
                    Picker("Couleur", selection: $flairColor) {
                        Text("Menthe").tag("#00C9B1")
                        Text("Cobalt").tag("#1A66FF")
                        Text("Violet").tag("#7C4DFF")
                        Text("Or").tag("#F59E0B")
                        Text("Rose").tag("#EC4899")
                    }
                }
            }
            .navigationTitle("Flair de membre")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                flairText = community.myMemberFlair
                flairColor = community.myMemberFlairColor
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        Task {
                            _ = await vm.toggleJoinCommunity(communityId: community.id, memberFlair: flairText, flairColor: flairColor)
                            dismiss()
                        }
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - 5. Fil d'Arborescence Pliable façon Reddit (`ChatMeRedditPostThreadSheet`)

public struct ChatMeRedditPostThreadSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    public let initialPost: ChatMeFeedPost

    @State private var livePost: ChatMeFeedPost
    @State private var commentDraft: String = ""
    @State private var replyTargetComment: ChatMeFeedComment? = nil
    @State private var postAnonymously: Bool = false
    @State private var collapsedCommentIds: Set<Int> = []
    @State private var selfieReactions: [ChatMeCameraSelfieReaction] = []
    @State private var selfiePicker: PhotosPickerItem? = nil
    @State private var showingShareChat: Bool = false

    public init(initialPost: ChatMeFeedPost) {
        self.initialPost = initialPost
        _livePost = State(initialValue: initialPost)
    }

    private var syncedPost: ChatMeFeedPost {
        vm.feedPosts.first(where: { $0.id == livePost.id }) ?? livePost
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ChatMeSocialRedditPostCard(
                            post: syncedPost,
                            onOpenThread: { _ in },
                            onOpenCommunity: nil,
                            onOpenAuthor: { _ in },
                            onQuoteOrCrosspost: { _, _ in }
                        )

                        // Barre d'outils Modération + Partage Chat + Réaction Selfie Caméra
                        HStack(spacing: 10) {
                            PhotosPicker(selection: $selfiePicker, matching: .images) {
                                Label("Réaction Selfie 📸", systemImage: "camera.circle.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                            }
                            .onChange(of: selfiePicker) { _, it in
                                Task {
                                    if let d = try? await it?.loadTransferable(type: Data.self) {
                                        selfieReactions = await vm.sendCameraSelfieReaction(targetType: "post", targetId: syncedPost.id, imageData: d, caption: "")
                                    }
                                }
                            }

                            Button {
                                showingShareChat = true
                            } label: {
                                Label("Envoyer en Chat", systemImage: "paperplane.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            if syncedPost.canModerate {
                                Menu {
                                    Button(syncedPost.isPinnedInCommunity ? "Désépingler" : "Épingler en haut") {
                                        Task {
                                            if let u = await vm.moderateCommunityPost(postId: syncedPost.id, action: "toggle_pin") { livePost = u }
                                        }
                                    }
                                    Button(syncedPost.isLocked ? "Déverrouiller les commentaires" : "Verrouiller les commentaires") {
                                        Task {
                                            if let u = await vm.moderateCommunityPost(postId: syncedPost.id, action: "toggle_lock") { livePost = u }
                                        }
                                    }
                                    Button("Retirer la publication", role: .destructive) {
                                        Task {
                                            _ = await vm.moderateCommunityPost(postId: syncedPost.id, action: "remove")
                                            dismiss()
                                        }
                                    }
                                } label: {
                                    Image(systemName: "shield.lefthalf.filled")
                                        .font(.system(size: 15, weight: .bold))
                                        .padding(8)
                                        .background(ChatMePalette.subtleFill(for: colorScheme), in: Circle())
                                }
                            }
                        }

                        // Bulles de Réactions Selfie Caméra
                        if !selfieReactions.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(selfieReactions) { sr in
                                        VStack(spacing: 3) {
                                            if let u = ChatMeSocialMediaURL.resolve(sr.mediaUrl) {
                                                AsyncImage(url: u) { phase in
                                                    if case .success(let img) = phase {
                                                        img.resizable().scaledToFill()
                                                    } else {
                                                        Color.secondary.opacity(0.2)
                                                    }
                                                }
                                                .frame(width: 52, height: 52)
                                                .clipShape(Circle())
                                                .overlay(Circle().stroke(ChatMePalette.aquaMint, lineWidth: 2))
                                            }
                                            Text(sr.sender?.displayName ?? "Ami")
                                                .font(.system(size: 10, weight: .semibold))
                                                .lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }

                        // Meilleure réponse épinglée (Statut Résolu)
                        if let best = syncedPost.comments.first(where: { $0.isAcceptedAnswer }) {
                            VStack(alignment: .leading, spacing: 6) {
                                Label("Meilleure réponse validée ✅", systemImage: "checkmark.seal.fill")
                                    .font(.system(size: 12.5, weight: .heavy))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                                Text(best.author?.displayName ?? "Membre").font(.system(size: 13, weight: .bold))
                                ChatMeRichMarkdownView(text: best.body, fontSize: 13.5)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(ChatMePalette.onlineGreen.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        Text("Commentaires en arborescence (\(syncedPost.commentsCount))")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))

                        // Arborescence pliable récursive (aplatie par ordre profondeur)
                        let flatTree = buildFlattenedCommentTree(comments: syncedPost.comments, collapsed: collapsedCommentIds)
                        ForEach(flatTree, id: \.comment.id) { node in
                            ChatMeNestedCommentRow(
                                comment: node.comment,
                                depth: node.depth,
                                isCollapsed: collapsedCommentIds.contains(node.comment.id),
                                childrenCount: node.childrenCount,
                                canMarkBestAnswer: syncedPost.canModerate,
                                onToggleCollapse: {
                                    if collapsedCommentIds.contains(node.comment.id) {
                                        collapsedCommentIds.remove(node.comment.id)
                                    } else {
                                        collapsedCommentIds.insert(node.comment.id)
                                    }
                                },
                                onVote: { v in
                                    Task {
                                        if let u = await vm.voteFeedComment(commentId: node.comment.id, vote: v) { livePost = u }
                                    }
                                },
                                onReply: { replyTargetComment = node.comment },
                                onMarkAccepted: {
                                    Task {
                                        if let u = await vm.moderateCommunityPost(
                                            postId: syncedPost.id,
                                            action: "accept_answer",
                                            acceptedCommentId: node.comment.isAcceptedAnswer ? 0 : node.comment.id
                                        ) {
                                            livePost = u
                                        }
                                    }
                                }
                            )
                        }
                    }
                    .padding(14)
                }

                if !syncedPost.isLocked {
                    commentComposerBar
                }
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle(syncedPost.communitySlug.isEmpty ? "Publication" : "c/\(syncedPost.communitySlug)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task {
                selfieReactions = await vm.fetchCameraSelfieReactions(targetType: "post", targetId: syncedPost.id)
            }
            .sheet(isPresented: $showingShareChat) {
                NavigationStack {
                    List(vm.conversations.filter { !$0.isReadOnly }) { conv in
                        Button(conv.title) {
                            Task {
                                await vm.sharePostToConversation(postId: syncedPost.id, conversationId: conv.id)
                                showingShareChat = false
                            }
                        }
                    }
                    .navigationTitle("Partager dans un Chat")
                    .navigationBarTitleDisplayMode(.inline)
                }
                .presentationDetents([.medium])
            }
        }
    }

    private var commentComposerBar: some View {
        VStack(spacing: 6) {
            Divider()
            if let rep = replyTargetComment {
                HStack {
                    Text("Réponse à \(rep.author?.displayName ?? "commentaire")")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                    Spacer()
                    Button { replyTargetComment = nil } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
            }
            HStack(spacing: 8) {
                Button {
                    postAnonymously.toggle()
                } label: {
                    Image(systemName: postAnonymously ? "theatermasks.fill" : "theatermasks")
                        .foregroundStyle(postAnonymously ? ChatMePalette.violetPulse : .secondary)
                }
                .accessibilityLabel("Commenter sous pseudo temporaire")

                TextField(postAnonymously ? "Commenter anonymement (Markdown / >!spoiler!<)…" : "Ajouter un commentaire…", text: $commentDraft)
                    .textFieldStyle(.roundedBorder)

                Button {
                    let body = commentDraft
                    let parentId = replyTargetComment?.id ?? 0
                    commentDraft = ""
                    replyTargetComment = nil
                    Task {
                        if let u = await vm.addNestedComment(postId: syncedPost.id, bodyText: body, parentCommentId: parentId, isAnonymous: postAnonymously) {
                            livePost = u
                        }
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                .disabled(commentDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .background(ChatMePalette.cardBackground(for: colorScheme))
    }

    private struct FlattenedNode {
        let comment: ChatMeFeedComment
        let depth: Int
        let childrenCount: Int
    }

    private func buildFlattenedCommentTree(comments: [ChatMeFeedComment], collapsed: Set<Int>) -> [FlattenedNode] {
        var byParent: [Int: [ChatMeFeedComment]] = [:]
        let allIds = Set(comments.map(\.id))
        for c in comments {
            let pid = (c.parentCommentId > 0 && allIds.contains(c.parentCommentId)) ? c.parentCommentId : 0
            byParent[pid, default: []].append(c)
        }
        var out: [FlattenedNode] = []
        func visit(_ list: [ChatMeFeedComment], depth: Int) {
            for item in list {
                let kids = byParent[item.id] ?? []
                out.append(FlattenedNode(comment: item, depth: min(depth, 5), childrenCount: kids.count))
                if !collapsed.contains(item.id) && !kids.isEmpty {
                    visit(kids, depth: depth + 1)
                }
            }
        }
        visit(byParent[0] ?? [], depth: 0)
        return out
    }
}

private struct ChatMeNestedCommentRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let comment: ChatMeFeedComment
    let depth: Int
    let isCollapsed: Bool
    let childrenCount: Int
    let canMarkBestAnswer: Bool
    let onToggleCollapse: () -> Void
    let onVote: (Int) -> Void
    let onReply: () -> Void
    let onMarkAccepted: () -> Void

    private static let depthColors: [Color] = [
        Color(chatMeHex: "#1A66FF"),
        Color(chatMeHex: "#00C9B1"),
        Color(chatMeHex: "#7C4DFF"),
        Color(chatMeHex: "#F59E0B"),
        Color(chatMeHex: "#EC4899")
    ]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if depth > 0 {
                HStack(spacing: 6) {
                    ForEach(0..<depth, id: \.self) { lvl in
                        Rectangle()
                            .fill(Self.depthColors[lvl % Self.depthColors.count].opacity(0.65))
                            .frame(width: 2.5)
                    }
                }
                .padding(.leading, 4)
            }

            VStack(alignment: .leading, spacing: 6) {
                Button(action: onToggleCollapse) {
                    HStack(spacing: 6) {
                        Text(comment.author?.displayName ?? "Membre")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                        if comment.isOp {
                            Text("OP")
                                .font(.system(size: 10, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(ChatMePalette.electricBlue, in: Capsule())
                        }
                        if comment.isAcceptedAnswer {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(ChatMePalette.onlineGreen)
                        }
                        Text("· \(ChatMeDateFormatter.shortRelativeTime(from: comment.createdAtUtc))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                        if isCollapsed {
                            Text("[+\(childrenCount + 1) replié]")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(ChatMePalette.aquaMint)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.plain)

                if !isCollapsed {
                    ChatMeRichMarkdownView(text: comment.body, fontSize: 13.5)

                    HStack(spacing: 12) {
                        HStack(spacing: 5) {
                            Button { onVote(1) } label: {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(comment.myVote == 1 ? Color(chatMeHex: "#FF5722") : .secondary)
                            }
                            Text("\(comment.score)")
                                .font(.system(size: 12, weight: .bold))
                            Button { onVote(-1) } label: {
                                Image(systemName: "arrow.down")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(comment.myVote == -1 ? ChatMePalette.violetPulse : .secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Button("Répondre", action: onReply)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                            .buttonStyle(.plain)

                        if canMarkBestAnswer {
                            Button(comment.isAcceptedAnswer ? "Retirer Résolu" : "Meilleure réponse ✅", action: onMarkAccepted)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(ChatMePalette.onlineGreen)
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(10)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

// MARK: - 6. Compositeur Avancé Social + Reddit (Communauté `c/...`, Flair, Spoiler, AMA, Megathread, Anonyme, Thread Multi-Posts & Tags Livria)

public struct ChatMeAdvancedPostComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var preselectedCommunityId: Int
    public var quotedPost: ChatMeFeedPost?
    public var crosspostSource: ChatMeFeedPost?
    public var onPublished: (() -> Void)?

    @State private var communityId: Int = 0
    @State private var title: String = ""
    @State private var bodyText: String = ""
    @State private var extraThreadPosts: [String] = []
    @State private var visibility: String = "everyone"
    @State private var selectedFlair: String = ""
    @State private var isSpoiler: Bool = false
    @State private var isAma: Bool = false
    @State private var amaRole: String = ""
    @State private var isMegathread: Bool = false
    @State private var isAnonymous: Bool = false
    @State private var photoPicker: PhotosPickerItem? = nil
    @State private var rawImageData: Data? = nil
    @State private var selectedFilter: ChatMeCameraFilterPreset = .none
    @State private var livriaQuery: String = ""
    @State private var livriaResults: [ChatMeLivriaBook] = []
    @State private var tags: [ChatMeProductTag] = []
    @State private var isSending: Bool = false

    public init(
        preselectedCommunityId: Int = 0,
        quotedPost: ChatMeFeedPost? = nil,
        crosspostSource: ChatMeFeedPost? = nil,
        onPublished: (() -> Void)? = nil
    ) {
        self.preselectedCommunityId = preselectedCommunityId
        self.quotedPost = quotedPost
        self.crosspostSource = crosspostSource
        self.onPublished = onPublished
    }

    private var selectedCommunity: ChatMeCommunity? {
        vm.communities.first(where: { $0.id == communityId })
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Destination & Audience") {
                    Picker("Où publier ?", selection: $communityId) {
                        Text("🌐 Mon Fil Social général").tag(0)
                        ForEach(vm.communities) { c in
                            Text("\(c.iconEmoji) \(c.prefixedSlug) — \(c.title)").tag(c.id)
                        }
                    }

                    if communityId == 0 {
                        Picker("Audience", selection: $visibility) {
                            Text("Tout le monde").tag("everyone")
                            Text("Amis uniquement").tag("friends")
                            Text("🟢 Cercle Amis proches").tag("close_friends")
                        }
                    } else if let comm = selectedCommunity, !comm.flairs.isEmpty {
                        Picker("Flair de publication", selection: $selectedFlair) {
                            Text("Aucun flair").tag("")
                            ForEach(comm.flairs, id: \.self) { fl in
                                Text(fl).tag(fl)
                            }
                        }
                    }
                }

                if let q = quotedPost ?? crosspostSource {
                    Section(crosspostSource != nil ? "Crosspost depuis" : "Publication citée") {
                        Text("\(q.author?.displayName ?? "Membre") : \(q.title.isEmpty ? q.body : q.title)")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }

                Section("Contenu (Markdown `#`, `**gras**`, ````code```` & `>!spoiler!<` supportés)") {
                    TextField("Titre accrocheur (recommandé en c/…)", text: $title)
                    TextField("Écrivez votre publication, #hashtag ou récit…", text: $bodyText, axis: .vertical)
                        .lineLimit(4...10)
                }

                Section("Fil multi-posts (Thread enchaîné)") {
                    ForEach(Array(extraThreadPosts.enumerated()), id: \.offset) { idx, _ in
                        TextField("Suite du fil #\(idx + 2)…", text: Binding(
                            get: { extraThreadPosts[idx] },
                            set: { extraThreadPosts[idx] = $0 }
                        ), axis: .vertical)
                    }
                    Button {
                        extraThreadPosts.append("")
                    } label: {
                        Label("Ajouter un post suivant au Thread", systemImage: "plus.bubble.fill")
                    }
                }

                Section("Photo, Filtre & Épingle Livria") {
                    PhotosPicker(selection: $photoPicker, matching: .images) {
                        Label(rawImageData == nil ? "Joindre une photo" : "Photo jointe ✓", systemImage: "photo.on.rectangle.angled")
                    }
                    .onChange(of: photoPicker) { _, it in
                        Task {
                            if let d = try? await it?.loadTransferable(type: Data.self) { rawImageData = d }
                        }
                    }

                    if rawImageData != nil {
                        Picker("Filtre photo", selection: $selectedFilter) {
                            ForEach(ChatMeCameraFilterPreset.allCases) { f in
                                Text(f.title).tag(f)
                            }
                        }
                    }

                    HStack {
                        TextField("Taguer un livre Livria…", text: $livriaQuery)
                        Button("Chercher") {
                            Task { livriaResults = await vm.searchLivriaBooks(query: livriaQuery) }
                        }
                    }
                    ForEach(livriaResults.prefix(3)) { b in
                        Button {
                            tags.append(ChatMeProductTag(kind: "livria_book", label: b.title, subtitle: b.author, priceText: "Livria", url: b.url.isEmpty ? "https://livria.store" : b.url))
                            livriaResults = []
                        } label: {
                            Label("\(b.title) — \(b.author)", systemImage: "plus.circle.fill")
                                .font(.system(size: 13))
                        }
                    }
                }

                Section("Options Reddit & Anonymat") {
                    Toggle("Balise Spoiler (flouter jusqu'au clic)", isOn: $isSpoiler)
                    Toggle("Session AMA (« Posez-moi vos questions »)", isOn: $isAma)
                    if isAma {
                        TextField("Votre rôle AMA (ex: Auteur Livria, Médecin, Dev…)", text: $amaRole)
                    }
                    Toggle("Mégafil en direct (Megathread)", isOn: $isMegathread)
                    if communityId == 0 || selectedCommunity?.allowAnonymous == true {
                        Toggle("Publier sous Pseudo temporaire anonyme 🎭", isOn: $isAnonymous)
                    }
                }
            }
            .navigationTitle(crosspostSource != nil ? "Crosspost" : "Nouvelle publication")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if preselectedCommunityId > 0 { communityId = preselectedCommunityId }
                if let cp = crosspostSource, title.isEmpty { title = cp.title }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isSending = true
                        Task {
                            var finalData = rawImageData
                            #if canImport(UIKit)
                            if let d = rawImageData, selectedFilter != .none, let ui = UIImage(data: d) {
                                finalData = selectedFilter.apply(to: ui).jpegData(compressionQuality: 0.88) ?? d
                            }
                            #endif
                            let created = await vm.publishAdvancedSocialOrRedditPost(
                                title: title,
                                bodyText: bodyText,
                                imageData: finalData,
                                visibility: visibility,
                                communityId: communityId,
                                postFlair: selectedFlair,
                                isSpoiler: isSpoiler,
                                isAma: isAma,
                                amaRole: amaRole,
                                isMegathread: isMegathread,
                                isAnonymous: isAnonymous,
                                repostOfPostId: quotedPost?.id ?? 0,
                                crosspostOfPostId: crosspostSource?.id ?? 0,
                                threadContinuationBodies: extraThreadPosts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty },
                                tags: tags,
                                filterPreset: selectedFilter.rawValue
                            )
                            isSending = false
                            if created != nil {
                                onPublished?()
                                dismiss()
                            }
                        }
                    } label: {
                        if isSending { ProgressView() } else { Text("Publier").bold() }
                    }
                    .disabled(isSending)
                }
            }
        }
    }
}

// MARK: - Feuilles de Création Communauté `c/...` & Custom Feed

private struct ChatMeCreateCommunitySheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    var onCreated: ((ChatMeCommunity) -> Void)? = nil

    @State private var slug: String = ""
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var emoji: String = "🌟"
    @State private var bannerHex: String = "#1A66FF"
    @State private var flairsRaw: String = "Discussion, Question, Mème, Aide, AMA"
    @State private var rulesRaw: String = "Respect et courtoisie envers tous les membres."
    @State private var allowAnonymous: Bool = true
    @State private var isPrivate: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Identité c/…") {
                    TextField("Identifiant court (ex: cinema, cuisine, musique)", text: $slug)
                        .textInputAutocapitalization(.never)
                    TextField("Titre complet", text: $title)
                    TextField("Description", text: $description, axis: .vertical)
                }

                Section {
                    Toggle(isOn: $isPrivate) {
                        Label("Communauté sur invitation uniquement", systemImage: "key.fill")
                    }
                } header: {
                    Text("Accès & Confidentialité")
                } footer: {
                    Text(isPrivate
                         ? "Un code d'accès unique (ex : CM-7K9P2X) sera généré automatiquement. Seuls les membres disposant de ce code pourront rejoindre la communauté et accéder à ses salons vocaux et publications."
                         : "Communauté publique : visible dans l'explorateur et ouverte à tous.")
                }

                Section("Apparence") {
                    Picker("Icône", selection: $emoji) {
                        ForEach(["🌟", "🎬", "🎵", "📚", "🎮", "🚀", "⚽", "🍳"], id: \.self) { e in
                            Text(e).tag(e)
                        }
                    }
                    .pickerStyle(.segmented)
                    Picker("Couleur bannière", selection: $bannerHex) {
                        Text("Cobalt").tag("#1A66FF")
                        Text("Néon Violet").tag("#7C4DFF")
                        Text("Menthe").tag("#00C9B1")
                        Text("Corail").tag("#EF4444")
                        Text("Or").tag("#F59E0B")
                    }
                }
                Section("Flairs & Règles") {
                    TextField("Flairs séparés par virgule", text: $flairsRaw)
                    TextField("Règles principales", text: $rulesRaw, axis: .vertical)
                    Toggle("Autoriser les posts sous pseudo temporaire", isOn: $allowAnonymous)
                }
            }
            .navigationTitle("Créer c/\(slug.isEmpty ? "…" : slug)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        let fl = flairsRaw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                        let ru = rulesRaw.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
                        Task {
                            if let created = await vm.createCommunity(
                                slug: slug,
                                title: title,
                                description: description,
                                iconEmoji: emoji,
                                bannerHex: bannerHex,
                                rules: ru,
                                flairs: fl,
                                allowAnonymous: allowAnonymous,
                                isPrivate: isPrivate
                            ) {
                                dismiss()
                                onCreated?(created)
                            }
                        }
                    }
                    .bold()
                    .disabled(slug.trimmingCharacters(in: .whitespaces).count < 3)
                }
            }
        }
    }
}

private struct ChatMeCreateCustomFeedSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var emoji: String = "⚡"
    @State private var selectedIds: Set<Int> = []
    @State private var isPublic: Bool = true

    var body: some View {
        NavigationStack {
            Form {
                Section("Nom du Custom Feed") {
                    TextField("Ex: Actu Tech & Lecture", text: $name)
                    Toggle("Flux partageable publiquement", isOn: $isPublic)
                }
                Section("Communautés incluses") {
                    ForEach(vm.communities) { c in
                        Button {
                            if selectedIds.contains(c.id) { selectedIds.remove(c.id) }
                            else { selectedIds.insert(c.id) }
                        } label: {
                            HStack {
                                Text("\(c.iconEmoji) \(c.prefixedSlug) — \(c.title)")
                                Spacer()
                                if selectedIds.contains(c.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Nouveau Custom Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        Task {
                            await vm.createCustomFeed(name: name, iconEmoji: emoji, communityIds: Array(selectedIds), isPublic: isPublic)
                            dismiss()
                        }
                    }
                    .bold()
                    .disabled(selectedIds.isEmpty)
                }
            }
        }
    }
}

private struct ChatMeCustomFeedStreamSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let customFeed: ChatMeCustomFeed
    @State private var posts: [ChatMeFeedPost] = []
    @State private var activeThread: ChatMeFeedPost? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(posts) { p in
                        ChatMeSocialRedditPostCard(
                            post: p,
                            onOpenThread: { activeThread = $0 },
                            onOpenCommunity: nil,
                            onOpenAuthor: { _ in },
                            onQuoteOrCrosspost: { _, _ in }
                        )
                        .padding(.horizontal, 14)
                    }
                }
                .padding(.vertical, 12)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("\(customFeed.iconEmoji) \(customFeed.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task {
                posts = await vm.reloadDiscoverFeed(customFeedId: customFeed.id)
            }
            .sheet(item: $activeThread) { p in
                ChatMeRedditPostThreadSheet(initialPost: p)
                    .environmentObject(vm)
            }
        }
    }
}
