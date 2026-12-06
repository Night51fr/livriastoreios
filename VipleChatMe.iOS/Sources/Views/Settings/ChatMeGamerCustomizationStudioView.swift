import SwiftUI

// MARK: - Assistant de Personnalisation Gamer Animé & Base de Jeux Multi-Plateformes (`ChatMeGamerCustomizationStudioView.swift` • Swift 6)

public struct GamerAuraPreset: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let primaryHex: String
    public let secondaryHex: String
    public let deepBgHex: String
    public let icon: String

    public var primaryColor: Color { Color(chatMeHex: primaryHex) }
    public var secondaryColor: Color { Color(chatMeHex: secondaryHex) }
    public var deepBgColor: Color { Color(chatMeHex: deepBgHex) }

    public static let all: [GamerAuraPreset] = [
        GamerAuraPreset(id: "cyber_cobalt", name: "Cyber Cobalt", primaryHex: "#00F0FF", secondaryHex: "#2563EB", deepBgHex: "#071428", icon: "bolt.fill"),
        GamerAuraPreset(id: "plasma_violet", name: "Plasma Violet", primaryHex: "#A855F7", secondaryHex: "#EC4899", deepBgHex: "#150929", icon: "sparkles"),
        GamerAuraPreset(id: "crimson_overdrive", name: "Crimson Overdrive", primaryHex: "#FF2E63", secondaryHex: "#FF8A00", deepBgHex: "#220812", icon: "flame.fill"),
        GamerAuraPreset(id: "emerald_matrix", name: "Émeraude Matrix", primaryHex: "#10B981", secondaryHex: "#84CC16", deepBgHex: "#061E16", icon: "cpu.fill"),
        GamerAuraPreset(id: "solar_legend", name: "Or Légendaire", primaryHex: "#FBBF24", secondaryHex: "#F97316", deepBgHex: "#221606", icon: "crown.fill"),
        GamerAuraPreset(id: "sakura_arcade", name: "Sakura Arcade", primaryHex: "#F472B6", secondaryHex: "#818CF8", deepBgHex: "#1E0E24", icon: "wand.and.stars"),
        GamerAuraPreset(id: "glacier_esports", name: "Glacier Esport", primaryHex: "#38BDF8", secondaryHex: "#34D399", deepBgHex: "#071B26", icon: "snowflake"),
        GamerAuraPreset(id: "obsidian_pro", name: "Obsidienne Pro", primaryHex: "#94A3B8", secondaryHex: "#38BDF8", deepBgHex: "#0B0F19", icon: "shield.lefthalf.filled")
    ]

    public static func resolve(_ id: String) -> GamerAuraPreset {
        all.first(where: { $0.id == id }) ?? all[0]
    }
}

