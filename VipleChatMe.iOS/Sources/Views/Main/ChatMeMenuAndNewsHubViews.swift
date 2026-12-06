import SwiftUI
#if canImport(SafariServices)
import SafariServices
#endif

// MARK: - Onglet « Menu » Plein Écran + Fil d'Actualité Multi-Sites + Thèmes Globaux (`ChatMeMenuAndNewsHubViews.swift` • Swift 6)

public enum ChatMeMenuFullScreenRoute: String, Identifiable {
    case settings
    case externalNewsFeed
    case appThemesStudio
    case gamerStudio
    case unifiedProfile
    case newswireServiceInfo
    case callsHistory
    case deliveryServiceInfo
    case starredMessages
    case memoriesWrapped
    case flameStreaks
    case creatorStats

    public var id: String { rawValue }
}

/// Conteneur Plein Écran universel avec bouton « Retour » garanti tout en haut à gauche (jamais en mode fenêtre modale).
public struct ChatMeFullScreenContainer<Content: View>: View {
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let onBack: () -> Void
    @ViewBuilder let content: () -> Content

    public init(title: String, onBack: @escaping () -> Void, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.onBack = onBack
        self.content = content
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()
                content()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onBack) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                            Text("Retour")
                                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
        }
        .preferredColorScheme(themeManager.preferredColorScheme)
        .tint(ChatMePalette.electricBlue)
    }
}

public struct ChatMeMenuHubView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeFullScreenRoute: ChatMeMenuFullScreenRoute? = nil
    @State private var headlinePreview: [ChatMeExternalNewsArticle] = []
    @State private var subscribedSourcesCount: Int = 6
    @State private var isOpeningNewswireChannel: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        MenuProfileAndGamerBannerCard(
                            onOpenProfile: { activeFullScreenRoute = .unifiedProfile },
                            onOpenGamerStudio: { activeFullScreenRoute = .gamerStudio }
                        )

                        MenuFeaturedNewsFeedHeroCard(
                            headlines: headlinePreview,
                            subscribedCount: subscribedSourcesCount,
                            onOpenNewsFeed: { activeFullScreenRoute = .externalNewsFeed }
                        )

                        MenuOfficialNewswireAndThemesSection(
                            isOpeningNewswire: isOpeningNewswireChannel,
                            onOpenNewswireChannel: openOfficialNewswireInChats,
                            onOpenNewswireDetails: { activeFullScreenRoute = .newswireServiceInfo },
                            onOpenThemesStudio: { activeFullScreenRoute = .appThemesStudio }
                        )

                        MenuShortcutsGridSection(
                            missedCalls: vm.missedCallsCount,
                            deliveryCount: vm.deliverySubscriptions.count,
                            onSelectRoute: { route in activeFullScreenRoute = route }
                        )
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("Menu")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        ChatMeHaptics.light()
                        activeFullScreenRoute = .settings
                    } label: {
                        ZStack {
                            Circle()
                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                                .frame(width: 38, height: 38)
                                .shadow(color: Color.black.opacity(0.08), radius: 5, y: 2)
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }
                    .accessibilityLabel("Réglages")
                }
            }
            .task {
                if let res = await vm.loadExternalNewsHub(mode: "subscriptions") {
                    headlinePreview = Array((res.articles ?? []).prefix(3))
                    subscribedSourcesCount = res.subscribedCount ?? (res.sources?.filter(\.isSubscribed).count ?? 6)
                }
            }
            .fullScreenCover(item: $activeFullScreenRoute) { route in
                MenuFullScreenDestinationRouter(
                    route: route,
                    onClose: { activeFullScreenRoute = nil },
                    onNavigateToConversation: { convId in
                        activeFullScreenRoute = nil
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                            vm.requestOpenConversation(convId, forceRefresh: true)
                        }
                    }
                )
                .environmentObject(vm)
                .environmentObject(themeManager)
            }
        }
    }

    private func openOfficialNewswireInChats() {
        guard !isOpeningNewswireChannel else { return }
        isOpeningNewswireChannel = true
        ChatMeHaptics.light()
        Task { @MainActor in
            let convId = await vm.openCenelisNewswireServiceConversation()
            isOpeningNewswireChannel = false
            if let convId {
                vm.requestOpenConversation(convId, forceRefresh: true)
            }
        }
    }
}

