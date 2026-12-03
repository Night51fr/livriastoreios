import SwiftUI

// MARK: - Fiche Profil Complète Viple ID + ChatMe + Hub Gaming + Livria Social (`UserProfileDetailView.swift` • Swift 6)

private enum UserProfileModalRoute: String, Identifiable {
    case report
    case customizer
    case gamerHub

    var id: String { rawValue }
}

public struct UserProfileDetailView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    public let initialUser: ChatMeUser
    @State private var profile: ChatMeUser
    @State private var isLoadingFullProfile: Bool = true
    @State private var showingRemoveConfirm: Bool = false
    @State private var showingBlockConfirm: Bool = false
    @State private var activeProfileSheet: UserProfileModalRoute? = nil

    public init(initialUser: ChatMeUser) {
        self.initialUser = initialUser
        self._profile = State(initialValue: initialUser)
    }

    private var isMe: Bool {
        profile.id == vm.me.id
    }

    public var body: some View {
        ZStack {
            ChatMePalette.screenBackground(for: colorScheme)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    identityHeroCard

                    if !isMe {
                        actionButtonsRow
                    }

                    ChatMeBentoShowcaseSection(
                        user: profile,
                        isMe: isMe,
                        onEditBento: { activeProfileSheet = .customizer }
                    )

                    if hasPersonalizationInfo {
                        personalizationAboutCard
                    }

                    if let book = profile.favoriteBook, !book.title.isEmpty {
                        favoriteBookCard(book)
                    }

                    if let gaming = profile.gamerHub, gaming.hasProfile {
                        gamerHubSectionCard(gaming)
                    } else if isMe {
                        gamerHubOnboardingPromptCard
                    }

                    if let livria = profile.livriaSocial, livria.hasProfile {
                        livriaSocialSectionCard(livria)
                    }

                    if !isMe && profile.handle != "chatme" {
                        moderationCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
        }
        .navigationTitle(isMe ? "Mon profil" : profile.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isMe {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        activeProfileSheet = .customizer
                    } label: {
                        Label("Personnaliser", systemImage: "pencil")
                            .font(.system(size: 14, weight: .bold))
                    }
                }
            }
        }
        .task(id: initialUser.id) {
            isLoadingFullProfile = true
            if let enriched = await vm.fetchFullUserProfile(userId: initialUser.id) {
                profile = enriched
            }
            isLoadingFullProfile = false
        }
        .alert("Retirer de vos amis ?", isPresented: $showingRemoveConfirm) {
            Button("Annuler", role: .cancel) {}
            Button("Supprimer", role: .destructive) {
                Task {
                    await vm.removeFriend(peerUserId: profile.id)
                    profile.relationshipStatus = "none"
                }
            }
        } message: {
            Text("\(profile.displayName) ne fera plus partie de votre liste d'amis ChatMe.")
        }
        .alert("Bloquer \(profile.displayName) ?", isPresented: $showingBlockConfirm) {
            Button("Annuler", role: .cancel) {}
            Button("Bloquer", role: .destructive) {
                Task {
                    await vm.blockUser(peerUserId: profile.id)
                    profile.isBlockedByMe = true
                    profile.relationshipStatus = "blocked"
                }
            }
        } message: {
            Text("Cette personne ne pourra plus vous envoyer de messages ni vous appeler sur ChatMe.")
        }
        .sheet(item: $activeProfileSheet) { route in
            switch route {
            case .report:
                ReportUserSheet(targetUser: profile)
                    .environmentObject(vm)
            case .customizer:
                NavigationStack {
                    ChatMeUnifiedProfileCustomizerView()
                        .environmentObject(vm)
                }
                .onDisappear {
                    if isMe { profile = vm.me }
                }
            case .gamerHub:
                CenelisGamerHubWizardAndEditorSheet { updated in
                    if isMe {
                        profile.gamerHub = updated
                    }
                }
                .environmentObject(vm)
            }
        }
    }

    // MARK: - En-tête Identité + Statut « Utilise ChatMe »

    private var bannerGradientColors: [Color] {
        switch profile.bannerTheme {
        case "cyber_violet": return [Color(chatMeHex: "#7C4DFF"), Color(chatMeHex: "#EC4899")]
        case "solar_gold": return [Color(chatMeHex: "#F59E0B"), Color(chatMeHex: "#EF4444")]
        case "emerald_mist": return [Color(chatMeHex: "#059669"), Color(chatMeHex: "#00C9B1")]
        default: return [Color(chatMeHex: "#1A66FF"), Color(chatMeHex: "#00C9B1")]
        }
    }

    private var identityHeroCard: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .bottom) {
                Group {
                    if let bUrl = ChatMeSocialMediaURL.resolve(profile.bannerUrl), !profile.bannerUrl.isEmpty {
                        AsyncImage(url: bUrl) { phase in
                            if case .success(let img) = phase {
                                img.resizable().scaledToFill()
                            } else {
                                LinearGradient(colors: bannerGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                            }
                        }
                    } else {
                        LinearGradient(colors: bannerGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                }
                .frame(height: 108)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.bottom, 42)

                ChatMeFramedAvatarView(user: profile, size: 92)
            }

            VStack(spacing: 5) {
                HStack(spacing: 6) {
                    Text(profile.displayName)
                        .font(.system(size: 23, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    if profile.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }

                Text("@\(profile.handle)")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)

                if !profile.vipleMail.isEmpty {
                    Text(profile.vipleMail)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }

                if profile.handle != "chatme" {
                    if profile.isOnline {
                        Text("En ligne")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ChatMePalette.onlineGreen)
                    } else if profile.usesChatMe,
                              let realSeen = ChatMeDateFormatter.realSyncedLastSeenText(from: profile.lastSeenUtc) {
                        Text(realSeen)
                            .font(.system(size: 12.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            // Badges certifié & d'utilisation de ChatMe
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    if profile.isVerified {
                        HStack(spacing: 5) {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11.5, weight: .bold))
                            Text(profile.handle == "chatme" ? "Compte officiel certifié" : "Compte certifié")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                    }

                    HStack(spacing: 5) {
                        Image(systemName: profile.usesChatMe ? "bubble.left.and.bubble.right.fill" : "person.crop.circle.badge.clock")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(profile.usesChatMe ? "Utilise ChatMe" : "Pas encore connecté sur ChatMe")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(
                            profile.usesChatMe
                                ? ChatMePalette.onlineGreen.opacity(0.16)
                                : ChatMePalette.subtleFill(for: colorScheme)
                        )
                    )
                    .foregroundStyle(profile.usesChatMe ? ChatMePalette.onlineGreen : .secondary)
                }

                if !profile.moodText.isEmpty || !profile.noteText.isEmpty {
                    Text(profile.noteText.isEmpty ? "\(profile.moodEmoji) \(profile.moodText)" : profile.noteText)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                }
            }

            if !profile.aboutBio.isEmpty {
                Text(profile.aboutBio)
                    .font(.system(size: 14))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }

            if isLoadingFullProfile {
                ProgressView()
                    .scaleEffect(0.85)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    // MARK: - Actions Rapides (Ajouter / Supprimer / Écrire / Appeler)

    private var actionButtonsRow: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                if profile.isBlockedByMe {
                    Button {
                        Task {
                            await vm.unblockUser(peerUserId: profile.id)
                            profile.isBlockedByMe = false
                            profile.relationshipStatus = "none"
                        }
                    } label: {
                        Label("Débloquer ce compte", systemImage: "hand.raised.slash.fill")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
                    }
                } else {
                    relationPrimaryButton

                    Button {
                        Task {
                            if let conv = await vm.startDirectConversation(with: profile.id) {
                                dismiss()
                                vm.requestOpenConversation(conv.id, forceRefresh: false)
                            }
                        }
                    } label: {
                        Label("Message", systemImage: "bubble.left.fill")
                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.brandGradient))
                            .foregroundStyle(.white)
                    }
                }
            }

            if !profile.isBlockedByMe {
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                        Task { await vm.startCall(with: profile, isVideo: false) }
                    } label: {
                        Label("Appel vocal", systemImage: "phone.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }

                    Button {
                        dismiss()
                        Task { await vm.startCall(with: profile, isVideo: true) }
                    } label: {
                        Label("Appel vidéo", systemImage: "video.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }

                    Button {
                        Task {
                            if let updated = await vm.toggleFollowUser(userId: profile.id) {
                                profile = updated
                            } else {
                                profile.isFollowedByMe.toggle()
                            }
                        }
                    } label: {
                        Label(profile.isFollowedByMe ? "Suivi ✓" : "Suivre", systemImage: profile.isFollowedByMe ? "checkmark.circle.fill" : "plus.circle.fill")
                            .font(.system(size: 13.5, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                            .foregroundStyle(profile.isFollowedByMe ? ChatMePalette.onlineGreen : ChatMePalette.violetPulse)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var relationPrimaryButton: some View {
        switch profile.relationshipStatus {
        case "accepted":
            Button {
                showingRemoveConfirm = true
            } label: {
                Label("Retirer l'ami", systemImage: "person.badge.minus")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                    .foregroundStyle(ChatMePalette.dangerRed)
            }

        case "pending_outgoing":
            HStack(spacing: 6) {
                Image(systemName: "clock.fill")
                Text("Invitation envoyée")
            }
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
            .foregroundStyle(.secondary)

        case "pending_incoming":
            Button {
                Task {
                    await vm.respondFriendRequest(peerUserId: profile.id, accept: true)
                    profile.relationshipStatus = "accepted"
                }
            } label: {
                Label("Accepter l'invitation", systemImage: "person.badge.shield.checkmark.fill")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.onlineGreen))
                    .foregroundStyle(.white)
            }

        default:
            Button {
                Task {
                    await vm.sendFriendRequest(target: "\(profile.id)")
                    profile.relationshipStatus = "pending_outgoing"
                }
            } label: {
                Label("Ajouter en ami", systemImage: "person.badge.plus")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.electricBlue.opacity(0.16)))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
        }
    }

    // MARK: - Section Personnalisation Optionnelle

    private var hasPersonalizationInfo: Bool {
        !profile.hobbies.isEmpty ||
        !profile.availability.isEmpty ||
        !profile.joinReason.isEmpty ||
        !profile.favoriteMusic.isEmpty
    }

    private var personalizationAboutCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("En savoir plus", systemImage: "sparkles")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            if !profile.hobbies.isEmpty {
                personalDetailRow(icon: "heart.fill", tint: .pink, title: "Ce que j'aime faire", value: profile.hobbies)
            }
            if !profile.availability.isEmpty {
                personalDetailRow(icon: "calendar.badge.clock", tint: ChatMePalette.aquaMint, title: "Disponibilités", value: profile.availability)
            }
            if !profile.joinReason.isEmpty {
                personalDetailRow(icon: "hand.wave.fill", tint: ChatMePalette.electricBlue, title: "Pourquoi je suis sur ChatMe", value: profile.joinReason)
            }
            if !profile.favoriteMusic.isEmpty {
                personalDetailRow(icon: "music.note", tint: ChatMePalette.violetPulse, title: "Musique préférée", value: profile.favoriteMusic)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    private func personalDetailRow(icon: String, tint: Color, title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tint.opacity(0.14)))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            }
        }
    }

    private func favoriteBookCard(_ book: ChatMeLivriaBook) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Livre coup de cœur sur Livria", systemImage: "book.closed.fill")
                .font(.system(size: 15, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            HStack(spacing: 13) {
                livriaCoverImage(urlStr: book.coverUrl, width: 52, height: 76)

                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.system(size: 15.5, weight: .bold))
                        .lineLimit(2)
                    Text(book.author)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    if !book.genre.isEmpty {
                        Text(book.genre)
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.14)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
                Spacer()
                if !book.url.isEmpty, let targetURL = URL(string: book.url) {
                    Button {
                        openURL(targetURL)
                    } label: {
                        Image(systemName: "arrow.up.right.square.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    // MARK: - Section Gaming (`Hub` & `Hub-RP` — Avatar strictement celui du Hub ou photo de profil !)

    private var gamerHubOnboardingPromptCard: some View {
        Button {
            activeProfileSheet = .gamerHub
        } label: {
            HStack(spacing: 13) {
                Image(systemName: "gamecontroller.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(LinearGradient(colors: [ChatMePalette.violetPulse, ChatMePalette.electricBlue], startPoint: .topLeading, endPoint: .bottomTrailing))
                    )

                VStack(alignment: .leading, spacing: 3) {
                    Text("Créer mon profil Cenelis Games Hub")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    Text("Choisissez votre pseudo joueur, vos plateformes et débloquez LisLife RP gratuitement.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(ChatMePalette.violetPulse.opacity(0.28), lineWidth: 1.2)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func gamerHubSectionCard(_ gaming: ChatMeGamerHubProfile) -> some View {
        let hubAvatarToDisplay = gaming.avatarUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? profile.avatarUrl
            : gaming.avatarUrl

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Cenelis Games Hub", systemImage: "gamecontroller.fill")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Spacer()
                if gaming.isOnlineInGame {
                    Text("En jeu")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.18)))
                        .foregroundStyle(ChatMePalette.onlineGreen)
                }
                if isMe {
                    Button {
                        activeProfileSheet = .gamerHub
                    } label: {
                        Label("Personnaliser", systemImage: "pencil")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(ChatMePalette.aquaMint.opacity(0.16)))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 13) {
                ChatMeAvatarView(
                    name: gaming.displayName.isEmpty ? profile.displayName : gaming.displayName,
                    avatarUrl: hubAvatarToDisplay,
                    colorHex: gaming.bannerColor,
                    size: 54,
                    isOnline: gaming.isOnlineInGame
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(gaming.displayName.isEmpty ? profile.displayName : gaming.displayName)
                            .font(.system(size: 16, weight: .bold))
                        if !gaming.playstyleTag.isEmpty {
                            Text(gaming.playstyleTag)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Color(chatMeHex: gaming.bannerColor).opacity(0.18)))
                                .foregroundStyle(Color(chatMeHex: gaming.bannerColor))
                        }
                    }
                    Text("@\(gaming.gamerHandle) · Niveau \(gaming.level) (\(gaming.xp) XP)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(ChatMePalette.aquaMint)
                    if !gaming.statusText.isEmpty {
                        Text(gaming.statusText)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }

            if !gaming.gamerMotto.isEmpty {
                Text("« \(gaming.gamerMotto) »")
                    .font(.system(size: 12.5, weight: .medium, design: .rounded))
                    .italic()
                    .foregroundStyle(.secondary)
            }

            if !gaming.platforms.isEmpty || !gaming.favoriteGames.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(gaming.platforms, id: \.self) { plat in
                            Text("🎮 \(plat)")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.14)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        ForEach(gaming.favoriteGames, id: \.self) { game in
                            Text(game)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                        }
                    }
                }
            }

            if gaming.ownsLisLife || !gaming.dlcs.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if gaming.ownsLisLife {
                            Label("LisLife", systemImage: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        ForEach(gaming.dlcs, id: \.self) { dlc in
                            Text(dlc)
                                .font(.system(size: 11.5, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                        }
                    }
                }
            }

            if let rp = gaming.rpCharacter, !rp.characterName.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Personnage LisLife RP")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if !rp.jobLabel.isEmpty {
                            Text(rp.jobGrade.isEmpty ? rp.jobLabel : "\(rp.jobLabel) · \(rp.jobGrade)")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(ChatMePalette.violetPulse)
                        }
                    }

                    Text("\(rp.characterName) (\(rp.age) ans)")
                        .font(.system(size: 14.5, weight: .bold))

                    if !rp.playstyle.isEmpty || !rp.likesToDo.isEmpty {
                        Text([rp.playstyle, rp.likesToDo].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ChatMePalette.subtleFill(for: colorScheme))
                )
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    // MARK: - Section Livria Social (Stats Gamification, Listes Publiées & Bibliothèque)

    private func livriaSocialSectionCard(_ livria: ChatMeLivriaSocialProfile) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Label("Livria Social", systemImage: "books.vertical.fill")
                    .font(.system(size: 16, weight: .black, design: .rounded))
                Spacer()
                if livria.isLivriaPlus {
                    Text("Livria+")
                        .font(.system(size: 11.5, weight: .black, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.2)))
                        .foregroundStyle(ChatMePalette.starAmber)
                }
            }

            HStack(spacing: 8) {
                statPill(value: "Niv. \(livria.level)", label: "\(livria.xp) XP")
                statPill(value: "\(livria.streakDays) j", label: "Série lecture")
                statPill(value: "\(livria.loyaltyPoints)", label: "Points")
                statPill(value: "\(livria.libraryBooks.count)", label: "Livres")
            }

            if !livria.badges.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Badges débloqués")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(livria.badges) { badge in
                                HStack(spacing: 5) {
                                    Text(badge.icon.isEmpty ? "🏅" : badge.icon)
                                    Text(badge.name)
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            }
                        }
                    }
                }
            }

            if !livria.publishedLists.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Listes publiées (\(livria.publishedLists.count))")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.secondary)

                    ForEach(livria.publishedLists) { list in
                        HStack(spacing: 10) {
                            Text(list.emoji)
                                .font(.system(size: 22))
                                .frame(width: 38, height: 38)
                                .background(RoundedRectangle(cornerRadius: 10).fill(ChatMePalette.subtleFill(for: colorScheme)))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(list.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .lineLimit(1)
                                Text("\(list.booksCount) livre(s) · \(list.viewsCount) lecture(s)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 14).fill(ChatMePalette.subtleFill(for: colorScheme)))
                    }
                }
            }

            if !livria.libraryBooks.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("En bibliothèque")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.secondary)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(livria.libraryBooks) { book in
                                VStack(alignment: .leading, spacing: 5) {
                                    livriaCoverImage(urlStr: book.coverUrl, width: 78, height: 112)
                                    Text(book.title)
                                        .font(.system(size: 12, weight: .bold))
                                        .lineLimit(1)
                                    Text(book.statusLabel.isEmpty ? book.author : book.statusLabel)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                .frame(width: 82)
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    private func statPill(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 14.5, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
    }

    private func livriaCoverImage(urlStr: String, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if let url = URL(string: urlStr), !urlStr.isEmpty {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        bookFallbackRect
                    }
                }
            } else {
                bookFallbackRect
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var bookFallbackRect: some View {
        ZStack {
            ChatMePalette.brandGradient
            Image(systemName: "book.fill")
                .foregroundStyle(.white.opacity(0.9))
        }
    }

    // MARK: - Blocage & Signalement

    private var moderationCard: some View {
        VStack(spacing: 10) {
            if !profile.isBlockedByMe {
                Button(role: .destructive) {
                    showingBlockConfirm = true
                } label: {
                    HStack {
                        Image(systemName: "hand.raised.fill")
                        Text("Bloquer \(profile.displayName)")
                        Spacer()
                    }
                    .font(.system(size: 14.5, weight: .semibold))
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                }
            }

            Button(role: .destructive) {
                activeProfileSheet = .report
            } label: {
                HStack {
                    Image(systemName: "exclamationmark.bubble.fill")
                    Text("Signaler ce profil")
                    Spacer()
                }
                .font(.system(size: 14.5, weight: .semibold))
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
            }
        }
    }
}

public struct ReportUserSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let targetUser: ChatMeUser
    public var conversationId: Int? = nil

    @State private var selectedReason: String = "Comportement inapproprié"
    @State private var details: String = ""
    @State private var alsoBlock: Bool = false

    private let reasons = [
        "Comportement inapproprié",
        "messages indésirables ou spam",
        "Usurpation d'identité",
        "Harcèlement",
        "Autre motif"
    ]

    public init(targetUser: ChatMeUser, conversationId: Int? = nil) {
        self.targetUser = targetUser
        self.conversationId = conversationId
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Motif du signalement") {
                    Picker("Motif", selection: $selectedReason) {
                        ForEach(reasons, id: \.self) { r in
                            Text(r).tag(r)
                        }
                    }
                }

                Section("Précisions (optionnel)") {
                    TextField("Expliquez brièvement la situation…", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section {
                    Toggle("Bloquer également \(targetUser.displayName)", isOn: $alsoBlock)
                }
            }
            .navigationTitle("Signaler")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Envoyer") {
                        Task {
                            await vm.reportUser(
                                peerUserId: targetUser.id,
                                reason: selectedReason,
                                details: details,
                                conversationId: conversationId
                            )
                            if alsoBlock {
                                await vm.blockUser(peerUserId: targetUser.id, reason: selectedReason)
                            }
                            dismiss()
                        }
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}