public struct ChatMeGamerCustomizationStudioView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    public var onBack: (() -> Void)? = nil

    @State private var currentStep: Int = 0
    @State private var gamerHandle: String = ""
    @State private var displayName: String = ""
    @State private var gamerTitleBadge: String = "Légende Cenelis"
    @State private var gamerMotto: String = ""
    @State private var auraTheme: String = "cyber_cobalt"
    @State private var cardStyle: String = "holographic"
    @State private var setupSpecs: String = ""
    @State private var playstyleTag: String = "Compétitif & Stratège"
    @State private var selectedPlatforms: [String] = ["PC", "PS5"]
    @State private var selectedGenres: [String] = ["Action", "Roleplay"]
    @State private var favoriteGames: [ChatMeFavoriteGameItem] = []
    @State private var statusText: String = "Prêt pour une partie !"
    @State private var bioText: String = ""
    @State private var claimFreeLisLife: Bool = true

    @State private var handleCheckStatus: String = ""
    @State private var handleAvailable: Bool = true
    @State private var isSaving: Bool = false
    @State private var saveCelebration: Bool = false

    @State private var gameSearchQuery: String = ""
    @State private var gamePlatformFilter: String = "Toutes"
    @State private var catalogGames: [ChatMeGameCatalogItem] = []
    @State private var isSearchingGames: Bool = false
    @State private var pendingGameToConfigure: ChatMeGameCatalogItem? = nil

    private let stepTitles = ["Identité", "Aura & Style", "Plateformes", "Jeux Favoris", "Statut"]

    public init(onBack: (() -> Void)? = nil) {
        self.onBack = onBack
    }

    private func closeStudio() {
        if let onBack {
            onBack()
        } else {
            dismiss()
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    GamerStudioStepHeaderBar(
                        currentStep: $currentStep,
                        titles: stepTitles
                    )

                    ScrollView {
                        VStack(spacing: 18) {
                            AnimatedHolographicGamerCardView(
                                avatarUrl: vm.me.gamerHub?.avatarUrl.isEmpty == false ? (vm.me.gamerHub?.avatarUrl ?? vm.me.avatarUrl) : vm.me.avatarUrl,
                                displayName: displayName.isEmpty ? vm.me.displayName : displayName,
                                gamerHandle: gamerHandle.isEmpty ? vm.me.handle : gamerHandle,
                                titleBadge: gamerTitleBadge,
                                motto: gamerMotto,
                                playstyle: playstyleTag,
                                statusText: statusText,
                                auraId: auraTheme,
                                cardStyle: cardStyle,
                                level: vm.me.gamerHub?.level ?? 1,
                                xp: vm.me.gamerHub?.xp ?? 150,
                                platforms: selectedPlatforms,
                                favoriteGames: favoriteGames
                            )
                            .scaleEffect(saveCelebration ? 1.03 : 1.0)
                            .animation(.spring(response: 0.42, dampingFraction: 0.72), value: saveCelebration)

                            GamerStudioStepContentRouter(
                                currentStep: currentStep,
                                gamerHandle: $gamerHandle,
                                displayName: $displayName,
                                gamerTitleBadge: $gamerTitleBadge,
                                gamerMotto: $gamerMotto,
                                handleCheckStatus: handleCheckStatus,
                                handleAvailable: handleAvailable,
                                auraTheme: $auraTheme,
                                cardStyle: $cardStyle,
                                setupSpecs: $setupSpecs,
                                playstyleTag: $playstyleTag,
                                selectedPlatforms: $selectedPlatforms,
                                selectedGenres: $selectedGenres,
                                favoriteGames: $favoriteGames,
                                gameSearchQuery: $gameSearchQuery,
                                gamePlatformFilter: $gamePlatformFilter,
                                catalogGames: catalogGames,
                                isSearchingGames: isSearchingGames,
                                statusText: $statusText,
                                bioText: $bioText,
                                claimFreeLisLife: $claimFreeLisLife,
                                onTriggerHandleCheck: verifyHandleLive,
                                onTriggerGameSearch: performGameSearch,
                                onSelectCatalogGame: { game in pendingGameToConfigure = game }
                            )
                            .animation(.spring(response: 0.38, dampingFraction: 0.82), value: currentStep)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 100)
                    }
                }

                VStack {
                    Spacer()
                    GamerStudioBottomNavigationBar(
                        currentStep: $currentStep,
                        maxSteps: stepTitles.count,
                        isSaving: isSaving,
                        onSave: saveGamerCustomization
                    )
                }
            }
            .navigationTitle("Assistant Profil Gamer")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: closeStudio) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                            Text("Retour")
                                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: saveGamerCustomization) {
                        if isSaving {
                            ProgressView().tint(ChatMePalette.electricBlue)
                        } else {
                            Text("Enregistrer")
                                .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                }
            }
            .onAppear(perform: hydrateInitialGamerState)
            .task {
                await performGameSearch()
            }
            .fullScreenCover(item: $pendingGameToConfigure) { game in
                GamerFavoritePlatformPickerFullScreenView(
                    game: game,
                    onCancel: { pendingGameToConfigure = nil },
                    onAddFavorite: { favItem in
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                            favoriteGames.removeAll { $0.gameId == favItem.gameId && $0.platform == favItem.platform }
                            favoriteGames.append(favItem)
                            if !selectedPlatforms.contains(favItem.platform) && favItem.platform != "Gaming" {
                                selectedPlatforms.append(favItem.platform)
                            }
                        }
                        ChatMeHaptics.success()
                        pendingGameToConfigure = nil
                    }
                )
                .environmentObject(themeManager)
            }
        }
        .preferredColorScheme(themeManager.preferredColorScheme)
        .tint(ChatMePalette.electricBlue)
    }

    private func hydrateInitialGamerState() {
        if let g = vm.me.gamerHub, g.hasProfile {
            gamerHandle = g.gamerHandle
            displayName = g.displayName
            gamerTitleBadge = g.gamerTitleBadge.isEmpty ? "Légende Cenelis" : g.gamerTitleBadge
            gamerMotto = g.gamerMotto
            auraTheme = g.auraTheme.isEmpty ? "cyber_cobalt" : g.auraTheme
            cardStyle = g.cardStyle.isEmpty ? "holographic" : g.cardStyle
            setupSpecs = g.setupSpecs
            playstyleTag = g.playstyleTag
            selectedPlatforms = g.platforms.isEmpty ? ["PC", "PS5"] : g.platforms
            selectedGenres = g.favoriteGenres.isEmpty ? ["Action", "Roleplay"] : g.favoriteGenres
            statusText = g.statusText.isEmpty ? "Prêt pour une partie !" : g.statusText
            bioText = g.bio
            if !g.favoriteGamesDetailed.isEmpty {
                favoriteGames = g.favoriteGamesDetailed
            } else {
                favoriteGames = g.favoriteGames.map { ChatMeFavoriteGameItem(gameId: $0.lowercased(), title: $0, platform: g.platforms.first ?? "PC") }
            }
        } else {
            gamerHandle = vm.me.handle
            displayName = vm.me.displayName
            favoriteGames = [
                ChatMeFavoriteGameItem(
                    gameId: "cenelis_lislife_rp",
                    title: "LisLife RP · Cenelis Games",
                    coverUrl: "https://images.unsplash.com/photo-1542751371-adc38448a05e?w=600&q=80",
                    platform: "PC",
                    note: "Fondateur"
                )
            ]
        }
    }

    private func verifyHandleLive() {
        let clean = gamerHandle.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
        guard clean.count >= 3 else {
            handleCheckStatus = "Minimum 3 caractères"
            handleAvailable = false
            return
        }
        Task { @MainActor in
            let res = await vm.checkGamerHandleAvailability(clean)
            handleAvailable = res.available
            handleCheckStatus = res.available ? "@\(res.cleanHandle) est disponible ✓" : (res.error ?? "Pseudo déjà pris")
        }
    }

    private func performGameSearch() async {
        isSearchingGames = true
        catalogGames = await vm.searchMultiPlatformGames(query: gameSearchQuery, platform: gamePlatformFilter)
        isSearchingGames = false
    }

    private func saveGamerCustomization() {
        guard !isSaving else { return }
        let cleanH = gamerHandle.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
        guard cleanH.count >= 3 else {
            vm.showToast("Choisissez un @pseudo Gamer d'au moins 3 caractères")
            currentStep = 0
            return
        }
        isSaving = true
        let preset = GamerAuraPreset.resolve(auraTheme)
        Task { @MainActor in
            let (ok, err) = await vm.upsertRichGamerHubProfile(
                gamerHandle: cleanH,
                displayName: displayName.isEmpty ? vm.me.displayName : displayName,
                bannerColor: preset.primaryHex,
                bio: bioText,
                statusText: statusText,
                gamerMotto: gamerMotto,
                playstyleTag: playstyleTag,
                platforms: selectedPlatforms.isEmpty ? ["PC"] : selectedPlatforms,
                favoriteGenres: selectedGenres.isEmpty ? ["Action"] : selectedGenres,
                favoriteGamesDetailed: favoriteGames,
                auraTheme: auraTheme,
                cardStyle: cardStyle,
                gamerTitleBadge: gamerTitleBadge,
                setupSpecs: setupSpecs,
                platformTags: [:],
                claimFreeLisLife: claimFreeLisLife
            )
            isSaving = false
            if ok {
                ChatMeHaptics.success()
                saveCelebration = true
                vm.showToast("Profil Gamer personnalisé avec succès !")
                try? await Task.sleep(nanoseconds: 420_000_000)
                closeStudio()
            } else {
                vm.showToast(err ?? "Erreur lors de la sauvegarde")
            }
        }
    }
}