private struct MenuFullScreenDestinationRouter: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatMeMenuFullScreenRoute
    let onClose: () -> Void
    let onNavigateToConversation: (Int) -> Void

    var body: some View {
        switch route {
        case .settings:
            ChatMeSettingsView(onCloseFullScreen: onClose)
        case .externalNewsFeed:
            ChatMeExternalNewsHubFullScreenView(onBack: onClose)
        case .appThemesStudio:
            ChatMeAppThemeStudioFullScreenView(onBack: onClose)
        case .gamerStudio:
            ChatMeGamerCustomizationStudioView(onBack: onClose)
        case .unifiedProfile:
            ChatMeFullScreenContainer(title: "Personnaliser mon profil", onBack: onClose) {
                ChatMeUnifiedProfileCustomizerView()
            }
        case .newswireServiceInfo:
            ChatMeFullScreenContainer(title: "Cenelis Newswire", onBack: onClose) {
                ChatMeNewswireAddonDetailView(onOpenInChats: onNavigateToConversation)
            }
        case .callsHistory:
            ChatMeFullScreenContainer(title: "Appels", onBack: onClose) {
                CallsTabView()
            }
        case .deliveryServiceInfo:
            ChatMeFullScreenContainer(title: "Viple Delivery", onBack: onClose) {
                ChatMeDeliveryAddonDetailView()
            }
        case .starredMessages:
            ChatMeFullScreenContainer(title: "Messages favoris", onBack: onClose) {
                StarredMessagesListView()
            }
        case .memoriesWrapped:
            ChatMeFullScreenContainer(title: "Souvenirs & Wrapped", onBack: onClose) {
                ChatMeMemoriesAndWrappedView()
            }
        case .flameStreaks:
            ChatMeFullScreenContainer(title: "Flammes Streaks", onBack: onClose) {
                ChatMeStreaksDashboardView()
            }
        case .creatorStats:
            ChatMeFullScreenContainer(title: "Statistiques", onBack: onClose) {
                ChatMeCreatorAnalyticsView()
            }
        }
    }
}

// MARK: - Sous-cartes de l'onglet Menu

private struct MenuProfileAndGamerBannerCard: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let onOpenProfile: () -> Void
    let onOpenGamerStudio: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Button(action: onOpenProfile) {
                HStack(spacing: 13) {
                    ChatMeFramedAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        frameId: vm.me.avatarFrame,
                        size: 56,
                        isOnline: true
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(vm.me.displayName)
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            if vm.me.isVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                        Text("@\(vm.me.handle) · Toucher pour personnaliser mon profil")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
            }
            .buttonStyle(.plain)

            Divider().opacity(0.35)

            Button(action: onOpenGamerStudio) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(LinearGradient(colors: [Color(chatMeHex: "#7C4DFF"), ChatMePalette.electricBlue], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 38, height: 38)
                        Image(systemName: "gamecontroller.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(vm.me.gamerHub?.hasProfile == true
                             ? "Assistant Studio Gamer · @\(vm.me.gamerHub?.gamerHandle ?? "")"
                             : "Assistant de Personnalisation Gamer")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Text("Aura néon, style de carte & jeux favoris multi-plateformes")
                            .font(.system(size: 11.5))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    Spacer()

                    Text("Studio")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }
}

private struct MenuFeaturedNewsFeedHeroCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let headlines: [ChatMeExternalNewsArticle]
    let subscribedCount: Int
    let onOpenNewsFeed: () -> Void

    var body: some View {
        Button(action: onOpenNewsFeed) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(ChatMePalette.brandGradient)
                            .frame(width: 44, height: 44)
                        Image(systemName: "newspaper.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Fil d'actualité")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            Text("\(subscribedCount) sites suivis")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        Text("Suivez vos médias favoris et lisez les articles en plein écran")
                            .font(.system(size: 12.5))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }

                if !headlines.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(headlines) { item in
                            HStack(spacing: 8) {
                                Text(item.sourceIconEmoji)
                                    .font(.system(size: 13))
                                Text(item.sourceName)
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Color(chatMeHex: item.sourceAccentHex))
                                Text("·")
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                Text(item.title)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(11)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(ChatMePalette.subtleFill(for: colorScheme))
                    )
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .stroke(ChatMePalette.electricBlue.opacity(0.22), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

private struct MenuOfficialNewswireAndThemesSection: View {
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    let isOpeningNewswire: Bool
    let onOpenNewswireChannel: () -> Void
    let onOpenNewswireDetails: () -> Void
    let onOpenThemesStudio: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(Color(chatMeHex: "#145346"))
                        .frame(width: 44, height: 44)
                    Image(systemName: "building.columns.fill")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("Cenelis Newswire")
                            .font(.system(size: 16, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text("Service")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }
                    Text("Toutes les actualités envoyées par mail réunies dans le canal ChatMe")
                        .font(.system(size: 12))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineLimit(2)
                }

                Spacer(minLength: 4)

                Button(action: onOpenNewswireChannel) {
                    if isOpeningNewswire {
                        ProgressView().tint(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color(chatMeHex: "#145346")))
                    } else {
                        Text("Canal")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color(chatMeHex: "#145346")))
                            .foregroundStyle(.white)
                    }
                }
                .buttonStyle(.plain)

                Button(action: onOpenNewswireDetails) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
                .buttonStyle(.plain)
            }
            .padding(15)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
            )

            Button(action: onOpenThemesStudio) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(LinearGradient(
                                colors: [themeManager.activeTheme.accentColor, themeManager.activeTheme.secondaryColor],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 44, height: 44)
                        Image(systemName: "paintpalette.fill")
                            .font(.system(size: 19, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Thèmes de l'application")
                                .font(.system(size: 16, weight: .black, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            Text(themeManager.activeTheme.name)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        Text("Stylisez toute l'application avec une lisibilité garantie à 100 %")
                            .font(.system(size: 12))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
                .padding(15)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )
            }
            .buttonStyle(.plain)
        }
    }
}

private struct MenuShortcutsGridSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let missedCalls: Int
    let deliveryCount: Int
    let onSelectRoute: (ChatMeMenuFullScreenRoute) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Raccourcis & Services")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                .padding(.horizontal, 4)

            LazyVGrid(columns: columns, spacing: 12) {
                MenuShortcutTile(
                    icon: "phone.fill",
                    title: "Appels",
                    subtitle: missedCalls > 0 ? "\(missedCalls) manqué(s)" : "Journal & Audio HD",
                    tint: ChatMePalette.onlineGreen,
                    badgeCount: missedCalls
                ) {
                    onSelectRoute(.callsHistory)
                }

                MenuShortcutTile(
                    icon: "shippingbox.fill",
                    title: "Viple Delivery",
                    subtitle: deliveryCount > 0 ? "\(deliveryCount) colis suivi(s)" : "Suivi de colis",
                    tint: ChatMePalette.starAmber,
                    badgeCount: 0
                ) {
                    onSelectRoute(.deliveryServiceInfo)
                }

                MenuShortcutTile(
                    icon: "star.fill",
                    title: "Messages favoris",
                    subtitle: "Messages gardés",
                    tint: Color(chatMeHex: "#F59E0B"),
                    badgeCount: 0
                ) {
                    onSelectRoute(.starredMessages)
                }

                MenuShortcutTile(
                    icon: "sparkles.rectangle.stack.fill",
                    title: "Souvenirs",
                    subtitle: "ChatMe Wrapped",
                    tint: Color(chatMeHex: "#EC4899"),
                    badgeCount: 0
                ) {
                    onSelectRoute(.memoriesWrapped)
                }

                MenuShortcutTile(
                    icon: "flame.fill",
                    title: "Flammes Streaks",
                    subtitle: "Séries quotidiennes",
                    tint: Color(chatMeHex: "#F97316"),
                    badgeCount: 0
                ) {
                    onSelectRoute(.flameStreaks)
                }

                MenuShortcutTile(
                    icon: "chart.bar.xaxis",
                    title: "Statistiques",
                    subtitle: "Activité & Audience",
                    tint: ChatMePalette.electricBlue,
                    badgeCount: 0
                ) {
                    onSelectRoute(.creatorStats)
                }
            }
        }
    }
}