// MARK: - Carte Gamer Holographique Animée en Temps Réel (Réutilisable dans l'Assistant & le Profil)

public struct AnimatedHolographicGamerCardView: View {
    public let avatarUrl: String
    public let displayName: String
    public let gamerHandle: String
    public let titleBadge: String
    public let motto: String
    public let playstyle: String
    public let statusText: String
    public let auraId: String
    public let cardStyle: String
    public let level: Int
    public let xp: Int
    public let platforms: [String]
    public let favoriteGames: [ChatMeFavoriteGameItem]

    @State private var pulsePhase: Bool = false

    private var aura: GamerAuraPreset {
        GamerAuraPreset.resolve(auraId)
    }

    public init(
        avatarUrl: String,
        displayName: String,
        gamerHandle: String,
        titleBadge: String,
        motto: String,
        playstyle: String,
        statusText: String,
        auraId: String,
        cardStyle: String,
        level: Int,
        xp: Int,
        platforms: [String],
        favoriteGames: [ChatMeFavoriteGameItem]
    ) {
        self.avatarUrl = avatarUrl
        self.displayName = displayName
        self.gamerHandle = gamerHandle
        self.titleBadge = titleBadge
        self.motto = motto
        self.playstyle = playstyle
        self.statusText = statusText
        self.auraId = auraId
        self.cardStyle = cardStyle
        self.level = level
        self.xp = xp
        self.platforms = platforms
        self.favoriteGames = favoriteGames
    }