private struct MenuShortcutTile: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    let badgeCount: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(tint.opacity(0.16))
                            .frame(width: 38, height: 38)
                        Image(systemName: icon)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(tint)
                    }
                    Spacer()
                    if badgeCount > 0 {
                        Text("\(badgeCount)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ChatMePalette.dangerRed))
                    }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineLimit(1)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Vue Détail Service Officiel « Cenelis Newswire »

public struct ChatMeNewswireAddonDetailView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    public var onOpenInChats: ((Int) -> Void)? = nil
    @State private var isSyncing: Bool = false

    public init(onOpenInChats: ((Int) -> Void)? = nil) {
        self.onOpenInChats = onOpenInChats
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color(chatMeHex: "#145346"))
                            .frame(width: 76, height: 76)
                        Image(systemName: "building.columns.fill")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundStyle(.white)
                    }

                    HStack(spacing: 6) {
                        Text("Cenelis Newswire")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Image(systemName: "checkmark.seal.fill")
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }

                    Text("Service officiel intégré à Viple ChatMe (sur le modèle de Viple Delivery). Toutes les actualités, découvertes d'applications et communiqués envoyés par e-mail par Cenelis Newswire sont automatiquement livrés dans ce canal dédié.")
                        .font(.system(size: 14))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .padding(.horizontal, 12)

                    Button {
                        guard !isSyncing else { return }
                        isSyncing = true
                        Task { @MainActor in
                            let cid = await vm.openCenelisNewswireServiceConversation()
                            isSyncing = false
                            if let cid {
                                if let onOpenInChats {
                                    onOpenInChats(cid)
                                } else {
                                    vm.requestOpenConversation(cid, forceRefresh: true)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if isSyncing {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "bubble.left.and.text.bubble.right.fill")
                            }
                            Text("Ouvrir le canal Cenelis Newswire")
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(chatMeHex: "#145346")))
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 6)
                }
                .padding(20)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                VStack(alignment: .leading, spacing: 12) {
                    Text("Ce que contient le canal Cenelis Newswire")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    NewswireFeatureBulletRow(icon: "envelope.open.fill", title: "Toutes les éditions reçues par e-mail", detail: "Retrouvez automatiquement chaque lettre d'actualité et découverte écosystème envoyée sur Viple Mail.")
                    NewswireFeatureBulletRow(icon: "newspaper.fill", title: "Articles officiels newswire.cenelis.com", detail: "Dès qu'un communiqué officiel est publié, il arrive en temps réel dans votre canal ChatMe.")
                    NewswireFeatureBulletRow(icon: "book.fill", title: "Sélections & nouveautés Livria", detail: "Alertes de parutions et coups de cœur littéraires synchronisés avec votre boîte mail.")
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
            }
            .padding(16)
        }
    }
}

private struct NewswireFeatureBulletRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(ChatMePalette.electricBlue)
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
            }
        }
    }
}

// MARK: - Studio Plein Écran des Thèmes Globaux de l'Application (100 % Lisibles)

public struct ChatMeAppThemeStudioFullScreenView: View {
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    let onBack: () -> Void

    public init(onBack: @escaping () -> Void) {
        self.onBack = onBack
    }

    public var body: some View {
        ChatMeFullScreenContainer(title: "Thèmes de l'application", onBack: onBack) {
            ScrollView {
                VStack(spacing: 18) {
                    AppThemeLiveReadabilityPreviewCard()

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Choisissez votre style (lisibilité 100 % garantie)")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .padding(.horizontal, 4)

                        ForEach(ChatMeGlobalAppTheme.catalog) { item in
                            AppThemeOptionRowCard(
                                theme: item,
                                isSelected: themeManager.activeTheme.id == item.id
                            ) {
                                ChatMeHaptics.medium()
                                themeManager.selectTheme(item.id)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }
}

private struct AppThemeLiveReadabilityPreviewCard: View {
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Aperçu en direct · \(themeManager.activeTheme.name)", systemImage: themeManager.activeTheme.icon)
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Spacer()
                Text("Contraste \(themeManager.activeTheme.contrastBadge)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.16)))
                    .foregroundStyle(ChatMePalette.onlineGreen)
            }

            HStack {
                Text("Salut ! Est-ce que ce thème reste bien net et lisible partout ? 👀")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(ChatMePalette.incomingBubble(for: colorScheme))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(ChatMePalette.incomingBubbleStroke(for: colorScheme), lineWidth: 1)
                            )
                    )
                Spacer(minLength: 36)
            }

            HStack {
                Spacer(minLength: 36)
                Text("Oui à 100 % ! Contrastes calibrés sur toutes les vues ✨")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(ChatMePalette.brandGradient)
                    )
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(ChatMePalette.electricBlue.opacity(0.24), lineWidth: 1)
                )
        )
    }
}

private struct AppThemeOptionRowCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let theme: ChatMeGlobalAppTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color(chatMeHex: theme.polarity == .light ? "#FFFFFF" : theme.cardHex))
                        .frame(width: 54, height: 54)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color(chatMeHex: theme.accentHex), lineWidth: 2)
                        )
                    Circle()
                        .fill(LinearGradient(
                            colors: [Color(chatMeHex: theme.accentHex), Color(chatMeHex: theme.secondaryHex)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 28, height: 28)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(theme.name)
                            .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Text(theme.contrastBadge)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }
                    Text(theme.subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineLimit(2)
                }

                Spacer()

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(isSelected ? ChatMePalette.electricBlue : ChatMePalette.secondaryText(for: colorScheme).opacity(0.5))
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(isSelected ? ChatMePalette.electricBlue : Color.clear, lineWidth: 2)
                    )
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Fil d'Actualité Multi-Sites Plein Écran (Abonnements Médias + Lecteur d'Article)

private enum ExternalNewsSubPage: Identifiable {
    case manageSources
    case articleReader(ChatMeExternalNewsArticle)

    var id: String {
        switch self {
        case .manageSources: return "sources"
        case .articleReader(let a): return "art_\(a.id)"
        }
    }
}

public struct ChatMeExternalNewsHubFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    let onBack: () -> Void

    @State private var feedMode: String = "subscriptions" // subscriptions | discover | bookmarks
    @State private var selectedCategory: String = "Tout"
    @State private var selectedSourceId: String = ""
    @State private var searchText: String = ""
    @State private var categories: [String] = ["Tout", "Officiel Cenelis", "Actualités", "Tech & IA", "Gaming", "Sciences", "Économie", "Sport"]
    @State private var sources: [ChatMeExternalNewsSource] = []
    @State private var articles: [ChatMeExternalNewsArticle] = []
    @State private var isLoading: Bool = true
    @State private var activeSubPage: ExternalNewsSubPage? = nil

    public init(onBack: @escaping () -> Void) {
        self.onBack = onBack
    }

    private var subscribedSources: [ChatMeExternalNewsSource] {
        sources.filter(\.isSubscribed)
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    ExternalNewsTopControlsBar(
                        feedMode: $feedMode,
                        selectedCategory: $selectedCategory,
                        selectedSourceId: $selectedSourceId,
                        categories: categories,
                        subscribedSources: subscribedSources,
                        onOpenManageSources: { activeSubPage = .manageSources }
                    )

                    if isLoading && articles.isEmpty {
                        Spacer()
                        ProgressView("Chargement des articles…")
                            .tint(ChatMePalette.electricBlue)
                        Spacer()
                    } else if articles.isEmpty {
                        Spacer()
                        VStack(spacing: 12) {
                            Image(systemName: "newspaper")
                                .font(.system(size: 42))
                                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            Text(feedMode == "bookmarks" ? "Aucun article enregistré" : "Aucun article trouvé")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            Button {
                                activeSubPage = .manageSources
                            } label: {
                                Text("Gérer mes sites d'actualités suivis")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(ChatMePalette.electricBlue))
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 14) {
                                ForEach(articles) { article in
                                    ExternalNewsArticleRowCard(
                                        article: article,
                                        onTapRead: {
                                            ChatMeHaptics.light()
                                            activeSubPage = .articleReader(article)
                                        },
                                        onToggleBookmark: {
                                            Task {
                                                if let saved = await vm.toggleExternalNewsBookmark(articleId: article.id),
                                                   let idx = articles.firstIndex(where: { $0.id == article.id }) {
                                                    articles[idx].isBookmarked = saved
                                                }
                                            }
                                        },
                                        onToggleSourceFollow: {
                                            Task {
                                                if let res = await vm.toggleNewsSourceSubscription(sourceId: article.sourceId),
                                                   let updatedSources = res.sources {
                                                    sources = updatedSources
                                                    await reloadArticles()
                                                }
                                            }
                                        }
                                    )
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                        }
                        .refreshable {
                            if let fresh = await vm.refreshExternalNewsHubLive() {
                                applyFeedResponse(fresh)
                            } else {
                                await reloadArticles()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Fil d'actualité")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Rechercher un sujet ou un média…")
            .onSubmit(of: .search) {
                Task { await reloadArticles() }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onBack) {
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
                    Button {
                        ChatMeHaptics.light()
                        activeSubPage = .manageSources
                    } label: {
                        Label("Sites", systemImage: "plus.rectangle.on.folder.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
            .task(id: "\(feedMode)|\(selectedCategory)|\(selectedSourceId)") {
                await reloadArticles()
            }
            .onChange(of: searchText) { _, newVal in
                if newVal.isEmpty {
                    Task { await reloadArticles() }
                }
            }
            .fullScreenCover(item: $activeSubPage) { page in
                switch page {
                case .manageSources:
                    ExternalNewsSourcesDirectoryFullScreenView(
                        sources: $sources,
                        onBack: {
                            activeSubPage = nil
                            Task { await reloadArticles() }
                        }
                    )
                    .environmentObject(vm)
                    .environmentObject(themeManager)
                case .articleReader(let art):
                    ExternalNewsArticleReaderFullScreenView(
                        initialArticle: art,
                        onBack: { activeSubPage = nil }
                    )
                    .environmentObject(vm)
                    .environmentObject(themeManager)
                }
            }
        }
        .preferredColorScheme(themeManager.preferredColorScheme)
        .tint(ChatMePalette.electricBlue)
    }

    private func reloadArticles() async {
        isLoading = true
        if let res = await vm.loadExternalNewsHub(
            mode: feedMode,
            category: selectedCategory,
            sourceId: selectedSourceId.isEmpty ? nil : selectedSourceId,
            search: searchText
        ) {
            applyFeedResponse(res)
        }
        isLoading = false
    }

    private func applyFeedResponse(_ res: ChatMeNewsHubFeedResponse) {
        if let cats = res.categories, !cats.isEmpty { categories = cats }
        if let srcs = res.sources { sources = srcs }
        if let arts = res.articles { articles = arts }
    }
}

private struct ExternalNewsTopControlsBar: View {
    @Environment(\.colorScheme) private var colorScheme
    @Binding var feedMode: String
    @Binding var selectedCategory: String
    @Binding var selectedSourceId: String
    let categories: [String]
    let subscribedSources: [ChatMeExternalNewsSource]
    let onOpenManageSources: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                NewsModeTabPill(label: "Abonnements", icon: "checkmark.circle.fill", active: feedMode == "subscriptions") {
                    feedMode = "subscriptions"
                }
                NewsModeTabPill(label: "Découvrir", icon: "globe.europe.africa.fill", active: feedMode == "discover") {
                    feedMode = "discover"
                    selectedSourceId = ""
                }
                NewsModeTabPill(label: "Enregistrés", icon: "bookmark.fill", active: feedMode == "bookmarks") {
                    feedMode = "bookmarks"
                    selectedSourceId = ""
                }
            }
            .padding(.horizontal, 16)

            if feedMode == "subscriptions" && !subscribedSources.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button {
                            selectedSourceId = ""
                        } label: {
                            Text("Tous mes sites (\(subscribedSources.count))")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(selectedSourceId.isEmpty ? ChatMePalette.electricBlue : ChatMePalette.cardBackground(for: colorScheme)))
                                .foregroundStyle(selectedSourceId.isEmpty ? .white : ChatMePalette.primaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)

                        ForEach(subscribedSources) { src in
                            let active = (selectedSourceId == src.id)
                            Button {
                                selectedSourceId = active ? "" : src.id
                            } label: {
                                HStack(spacing: 5) {
                                    Text(src.iconEmoji).font(.system(size: 12))
                                    Text(src.name)
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(active ? Color(chatMeHex: src.accentHex) : ChatMePalette.cardBackground(for: colorScheme)))
                                .foregroundStyle(active ? .white : ChatMePalette.primaryText(for: colorScheme))
                            }
                            .buttonStyle(.plain)
                        }

                        Button(action: onOpenManageSources) {
                            Label("S'abonner +", systemImage: "plus")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(categories, id: \.self) { cat in
                        let isSel = (selectedCategory == cat)
                        Button {
                            selectedCategory = cat
                        } label: {
                            Text(cat)
                                .font(.system(size: 12, weight: isSel ? .heavy : .semibold, design: .rounded))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(isSel ? ChatMePalette.electricBlue.opacity(0.18) : ChatMePalette.subtleFill(for: colorScheme)))
                                .foregroundStyle(isSel ? ChatMePalette.electricBlue : ChatMePalette.secondaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.vertical, 10)
    }
}

private struct NewsModeTabPill: View {
    @Environment(\.colorScheme) private var colorScheme
    let label: String
    let icon: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(label).font(.system(size: 12.5, weight: .heavy, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(active ? ChatMePalette.electricBlue : ChatMePalette.cardBackground(for: colorScheme)))
            .foregroundStyle(active ? .white : ChatMePalette.primaryText(for: colorScheme))
        }
        .buttonStyle(.plain)
    }
}

private struct ExternalNewsArticleRowCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let article: ChatMeExternalNewsArticle
    let onTapRead: () -> Void
    let onToggleBookmark: () -> Void
    let onToggleSourceFollow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Text(article.sourceIconEmoji)
                    .font(.system(size: 15))
                Text(article.sourceName)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(Color(chatMeHex: article.sourceAccentHex))
                if article.isOfficialSource {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                Text("· \(ChatMeDateFormatter.shortRelative(from: article.publishedAtUtc))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

                Spacer()

                if !article.isSourceSubscribed {
                    Button(action: onToggleSourceFollow) {
                        Text("+ Suivre")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .buttonStyle(.plain)
                }
            }

            Button(action: onTapRead) {
                VStack(alignment: .leading, spacing: 10) {
                    if !article.imageUrl.isEmpty, !article.imageUrl.hasSuffix("favicon.png"), let imgURL = URL(string: article.imageUrl) {
                        AsyncImage(url: imgURL) { phase in
                            if case .success(let img) = phase {
                                img.resizable()
                                    .scaledToFill()
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 175)
                                    .clipped()
                            } else {
                                ChatMePalette.subtleFill(for: colorScheme)
                                    .frame(height: 120)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }

                    Text(article.title)
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .multilineTextAlignment(.leading)

                    if !article.summary.isEmpty {
                        Text(article.summary)
                            .font(.system(size: 13.5))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                }
            }
            .buttonStyle(.plain)

            HStack {
                Text("\(article.category) · \(article.readMinutes) min de lecture")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))

                Spacer()

                Button(action: onToggleBookmark) {
                    Image(systemName: article.isBookmarked ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(article.isBookmarked ? ChatMePalette.starAmber : ChatMePalette.secondaryText(for: colorScheme))
                        .padding(6)
                }
                .buttonStyle(.plain)

                Button(action: onTapRead) {
                    HStack(spacing: 4) {
                        Text("Lire")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.14)))
                    .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }
}

// MARK: - Catalogue d'Abonnements aux Sites d'Actualités + Ajout de Site Personnalisé

private struct ExternalNewsSourcesDirectoryFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @Binding var sources: [ChatMeExternalNewsSource]
    let onBack: () -> Void

    @State private var customSiteUrl: String = ""
    @State private var customSiteName: String = ""
    @State private var isAddingCustom: Bool = false

    var body: some View {
        ChatMeFullScreenContainer(title: "Sites d'actualités", onBack: onBack) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Ajouter un site d'actualités ou flux RSS")
                            .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                        TextField("Ex: korben.info ou https://site.fr/rss", text: $customSiteUrl)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

                        HStack(spacing: 10) {
                            TextField("Nom affiché (optionnel)", text: $customSiteName)
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))

                            Button {
                                guard !customSiteUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !isAddingCustom else { return }
                                isAddingCustom = true
                                Task { @MainActor in
                                    let res = await vm.addCustomNewsSiteSource(url: customSiteUrl, name: customSiteName, category: "Actualités")
                                    isAddingCustom = false
                                    if let res, res.ok {
                                        if let updated = res.sources { sources = updated }
                                        customSiteUrl = ""
                                        customSiteName = ""
                                        vm.showToast("Site ajouté à vos abonnements !")
                                    } else {
                                        vm.showToast(res?.error ?? "Flux introuvable sur ce site")
                                    }
                                }
                            } label: {
                                if isAddingCustom {
                                    ProgressView().tint(.white)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 12)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ChatMePalette.electricBlue))
                                } else {
                                    Text("S'abonner")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 12)
                                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ChatMePalette.electricBlue))
                                        .foregroundStyle(.white)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    Text("Catalogue des médias (\(sources.filter(\.isSubscribed).count) suivis)")
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .padding(.horizontal, 4)

                    ForEach(sources) { src in
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color(chatMeHex: src.accentHex).opacity(0.16))
                                    .frame(width: 44, height: 44)
                                Text(src.iconEmoji)
                                    .font(.system(size: 20))
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 5) {
                                    Text(src.name)
                                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    if src.isOfficial {
                                        Image(systemName: "checkmark.seal.fill")
                                            .font(.system(size: 12))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                    Text(src.category)
                                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                }
                                Text(src.description)
                                    .font(.system(size: 12))
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                    .lineLimit(2)
                            }

                            Spacer()

                            Button {
                                ChatMeHaptics.light()
                                Task {
                                    if let res = await vm.toggleNewsSourceSubscription(sourceId: src.id),
                                       let updated = res.sources {
                                        sources = updated
                                    }
                                }
                            } label: {
                                Text(src.isSubscribed ? "Abonné ✓" : "S'abonner")
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 8)
                                    .background(
                                        Capsule().fill(src.isSubscribed ? ChatMePalette.subtleFill(for: colorScheme) : ChatMePalette.electricBlue)
                                    )
                                    .foregroundStyle(src.isSubscribed ? ChatMePalette.primaryText(for: colorScheme) : .white)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                    }
                }
                .padding(16)
            }
        }
    }
}