    public var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            aura.deepBgColor,
                            aura.primaryColor.opacity(cardStyle == "neon_arcade" ? 0.42 : 0.24),
                            aura.secondaryColor.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if cardStyle == "holographic" {
                LinearGradient(
                    colors: [
                        Color.clear,
                        aura.primaryColor.opacity(pulsePhase ? 0.24 : 0.06),
                        Color.white.opacity(pulsePhase ? 0.16 : 0.04),
                        Color.clear
                    ],
                    startPoint: pulsePhase ? .topLeading : .bottomTrailing,
                    endPoint: pulsePhase ? .bottomTrailing : .topLeading
                )
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 13) {
                    ZStack {
                        Circle()
                            .stroke(
                                AngularGradient(
                                    colors: [aura.primaryColor, aura.secondaryColor, aura.primaryColor],
                                    center: .center
                                ),
                                lineWidth: 3
                            )
                            .frame(width: 66, height: 66)
                            .shadow(color: aura.primaryColor.opacity(pulsePhase ? 0.75 : 0.35), radius: pulsePhase ? 12 : 5)

                        ChatMeAvatarView(name: displayName, avatarUrl: avatarUrl, colorHex: aura.primaryHex, size: 58)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(titleBadge.isEmpty ? "GAMER HUB" : titleBadge.uppercased())
                                .font(.system(size: 10, weight: .black, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(aura.primaryColor.opacity(0.25)))
                                .foregroundStyle(aura.primaryColor)

                            Text("NIV. \(max(1, level))")
                                .font(.system(size: 10, weight: .black, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.white.opacity(0.14)))
                                .foregroundStyle(.white)
                        }

                        Text(displayName)
                            .font(.system(size: 20, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text("@\(gamerHandle) · \(playstyle)")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.82))
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                if !motto.isEmpty {
                    Text("« \(motto) »")
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .italic()
                        .foregroundStyle(aura.primaryColor)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(chatMeHex: "#22C55E"))
                        .frame(width: 8, height: 8)
                    Text(statusText.isEmpty ? "En ligne sur Cenelis Games Hub" : statusText)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                        .lineLimit(1)
                    Spacer()
                    Text("\(xp) XP")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(aura.primaryColor)
                }

                if !platforms.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(platforms, id: \.self) { plat in
                                Text(plat)
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                }

                if !favoriteGames.isEmpty {
                    GamerFavoriteGamesShowcaseShelf(games: favoriteGames, accentColor: aura.primaryColor)
                }
            }
            .padding(18)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [aura.primaryColor.opacity(0.85), aura.secondaryColor.opacity(0.55)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: cardStyle == "carbon_esports" ? 2.4 : 1.6
                )
        )
        .shadow(color: aura.primaryColor.opacity(0.26), radius: 14, y: 6)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                pulsePhase = true
            }
        }
    }
}

public struct GamerFavoriteGamesShowcaseShelf: View {
    public let games: [ChatMeFavoriteGameItem]
    public let accentColor: Color