// MARK: - Lecteur d'Article Natif Plein Écran + Option Page Originale & Partage Discussion

private struct ExternalNewsArticleReaderFullScreenView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    let initialArticle: ChatMeExternalNewsArticle
    let onBack: () -> Void

    @State private var fullArticle: ChatMeExternalNewsArticle? = nil
    @State private var isLoadingReader: Bool = true
    @State private var readerFontSize: CGFloat = 17
    @State private var showingFullWebSafari: Bool = false
    @State private var showingShareConversationPicker: Bool = false

    private var article: ChatMeExternalNewsArticle {
        fullArticle ?? initialArticle
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 8) {
                            Text(article.sourceIconEmoji)
                                .font(.system(size: 18))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(article.sourceName)
                                    .font(.system(size: 14, weight: .black, design: .rounded))
                                    .foregroundStyle(Color(chatMeHex: article.sourceAccentHex))
                                Text("\(article.category) · \(ChatMeDateFormatter.shortRelative(from: article.publishedAtUtc)) · \(article.readMinutes) min")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            }
                            Spacer()
                            HStack(spacing: 6) {
                                Button { readerFontSize = max(14, readerFontSize - 1.5) } label: {
                                    Text("A-").font(.system(size: 13, weight: .bold)).padding(7).background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))
                                }
                                .buttonStyle(.plain)
                                Button { readerFontSize = min(23, readerFontSize + 1.5) } label: {
                                    Text("A+").font(.system(size: 13, weight: .bold)).padding(7).background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Text(article.title)
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                        if !article.author.isEmpty {
                            Text("Par \(article.author)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        }

                        if !article.imageUrl.isEmpty, !article.imageUrl.hasSuffix("favicon.png"), let imgURL = URL(string: article.imageUrl) {
                            AsyncImage(url: imgURL) { phase in
                                if case .success(let img) = phase {
                                    img.resizable()
                                        .scaledToFill()
                                        .frame(maxWidth: .infinity)
                                        .frame(maxHeight: 240)
                                        .clipped()
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }

                        if isLoadingReader && article.paragraphs.isEmpty {
                            HStack(spacing: 10) {
                                ProgressView().tint(ChatMePalette.electricBlue)
                                Text("Extraction du texte complet de l'article…")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            }
                            .padding(.vertical, 8)
                        }

                        let bodyParagraphs = article.paragraphs.isEmpty
                            ? (article.summary.isEmpty ? [] : [article.summary])
                            : article.paragraphs

                        ForEach(Array(bodyParagraphs.enumerated()), id: \.offset) { _, para in
                            Text(para)
                                .font(.system(size: readerFontSize))
                                .lineSpacing(5)
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Divider().padding(.vertical, 6)

                        HStack(spacing: 12) {
                            if URL(string: article.articleUrl) != nil {
                                Button {
                                    showingFullWebSafari = true
                                } label: {
                                    Label("Lire sur \(article.sourceName)", systemImage: "safari.fill")
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 13)
                                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.electricBlue))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                showingShareConversationPicker = true
                            } label: {
                                Label("Envoyer", systemImage: "paperplane.fill")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 13)
                                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(article.sourceName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: onBack) {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .bold))
                            Text("Retour")
                                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
            .task {
                if let loaded = await vm.fetchNewsArticleFullReader(articleId: initialArticle.id) {
                    fullArticle = loaded
                }
                isLoadingReader = false
            }
            #if canImport(SafariServices)
            .fullScreenCover(isPresented: $showingFullWebSafari) {
                if let webURL = URL(string: article.articleUrl) {
                    NewsReaderSafariViewRepresentable(url: webURL)
                        .ignoresSafeArea()
                }
            }
            #endif
            .fullScreenCover(isPresented: $showingShareConversationPicker) {
                ChatMeFullScreenContainer(title: "Envoyer dans une discussion", onBack: { showingShareConversationPicker = false }) {
                    List(vm.conversations.filter { !$0.isReadOnly }) { conv in
                        Button {
                            Task {
                                _ = await vm.shareExternalNewsArticle(articleId: article.id, toConversationId: conv.id)
                                showingShareConversationPicker = false
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ChatMeAvatarView(name: conv.title, avatarUrl: conv.avatarUrl, colorHex: conv.avatarColor, size: 40)
                                Text(conv.title)
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                Spacer()
                                Image(systemName: "paperplane.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
        }
        .preferredColorScheme(themeManager.preferredColorScheme)
        .tint(ChatMePalette.electricBlue)
    }
}

#if canImport(SafariServices)
private struct NewsReaderSafariViewRepresentable: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let cfg = SFSafariViewController.Configuration()
        cfg.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: url, configuration: cfg)
        vc.dismissButtonStyle = .done
        return vc
    }
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}
#endif