    public init(games: [ChatMeFavoriteGameItem], accentColor: Color) {
        self.games = games
        self.accentColor = accentColor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("JEUX FAVORIS (\(games.count))")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.75))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(games) { g in
                        VStack(alignment: .leading, spacing: 5) {
                            ZStack(alignment: .bottomLeading) {
                                if !g.coverUrl.isEmpty, let url = URL(string: g.coverUrl) {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFill()
                                        } else {
                                            LinearGradient(colors: [accentColor.opacity(0.45), Color.black], startPoint: .top, endPoint: .bottom)
                                        }
                                    }
                                    .frame(width: 78, height: 104)
                                    .clipped()
                                } else {
                                    ZStack {
                                        LinearGradient(colors: [accentColor.opacity(0.5), Color.black.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                        Image(systemName: "gamecontroller.fill")
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundStyle(.white)
                                    }
                                    .frame(width: 78, height: 104)
                                }

                                Text(g.platform)
                                    .font(.system(size: 9, weight: .black, design: .rounded))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Color.black.opacity(0.78)))
                                    .foregroundStyle(.white)
                                    .padding(5)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(Color.white.opacity(0.22), lineWidth: 1)
                            )

                            Text(g.title)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .frame(width: 78, alignment: .leading)

                            if !g.note.isEmpty {
                                Text(g.note)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(accentColor)
                                    .lineLimit(1)
                                    .frame(width: 78, alignment: .leading)
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Navigation par Étapes de l'Assistant

private struct GamerStudioStepHeaderBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var currentStep: Int
    let titles: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Array(titles.enumerated()), id: \.offset) { idx, label in
                    let active = (currentStep == idx)
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            currentStep = idx
                        }
                        ChatMeHaptics.light()
                    } label: {
                        HStack(spacing: 6) {
                            Text("\(idx + 1)")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .frame(width: 20, height: 20)
                                .background(Circle().fill(active ? Color.white.opacity(0.24) : ChatMePalette.subtleFill(for: colorScheme)))
                            Text(label)
                                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(active ? ChatMePalette.electricBlue : ChatMePalette.cardBackground(for: colorScheme)))
                        .foregroundStyle(active ? .white : ChatMePalette.primaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}

private struct GamerStudioBottomNavigationBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var currentStep: Int
    let maxSteps: Int
    let isSaving: Bool
    let onSave: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if currentStep > 0 {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        currentStep -= 1
                    }
                    ChatMeHaptics.light()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.left")
                        Text("Précédent")
                    }
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                }
                .buttonStyle(.plain)
            }

            if currentStep + 1 < maxSteps {
                Button {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                        currentStep += 1
                    }
                    ChatMeHaptics.light()
                } label: {
                    HStack(spacing: 6) {
                        Text("Suivant")
                        Image(systemName: "arrow.right")
                    }
                    .font(.system(size: 15.5, weight: .black, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.brandGradient))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            } else {
                Button(action: onSave) {
                    HStack(spacing: 8) {
                        if isSaving {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "sparkles")
                        }
                        Text("Valider mon Profil Gamer")
                            .font(.system(size: 15.5, weight: .black, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.brandGradient))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}

// MARK: - Routeur Plat des 5 Étapes de l'Assistant

private struct GamerStudioStepContentRouter: View {
    let currentStep: Int
    @Binding var gamerHandle: String
    @Binding var displayName: String
    @Binding var gamerTitleBadge: String
    @Binding var gamerMotto: String
    let handleCheckStatus: String
    let handleAvailable: Bool
    @Binding var auraTheme: String
    @Binding var cardStyle: String
    @Binding var setupSpecs: String
    @Binding var playstyleTag: String
    @Binding var selectedPlatforms: [String]
    @Binding var selectedGenres: [String]
    @Binding var favoriteGames: [ChatMeFavoriteGameItem]
    @Binding var gameSearchQuery: String
    @Binding var gamePlatformFilter: String
    let catalogGames: [ChatMeGameCatalogItem]
    let isSearchingGames: Bool
    @Binding var statusText: String
    @Binding var bioText: String
    @Binding var claimFreeLisLife: Bool
    let onTriggerHandleCheck: () -> Void
    let onTriggerGameSearch: () async -> Void
    let onSelectCatalogGame: (ChatMeGameCatalogItem) -> Void

    var body: some View {
        switch currentStep {
        case 0:
            GamerStepIdentityCard(
                gamerHandle: $gamerHandle,
                displayName: $displayName,
                gamerTitleBadge: $gamerTitleBadge,
                gamerMotto: $gamerMotto,
                handleCheckStatus: handleCheckStatus,
                handleAvailable: handleAvailable,
                onCheckHandle: onTriggerHandleCheck
            )
        case 1:
            GamerStepAuraAndCardStyleCard(
                auraTheme: $auraTheme,
                cardStyle: $cardStyle,
                setupSpecs: $setupSpecs
            )
        case 2:
            GamerStepPlatformsAndArchetypeCard(
                playstyleTag: $playstyleTag,
                selectedPlatforms: $selectedPlatforms,
                selectedGenres: $selectedGenres
            )
        case 3:
            GamerStepGamesDatabasePickerCard(
                favoriteGames: $favoriteGames,
                searchQuery: $gameSearchQuery,
                platformFilter: $gamePlatformFilter,
                catalogGames: catalogGames,
                isSearching: isSearchingGames,
                onSearch: onTriggerGameSearch,
                onSelectCatalogGame: onSelectCatalogGame
            )
        default:
            GamerStepStatusAndFinishCard(
                statusText: $statusText,
                bioText: $bioText,
                claimFreeLisLife: $claimFreeLisLife
            )
        }
    }
}

private struct GamerStepIdentityCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var gamerHandle: String
    @Binding var displayName: String
    @Binding var gamerTitleBadge: String
    @Binding var gamerMotto: String
    let handleCheckStatus: String
    let handleAvailable: Bool
    let onCheckHandle: () -> Void

    private let suggestedBadges = ["Légende Cenelis", "Stratège Esport", "Chasseur de Trophées", "Vétéran LisLife RP", "Tryhard Nocturne", "Créateur Gaming"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("1. Votre identité Gamer")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            VStack(alignment: .leading, spacing: 6) {
                Text("Pseudo unique @gamer")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                HStack {
                    Text("@").font(.system(size: 16, weight: .black)).foregroundStyle(ChatMePalette.electricBlue)
                    TextField("votre_pseudo", text: $gamerHandle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: gamerHandle) { _, _ in onCheckHandle() }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

                if !handleCheckStatus.isEmpty {
                    Text(handleCheckStatus)
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(handleAvailable ? ChatMePalette.onlineGreen : ChatMePalette.dangerRed)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Nom affiché sur votre carte")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Nom de joueur", text: $displayName)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Titre & Badge de joueur")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Ex: Légende Esport", text: $gamerTitleBadge)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(suggestedBadges, id: \.self) { b in
                            Button {
                                gamerTitleBadge = b
                                ChatMeHaptics.light()
                            } label: {
                                Text(b)
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(gamerTitleBadge == b ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                                    .foregroundStyle(gamerTitleBadge == b ? .white : ChatMePalette.primaryText(for: colorScheme))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Devise / Punchline")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Ex: Toujours prêt pour le clutch final", text: $gamerMotto)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
    }
}

private struct GamerStepAuraAndCardStyleCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var auraTheme: String
    @Binding var cardStyle: String
    @Binding var setupSpecs: String

    private let styles: [(id: String, label: String, icon: String)] = [
        ("holographic", "Holographique", "sparkles"),
        ("neon_arcade", "Néon Arcade", "bolt.circle.fill"),
        ("frosted_glass", "Verre Givré", "rectangle.portrait.on.rectangle.portrait.angled.fill"),
        ("carbon_esports", "Carbone Pro", "shield.checkered")
    ]

    private let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("2. Aura Néon & Finition de Carte")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(GamerAuraPreset.all) { p in
                    let sel = (auraTheme == p.id)
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.78)) {
                            auraTheme = p.id
                        }
                        ChatMeHaptics.light()
                    } label: {
                        HStack(spacing: 9) {
                            Circle()
                                .fill(LinearGradient(colors: [p.primaryColor, p.secondaryColor], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 26, height: 26)
                            Text(p.name)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .padding(11)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(ChatMePalette.subtleFill(for: colorScheme))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(sel ? p.primaryColor : Color.clear, lineWidth: 2)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Finition visuelle")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

            LazyVGrid(columns: cols, spacing: 10) {
                ForEach(styles, id: \.id) { st in
                    let active = (cardStyle == st.id)
                    Button {
                        withAnimation(.easeInOut(duration: 0.22)) { cardStyle = st.id }
                        ChatMeHaptics.light()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: st.icon)
                                .foregroundStyle(active ? .white : ChatMePalette.electricBlue)
                            Text(st.label)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(active ? .white : ChatMePalette.primaryText(for: colorScheme))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(active ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                    }
                    .buttonStyle(.plain)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Mon Setup / Périphériques (optionnel)")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Ex: RTX 4080 · DualSense Edge · OLED 240Hz", text: $setupSpecs)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
    }
}

private struct GamerStepPlatformsAndArchetypeCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var playstyleTag: String
    @Binding var selectedPlatforms: [String]
    @Binding var selectedGenres: [String]

    private let allPlatforms = ["PC", "PS5", "PS4", "Xbox Series", "Switch", "Mobile", "Mac", "VR", "Rétro", "Cross-Play"]
    private let archetypes = ["Compétitif & Stratège", "Roleplay Immersif", "Co-op entre Amis", "Explorateur Solo", "Speedrunner", "Créateur & Streamer", "Polyvalent"]
    private let allGenres = ["Action", "FPS", "Roleplay", "RPG", "Battle Royale", "MOBA", "Sport", "Course", "Survie", "Aventure", "Stratégie", "Indé"]

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Text("3. Plateformes & Style de jeu")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            Text("Vos plateformes de jeu")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 8)], spacing: 8) {
                ForEach(allPlatforms, id: \.self) { plat in
                    let on = selectedPlatforms.contains(plat)
                    Button {
                        if on { selectedPlatforms.removeAll { $0 == plat } }
                        else { selectedPlatforms.append(plat) }
                        ChatMeHaptics.light()
                    } label: {
                        Text(plat)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(on ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(on ? .white : ChatMePalette.primaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Votre style de joueur")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(archetypes, id: \.self) { arch in
                        let sel = (playstyleTag == arch)
                        Button {
                            playstyleTag = arch
                            ChatMeHaptics.light()
                        } label: {
                            Text(arch)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(sel ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                                .foregroundStyle(sel ? .white : ChatMePalette.primaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("Genres préférés")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], spacing: 8) {
                ForEach(allGenres, id: \.self) { g in
                    let on = selectedGenres.contains(g)
                    Button {
                        if on { selectedGenres.removeAll { $0 == g } }
                        else { selectedGenres.append(g) }
                        ChatMeHaptics.light()
                    } label: {
                        Text(g)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(on ? ChatMePalette.aquaMint.opacity(0.22) : ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(on ? ChatMePalette.electricBlue : ChatMePalette.primaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
    }
}

private struct GamerStepGamesDatabasePickerCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var favoriteGames: [ChatMeFavoriteGameItem]
    @Binding var searchQuery: String
    @Binding var platformFilter: String
    let catalogGames: [ChatMeGameCatalogItem]
    let isSearching: Bool
    let onSearch: () async -> Void
    let onSelectCatalogGame: (ChatMeGameCatalogItem) -> Void

    private let filterPlatforms = ["Toutes", "PS5", "Switch", "Xbox Series", "PC", "Mobile", "Mac", "Rétro"]
    private let gridCols = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("4. Base de Jeux Multi-Plateformes")
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Spacer()
                Text("\(favoriteGames.count) sélectionné(s)")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }

            if !favoriteGames.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(favoriteGames) { item in
                            HStack(spacing: 6) {
                                Text("\(item.title) (\(item.platform))")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                Button {
                                    favoriteGames.removeAll { $0.id == item.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 13))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Rechercher n'importe quel jeu (PS5, Switch, PC, Mobile…)", text: $searchQuery)
                    .submitLabel(.search)
                    .onSubmit { Task { await onSearch() } }
                if isSearching {
                    ProgressView().scaleEffect(0.8)
                } else if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                        Task { await onSearch() }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
            .onChange(of: searchQuery) { _, _ in
                Task {
                    try? await Task.sleep(nanoseconds: 320_000_000)
                    await onSearch()
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(filterPlatforms, id: \.self) { pf in
                        let sel = (platformFilter == pf)
                        Button {
                            platformFilter = pf
                            Task { await onSearch() }
                        } label: {
                            Text(pf)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(sel ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                                .foregroundStyle(sel ? .white : ChatMePalette.primaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            LazyVGrid(columns: gridCols, spacing: 12) {
                ForEach(catalogGames) { game in
                    let isAdded = favoriteGames.contains { $0.gameId == game.gameId }
                    Button {
                        onSelectCatalogGame(game)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            ZStack(alignment: .topTrailing) {
                                if !game.coverUrl.isEmpty, let url = URL(string: game.coverUrl) {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFill()
                                        } else {
                                            ChatMePalette.subtleFill(for: colorScheme)
                                        }
                                    }
                                    .frame(height: 132)
                                    .frame(maxWidth: .infinity)
                                    .clipped()
                                } else {
                                    ZStack {
                                        ChatMePalette.subtleFill(for: colorScheme)
                                        Image(systemName: "gamecontroller.fill")
                                            .font(.system(size: 24))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                    .frame(height: 132)
                                }

                                Image(systemName: isAdded ? "checkmark.circle.fill" : "plus.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(isAdded ? ChatMePalette.onlineGreen : .white)
                                    .background(Circle().fill(Color.black.opacity(0.55)))
                                    .padding(6)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                            Text(game.title)
                                .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)

                            Text(game.platforms.prefix(2).joined(separator: " · "))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
    }
}

private struct GamerFavoritePlatformPickerFullScreenView: View {
    @Environment(\.colorScheme) private var colorScheme
    let game: ChatMeGameCatalogItem
    let onCancel: () -> Void
    let onAddFavorite: (ChatMeFavoriteGameItem) -> Void

    @State private var chosenPlatform: String = "PC"
    @State private var playerNote: String = ""

    private let allChoices = ["PS5", "PS4", "Xbox Series", "Switch", "PC", "Mobile", "Mac", "VR", "Rétro", "Cross-Play"]

    var body: some View {
        ChatMeFullScreenContainer(title: "Ajouter aux favoris", onBack: onCancel) {
            ScrollView {
                VStack(spacing: 18) {
                    HStack(spacing: 14) {
                        if !game.coverUrl.isEmpty, let url = URL(string: game.coverUrl) {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    ChatMePalette.subtleFill(for: colorScheme)
                                }
                            }
                            .frame(width: 84, height: 116)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            Text(game.title)
                                .font(.system(size: 19, weight: .black, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            if !game.developer.isEmpty {
                                Text(game.developer)
                                    .font(.system(size: 13))
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            }
                            Text("Choisissez la plateforme sur laquelle vous y jouez")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        Spacer()
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Plateforme de jeu")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                            ForEach(allChoices, id: \.self) { p in
                                let sel = (chosenPlatform == p)
                                Button {
                                    chosenPlatform = p
                                    ChatMeHaptics.light()
                                } label: {
                                    Text(p)
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 11)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(sel ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme)))
                                        .foregroundStyle(sel ? .white : ChatMePalette.primaryText(for: colorScheme))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text("Rang, heures ou note perso (optionnel)")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .padding(.top, 6)

                        TextField("Ex: Diamant II · 350h · Main", text: $playerNote)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

                        Button {
                            onAddFavorite(ChatMeFavoriteGameItem(
                                gameId: game.gameId,
                                title: game.title,
                                coverUrl: game.coverUrl,
                                platform: chosenPlatform,
                                note: playerNote.trimmingCharacters(in: .whitespacesAndNewlines)
                            ))
                        } label: {
                            Label("Ajouter à mes jeux favoris", systemImage: "star.fill")
                                .font(.system(size: 15.5, weight: .black, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(ChatMePalette.brandGradient))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 8)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                }
                .padding(16)
            }
            .onAppear {
                if let first = game.platforms.first, !first.isEmpty {
                    chosenPlatform = first
                }
            }
        }
    }
}

private struct GamerStepStatusAndFinishCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var statusText: String
    @Binding var bioText: String
    @Binding var claimFreeLisLife: Bool

    private let quickStatuses = ["Dispo pour jouer ce soir 🎮", "En pleine session classée 🔥", "En ville sur LisLife RP 🚓", "Chill & Co-op vocal 🎧"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("5. Statut en direct & Bio Gamer")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            TextField("Votre statut gaming actuel", text: $statusText)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickStatuses, id: \.self) { st in
                        Button {
                            statusText = st
                            ChatMeHaptics.light()
                        } label: {
                            Text(st)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Bio Gaming")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                TextField("Présentez votre univers gaming, vos horaires ou votre équipe…", text: $bioText, axis: .vertical)
                    .lineLimit(3...5)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
            }

            Toggle(isOn: $claimFreeLisLife) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Activer ma licence gratuite LisLife RP")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    Text("Synchronise automatiquement votre accès Cenelis Games Hub")
                        .font(.system(size: 11.5))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
            }
            .tint(ChatMePalette.electricBlue)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
    }
}
