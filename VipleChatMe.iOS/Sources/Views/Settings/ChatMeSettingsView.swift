import SwiftUI
import PhotosUI

// MARK: - Onglet 5 : Profil Personnalisé, Support, Actualités `@chatme`, Confidentialité & Crédits (`ChatMeSettingsView.swift` • Swift 6)

private enum ChatMeSettingsModalRoute: String, Identifiable {
    case multiAccount
    case gamerHub
    case appThemes

    var id: String { rawValue }
}

public struct ChatMeSettingsView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager
    @Environment(\.colorScheme) private var colorScheme

    public var onCloseFullScreen: (() -> Void)? = nil

    @State private var selectedAvatarItem: PhotosPickerItem? = nil
    @State private var showingSignOutConfirm: Bool = false
    @State private var showingAdminStoryComposer: Bool = false
    @State private var activeSettingsSheet: ChatMeSettingsModalRoute? = nil
    @State private var readReceipts: Bool = true
    @State private var onlineVisible: Bool = true
    @State private var locationSharing: Bool = false

    public init(onCloseFullScreen: (() -> Void)? = nil) {
        self.onCloseFullScreen = onCloseFullScreen
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                List {
                    Section {
                        profileHeaderCard

                        NavigationLink {
                            ChatMeUnifiedProfileCustomizerView()
                                .environmentObject(vm)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "pencil.and.scribble")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Personnaliser mon profil")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                    Text("Photo, bannière recadrable, Vitrine Bento & Gamer Hub")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }

                        NavigationLink {
                            UserProfileDetailView(initialUser: vm.me)
                                .environmentObject(vm)
                        } label: {
                            Label("Aperçu de mon profil public", systemImage: "person.crop.rectangle.stack.fill")
                        }

                        Button {
                            activeSettingsSheet = .appThemes
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "paintpalette.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Thèmes de l'application")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    Text("\(themeManager.activeTheme.name) · Lisibilité 100 % garantie")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        Button {
                            activeSettingsSheet = .gamerHub
                        } label: {
                            if let gaming = vm.me.gamerHub, gaming.hasProfile {
                                HStack(spacing: 10) {
                                    Image(systemName: "gamecontroller.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(ChatMePalette.aquaMint)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Profil Cenelis Games Hub · @\(gaming.gamerHandle)")
                                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        Text("Personnaliser mon profil gamer · Niveau \(gaming.level) (\(gaming.xp) XP)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.system(size: 18))
                                        .foregroundStyle(ChatMePalette.aquaMint)
                                }
                            } else {
                                HStack(spacing: 10) {
                                    Image(systemName: "gamecontroller.fill")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(ChatMePalette.violetPulse)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Créer mon profil Cenelis Games Hub")
                                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        Text("Assistant de création · Accès LisLife RP offert")
                                            .font(.system(size: 12))
                                            .foregroundStyle(ChatMePalette.violetPulse)
                                    }
                                    Spacer()
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(ChatMePalette.violetPulse)
                                }
                            }
                        }

                        Button {
                            activeSettingsSheet = .multiAccount
                        } label: {
                            HStack {
                                Label("Changer ou ajouter un compte", systemImage: "person.2.badge.gearshape.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                Spacer()
                                if vm.savedAccounts.count > 1 {
                                    Text("\(vm.savedAccounts.count) comptes")
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                    }

                    if vm.isAdminModeActive {
                        Section {
                            NavigationLink {
                                AdminReportsManagementView()
                                    .environmentObject(vm)
                            } label: {
                                HStack {
                                    Label("Gérer les signalements", systemImage: "exclamationmark.shield.fill")
                                        .foregroundStyle(ChatMePalette.dangerRed)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    let openCount = vm.adminReports.filter { $0.status == "open" }.count
                                    if openCount > 0 {
                                        Text("\(openCount)")
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(ChatMePalette.dangerRed.opacity(0.18)))
                                            .foregroundStyle(ChatMePalette.dangerRed)
                                    }
                                }
                            }

                            NavigationLink {
                                AdminLogsConsoleView()
                                    .environmentObject(vm)
                            } label: {
                                HStack {
                                    Label("Logs & journal de modération", systemImage: "doc.text.magnifyingglass")
                                        .foregroundStyle(ChatMePalette.violetPulse)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    if !vm.adminLogs.isEmpty {
                                        Text("\(vm.adminLogs.count)")
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }

                            NavigationLink {
                                AdminSupportTicketsDeskView()
                                    .environmentObject(vm)
                            } label: {
                                HStack {
                                    Label("Répondre aux tickets support", systemImage: "tray.full.fill")
                                        .foregroundStyle(ChatMePalette.aquaMint)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    let pendingTickets = vm.adminSupportTickets.filter { $0.status != "answered" }.count
                                    if pendingTickets > 0 {
                                        Text("\(pendingTickets)")
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                }
                            }

                            NavigationLink {
                                AdminNewsBroadcastView()
                                    .environmentObject(vm)
                            } label: {
                                Label("Diffuser une actualité (@chatme)", systemImage: "megaphone.fill")
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .fontWeight(.semibold)
                            }

                            Button {
                                showingAdminStoryComposer = true
                            } label: {
                                Label("Publier une Story sur Équipe ChatMe", systemImage: "camera.aperture")
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .fontWeight(.semibold)
                            }

                            Button(role: .destructive) {
                                Task { await vm.deactivateAdminMode() }
                            } label: {
                                Label("Quitter le Mode Admin (revenir sur mon compte)", systemImage: "arrow.uturn.backward.circle.fill")
                                    .fontWeight(.bold)
                            }
                        } header: {
                            Text("Administration ChatMe (@chatme)")
                        } footer: {
                            if !vm.adminActorEmail.isEmpty {
                                Text("Session administrateur ouverte par \(vm.adminActorEmail) sur le compte officiel Équipe ChatMe (@chatme).")
                            } else {
                                Text("Vous agissez actuellement avec le compte officiel Équipe ChatMe (@chatme).")
                            }
                        }
                    } else if vm.isAdmin {
                        Section {
                            Button {
                                vm.openAdminModePinBrowser()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Mode Admin")
                                            .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                        Text("Valider votre code PIN Cenelis Connect pour accéder à Équipe ChatMe")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if vm.isActivatingAdminMode {
                                        ProgressView()
                                    } else {
                                        Image(systemName: "lock.open.rotation")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                }
                                .padding(.vertical, 3)
                            }
                            .disabled(vm.isActivatingAdminMode)
                        }
                    }

                    Section("Réseau Social, Créateur & Communautés") {
                        NavigationLink {
                            ChatMeMemoriesAndWrappedSheet()
                                .environmentObject(vm)
                        } label: {
                            Label("Souvenirs & ChatMe Wrapped", systemImage: "sparkles.tv.fill")
                        }

                        NavigationLink {
                            ChatMeFriendshipPlanetSheet()
                                .environmentObject(vm)
                        } label: {
                            Label("Flammes Streaks", systemImage: "flame.fill")
                        }

                        NavigationLink {
                            ChatMeCreatorAnalyticsSheet()
                                .environmentObject(vm)
                        } label: {
                            Label("Statistiques", systemImage: "chart.bar.xaxis")
                        }

                        NavigationLink {
                            ChatMeSocialMoreToolsView()
                                .environmentObject(vm)
                        } label: {
                            HStack {
                                Label("Voir +", systemImage: "ellipsis.circle.fill")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                Spacer()
                                Text("Amis proches, Q&A, Personnalisation")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }

                    Section("Appels, Contenus & Actualités") {
                        NavigationLink {
                            CallsTabView()
                                .environmentObject(vm)
                        } label: {
                            HStack {
                                Label("Appels", systemImage: "phone.fill")
                                Spacer()
                                if vm.missedCallsCount > 0 {
                                    Text("\(vm.missedCallsCount) manqué\(vm.missedCallsCount > 1 ? "s" : "")")
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(ChatMePalette.dangerRed.opacity(0.16)))
                                        .foregroundStyle(ChatMePalette.dangerRed)
                                }
                            }
                        }

                        NavigationLink {
                            ChatMeNewsFeedView()
                                .environmentObject(vm)
                        } label: {
                            Label("Actualités Équipe ChatMe", systemImage: "newspaper.fill")
                        }

                        NavigationLink {
                            StarredMessagesListView()
                                .environmentObject(vm)
                        } label: {
                            Label("Messages importants", systemImage: "star.fill")
                        }

                        Button {
                            vm.activeChatFilter = .archived
                            vm.selectedTab = .chats
                        } label: {
                            Label("Discussions archivées (\(vm.conversations.filter(\.isArchived).count))", systemImage: "archivebox.fill")
                                .foregroundStyle(.primary)
                        }
                    }

                    Section("Confidentialité & Carte") {
                        NavigationLink {
                            ChatMeFeatureAddonsListView()
                                .environmentObject(vm)
                        } label: {
                            HStack {
                                Label("Ajouts de fonctions", systemImage: "puzzlepiece.extension.fill")
                                    .fontWeight(.semibold)
                                Spacer()
                                if vm.canUsePrivateRte {
                                    Text("PrivateRTE actif")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.18)))
                                        .foregroundStyle(ChatMePalette.onlineGreen)
                                }
                            }
                        }

                        Toggle(isOn: $readReceipts) {
                            Label("Confirmations de lecture", systemImage: "checkmark.circle.fill")
                        }
                        .onChange(of: readReceipts) { _, val in
                            guard val != vm.me.readReceiptsEnabled else { return }
                            Task { _ = await vm.updateProfile(readReceiptsEnabled: val) }
                        }

                        Toggle(isOn: $onlineVisible) {
                            Label("Afficher quand je suis en ligne", systemImage: "circle.fill")
                        }
                        .onChange(of: onlineVisible) { _, val in
                            guard val != vm.me.onlineVisible else { return }
                            Task { _ = await vm.updateProfile(onlineVisible: val) }
                        }

                        Toggle(isOn: $locationSharing) {
                            Label("Partager ma position sur la carte", systemImage: "location.fill")
                        }
                        .onChange(of: locationSharing) { _, val in
                            guard val != vm.me.locationSharingEnabled else { return }
                            Task { _ = await vm.updateProfile(locationSharingEnabled: val) }
                        }

                        Toggle(isOn: $vm.showCenelisStartupIntro) {
                            Label("Intro « Cenelis Apps » au démarrage", systemImage: "sparkles.tv.fill")
                        }
                        .tint(ChatMePalette.electricBlue)

                        NavigationLink {
                            ChatMeStorageManagerView()
                                .environmentObject(vm)
                        } label: {
                            Label("Stockage & cache local", systemImage: "internaldrive.fill")
                        }

                        NavigationLink {
                            BlockedUsersListView()
                                .environmentObject(vm)
                        } label: {
                            Label("Comptes bloqués (\(vm.blockedUsers.count))", systemImage: "hand.raised.fill")
                        }
                    }

                    Section("Aide, Compte & Crédits") {
                        NavigationLink {
                            SupportCenterView()
                                .environmentObject(vm)
                        } label: {
                            Label("Écrire au support", systemImage: "lifepreserver.fill")
                        }

                        NavigationLink {
                            ConnectedDevicesManagerView()
                                .environmentObject(vm)
                        } label: {
                            Label("Appareils connectés", systemImage: "iphone.gen3")
                        }

                        HStack {
                            Label("Compte Viple ID", systemImage: "person.badge.shield.checkmark.fill")
                            Spacer()
                            Text(vm.me.vipleMail)
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        }

                        NavigationLink {
                            ChatMeCreditsView()
                        } label: {
                            Label("Crédits", systemImage: "heart.text.square.fill")
                        }

                        NavigationLink {
                            ChatMeChangelogsView()
                        } label: {
                            HStack {
                                Label("Mises à jour", systemImage: "sparkles.rectangle.stack.fill")
                                Spacer()
                                Text("2026.12.6")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                    }

                    if !vm.isAdminModeActive {
                        Section {
                            Button(role: .destructive) {
                                showingSignOutConfirm = true
                            } label: {
                                HStack {
                                    Spacer()
                                    Label("Se déconnecter", systemImage: "rectangle.portrait.and.arrow.right")
                                        .font(.system(size: 15, weight: .bold))
                                    Spacer()
                                }
                            }
                        } footer: {
                            Text("Viple ChatMe pour iOS · 2026.12.6 (build 22)")
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 8)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Réglages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onCloseFullScreen {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(action: onCloseFullScreen) {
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
            .onAppear {
                readReceipts = vm.me.readReceiptsEnabled
                onlineVisible = vm.me.onlineVisible
                locationSharing = vm.me.locationSharingEnabled
            }
            .task(id: vm.isAdminModeActive) {
                readReceipts = vm.me.readReceiptsEnabled
                onlineVisible = vm.me.onlineVisible
                locationSharing = vm.me.locationSharingEnabled
                if vm.isAdminModeActive {
                    await vm.loadAdminConsoleOverview()
                }
            }
            .fullScreenCover(isPresented: $showingAdminStoryComposer) {
                StoryComposerSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $activeSettingsSheet) { route in
                switch route {
                case .multiAccount:
                    ChatMeFullScreenContainer(title: "Comptes Viple", onBack: { activeSettingsSheet = nil }) {
                        MultiAccountSwitcherSheet()
                    }
                    .environmentObject(vm)
                    .environmentObject(themeManager)
                case .gamerHub:
                    ChatMeGamerCustomizationStudioView(onBack: { activeSettingsSheet = nil })
                        .environmentObject(vm)
                        .environmentObject(themeManager)
                case .appThemes:
                    ChatMeAppThemeStudioFullScreenView(onBack: { activeSettingsSheet = nil })
                        .environmentObject(vm)
                        .environmentObject(themeManager)
                }
            }
            .onChange(of: selectedAvatarItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await vm.uploadNewAvatar(imageData: data)
                    }
                    selectedAvatarItem = nil
                }
            }
            .alert("Se déconnecter ?", isPresented: $showingSignOutConfirm) {
                Button("Annuler", role: .cancel) {}
                Button("Se déconnecter", role: .destructive) {
                    Task { await vm.signOut() }
                }
            } message: {
                Text("Votre session Viple ChatMe sera fermée sur cet iPhone.")
            }
        }
    }

    private var profileHeaderCard: some View {
        HStack(spacing: 14) {
            PhotosPicker(selection: $selectedAvatarItem, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    ChatMeAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        size: 68,
                        isOnline: true
                    )
                    Image(systemName: "camera.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(ChatMePalette.electricBlue)
                        .background(Circle().fill(Color.white))
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(vm.me.displayName)
                        .font(.system(size: 18, weight: .black, design: .rounded))
                    if vm.me.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
                Text("@\(vm.me.handle)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                Text(vm.me.aboutBio.isEmpty ? "Touchez Personnaliser pour compléter votre profil" : vm.me.aboutBio)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Vue de Personnalisation Complète du Profil (avec Livre Préféré via API Livria)

public struct CompleteProfileCustomizationView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String = ""
    @State private var handle: String = ""
    @State private var aboutBio: String = ""
    @State private var moodEmoji: String = "⚡"
    @State private var moodText: String = ""
    @State private var avatarColor: String = "#1A66FF"

    @State private var hobbies: String = ""
    @State private var availability: String = ""
    @State private var joinReason: String = ""
    @State private var favoriteMusic: String = ""
    @State private var favoriteBook: ChatMeLivriaBook? = nil
    @State private var removedFavoriteBook: Bool = false
    @State private var showingLivriaBookPicker: Bool = false
    @State private var isSaving: Bool = false

    private let palette = ["#1A66FF", "#00C4A7", "#7C4DFF", "#FF4D8D", "#FF8A00", "#0EA5E9", "#10B981"]

    public init() {}

    public var body: some View {
        Form {
            Section("Identité sur ChatMe") {
                TextField("Nom affiché", text: $displayName)
                HStack {
                    Text("@").foregroundStyle(.secondary)
                    TextField("pseudo", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }
                TextField("Bio courte", text: $aboutBio, axis: .vertical)
                    .lineLimit(2...4)
                HStack(spacing: 10) {
                    TextField("Emoji", text: $moodEmoji)
                        .frame(width: 44)
                    TextField("Statut actuel (ex : En week-end, Au bureau…)", text: $moodText)
                }
            }

            Section {
                TextField("Ce que vous aimez faire (sport, photo, voyages…)", text: $hobbies, axis: .vertical)
                    .lineLimit(1...3)

                TextField("Vos disponibilités (ex : Soirées et week-ends)", text: $availability)

                TextField("Pourquoi vous êtes sur ChatMe (ex : Garder le contact avec mes amis)", text: $joinReason, axis: .vertical)
                    .lineLimit(1...3)

                TextField("Votre musique ou artiste du moment", text: $favoriteMusic)
            } header: {
                Text("Mieux vous connaître (optionnel)")
            } footer: {
                Text("Ces champs sont entièrement libres : seuls ceux que vous remplissez s'afficheront sur votre profil.")
            }

            Section("Livre préféré (Livria)") {
                if let book = favoriteBook, !book.title.isEmpty {
                    HStack(spacing: 12) {
                        if let url = URL(string: book.coverUrl), !book.coverUrl.isEmpty {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Color.secondary.opacity(0.15)
                                }
                            }
                            .frame(width: 44, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title)
                                .font(.system(size: 14.5, weight: .bold))
                            Text(book.author)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button(role: .destructive) {
                            favoriteBook = nil
                            removedFavoriteBook = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button {
                    showingLivriaBookPicker = true
                } label: {
                    Label(
                        favoriteBook == nil ? "Choisir mon livre préféré sur Livria" : "Changer de livre sur Livria",
                        systemImage: "book.closed.fill"
                    )
                }
            }

            Section("Couleur par défaut") {
                HStack(spacing: 12) {
                    ForEach(palette, id: \.self) { hex in
                        Button {
                            avatarColor = hex
                        } label: {
                            Circle()
                                .fill(Color(chatMeHex: hex))
                                .frame(width: 32, height: 32)
                                .overlay(Circle().stroke(Color.primary, lineWidth: avatarColor == hex ? 2.5 : 0))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationTitle("Personnaliser mon profil")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            displayName = vm.me.displayName
            handle = vm.me.handle
            aboutBio = vm.me.aboutBio
            moodEmoji = vm.me.moodEmoji
            moodText = vm.me.moodText
            avatarColor = vm.me.avatarColor
            hobbies = vm.me.hobbies
            availability = vm.me.availability
            joinReason = vm.me.joinReason
            favoriteMusic = vm.me.favoriteMusic
            favoriteBook = vm.me.favoriteBook
            removedFavoriteBook = false
        }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    isSaving = true
                    Task {
                        let ok = await vm.updateProfile(
                            displayName: displayName,
                            handle: handle,
                            aboutBio: aboutBio,
                            moodEmoji: moodEmoji,
                            moodText: moodText,
                            avatarColor: avatarColor,
                            hobbies: hobbies,
                            availability: availability,
                            joinReason: joinReason,
                            favoriteMusic: favoriteMusic,
                            favoriteBook: favoriteBook,
                            clearFavoriteBook: removedFavoriteBook && favoriteBook == nil
                        )
                        isSaving = false
                        if ok {
                            vm.showToast("Profil enregistré")
                            dismiss()
                        }
                    }
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("Enregistrer").fontWeight(.bold)
                    }
                }
                .disabled(isSaving)
            }
        }
        .sheet(isPresented: $showingLivriaBookPicker) {
            LivriaBookPickerSheet { chosen in
                favoriteBook = chosen
                removedFavoriteBook = false
            }
            .environmentObject(vm)
        }
    }
}

private struct LivriaBookPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    var onSelectBook: (ChatMeLivriaBook) -> Void
    @State private var query: String = ""
    @State private var books: [ChatMeLivriaBook] = []
    @State private var isLoading: Bool = true

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    HStack {
                        ProgressView()
                        Text("Chargement du catalogue Livria…")
                            .font(.system(size: 13.5))
                    }
                } else if books.isEmpty {
                    Text("Aucun livre trouvé sur Livria.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(books) { book in
                        Button {
                            onSelectBook(book)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                if let url = URL(string: book.coverUrl), !book.coverUrl.isEmpty {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFill()
                                        } else {
                                            Color.secondary.opacity(0.15)
                                        }
                                    }
                                    .frame(width: 44, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(book.title)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.primary)
                                    Text(book.author)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                    if !book.genre.isEmpty {
                                        Text(book.genre)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Choisir un livre Livria")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou auteur…")
            .onChange(of: query) { _, val in
                Task {
                    isLoading = true
                    books = await vm.searchLivriaBooks(query: val)
                    isLoading = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                books = await vm.searchLivriaBooks(query: "")
                isLoading = false
            }
        }
    }
}

// MARK: - Vue « Écrire au support »

public struct SupportCenterView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    @State private var showingNewTicketSheet: Bool = false

    public init() {}

    public var body: some View {
        List {
            Section {
                Button {
                    showingNewTicketSheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.pencil.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Nouveau message au support")
                                .font(.system(size: 15.5, weight: .bold))
                            Text("Une question ou un souci ? Notre équipe vous répond directement ici.")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Mes demandes (\(vm.supportTickets.count))") {
                if vm.supportTickets.isEmpty {
                    Text("Aucune demande envoyée pour le moment.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.supportTickets) { ticket in
                        NavigationLink {
                            SupportTicketThreadView(ticket: ticket)
                                .environmentObject(vm)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(ticket.subject)
                                        .font(.system(size: 15, weight: .bold))
                                    Spacer()
                                    Text(ticket.status == "answered" ? "Répondu" : "Ouvert")
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule().fill(
                                                ticket.status == "answered"
                                                    ? ChatMePalette.onlineGreen.opacity(0.18)
                                                    : ChatMePalette.electricBlue.opacity(0.15)
                                            )
                                        )
                                        .foregroundStyle(ticket.status == "answered" ? ChatMePalette.onlineGreen : ChatMePalette.electricBlue)
                                }
                                Text(ticket.messages.last?.body ?? ticket.category)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
        }
        .navigationTitle("Écrire au support")
        .task {
            await vm.loadSupportTickets()
        }
        .sheet(isPresented: $showingNewTicketSheet) {
            NewSupportTicketSheet()
                .environmentObject(vm)
        }
    }
}

private struct NewSupportTicketSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var category: String = "Question générale"
    @State private var subject: String = ""
    @State private var message: String = ""
    @State private var isSending: Bool = false

    private let categories = ["Question générale", "Mon compte Viple ID", "Appels & Vidéo", "Notifications", "Signaler un bug"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Sujet") {
                    Picker("Catégorie", selection: $category) {
                        ForEach(categories, id: \.self) { c in
                            Text(c).tag(c)
                        }
                    }
                    TextField("Objet de votre demande", text: $subject)
                }

                Section("Votre message") {
                    TextField("Décrivez comment nous pouvons vous aider…", text: $message, axis: .vertical)
                        .lineLimit(5...10)
                }
            }
            .navigationTitle("Contacter le support")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Envoyer") {
                        isSending = true
                        Task {
                            let ok = await vm.createSupportTicket(
                                subject: subject,
                                category: category,
                                message: message
                            )
                            isSending = false
                            if ok { dismiss() }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(isSending || subject.trimmingCharacters(in: .whitespaces).isEmpty || message.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

private struct SupportTicketThreadView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let ticket: ChatMeSupportTicket

    @State private var replyText: String = ""

    private var liveTicket: ChatMeSupportTicket {
        vm.supportTickets.first(where: { $0.id == ticket.id }) ?? ticket
    }

    var body: some View {
        VStack(spacing: 0) {
            List {
                Section(liveTicket.category) {
                    ForEach(liveTicket.messages) { msg in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(msg.senderRole == "support" ? "Support ChatMe" : msg.senderName)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(msg.senderRole == "support" ? ChatMePalette.aquaMint : ChatMePalette.electricBlue)
                                Spacer()
                                Text(ChatMeDateFormatter.shortRelativeTime(from: msg.createdAtUtc))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(msg.body)
                                .font(.system(size: 14.5))
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Ajouter une réponse…", text: $replyText, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.12)))

                Button {
                    let txt = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !txt.isEmpty else { return }
                    replyText = ""
                    Task { _ = await vm.replySupportTicket(ticketId: liveTicket.id, message: txt) }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(ChatMePalette.electricBlue))
                }
                .disabled(replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)
        }
        .navigationTitle(liveTicket.subject)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Studio Admin & Fil d'Actualités « Équipe ChatMe (@chatme) »

public struct AdminNewsBroadcastView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var category: String = "Nouveauté"
    @State private var summary: String = ""
    @State private var bodyText: String = ""
    @State private var coverUrl: String = ""
    @State private var isPublishing: Bool = false

    private let categories = ["Nouveauté", "Annonce", "Mise à jour", "Événement", "Sécurité"]

    public init() {}

    public var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    ChatMeAvatarView(name: "Équipe ChatMe", colorHex: "#1A66FF", size: 44, isOnline: true)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text("Équipe ChatMe")
                                .font(.system(size: 15.5, weight: .bold))
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 12))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        Text("@chatme · Envoyé à tous les membres")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Rédiger un communiqué") {
                Picker("Rubrique", selection: $category) {
                    ForEach(categories, id: \.self) { cat in
                        Text(cat).tag(cat)
                    }
                }
                TextField("Titre de l'actualité", text: $title)
                TextField("Chapeau / résumé court", text: $summary, axis: .vertical)
                    .lineLimit(2...3)
                TextField("Contenu complet du message envoyé par @chatme…", text: $bodyText, axis: .vertical)
                    .lineLimit(5...12)
                TextField("Image d'illustration (URL optionnelle)", text: $coverUrl)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
            }

            Section {
                Button {
                    isPublishing = true
                    Task {
                        let ok = await vm.publishAdminNews(
                            title: title,
                            summary: summary,
                            body: bodyText,
                            category: category,
                            coverUrl: coverUrl
                        )
                        isPublishing = false
                        if ok { dismiss() }
                    }
                } label: {
                    HStack {
                        Spacer()
                        if isPublishing {
                            ProgressView()
                        } else {
                            Label("Publier et envoyer via @chatme", systemImage: "paperplane.fill")
                                .font(.system(size: 15.5, weight: .bold))
                        }
                        Spacer()
                    }
                }
                .disabled(isPublishing || title.trimmingCharacters(in: .whitespaces).isEmpty || bodyText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .navigationTitle("Diffuser une actualité")
        .navigationBarTitleDisplayMode(.inline)
    }
}

public struct ChatMeNewsFeedView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
        List {
            if vm.newsArticles.isEmpty {
                Text("Aucune actualité publiée pour le moment.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.newsArticles) { art in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(art.category.uppercased())
                                .font(.system(size: 10.5, weight: .black, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                .foregroundStyle(ChatMePalette.electricBlue)
                            Spacer()
                            Text(ChatMeDateFormatter.shortRelativeTime(from: art.createdAtUtc))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(art.title)
                            .font(.system(size: 17, weight: .black, design: .rounded))
                        if !art.summary.isEmpty {
                            Text(art.summary)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        Text(art.body)
                            .font(.system(size: 14.5))
                        Text("Publié par Équipe ChatMe (@chatme)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                            .padding(.top, 2)
                    }
                    .padding(.vertical, 6)
                }
            }
        }
        .navigationTitle("Actualités ChatMe")
        .task {
            await vm.loadNewsArticles()
        }
    }
}

// MARK: - Comptes Bloqués

public struct BlockedUsersListView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
        List {
            if vm.blockedUsers.isEmpty {
                Text("Vous n'avez bloqué aucun compte.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.blockedUsers) { user in
                    HStack(spacing: 12) {
                        ChatMeAvatarView(name: user.displayName, avatarUrl: user.avatarUrl, colorHex: user.avatarColor, size: 42)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(user.displayName).font(.system(size: 15, weight: .bold))
                            Text("@\(user.handle)").font(.system(size: 12.5)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Débloquer") {
                            Task { await vm.unblockUser(peerUserId: user.id) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
        .navigationTitle("Comptes bloqués")
        .task {
            await vm.reloadContacts()
        }
    }
}

// MARK: - Vue « Crédits » (Créateur pour chaque crédit + `Viple ID` + `Viple Visio` + `MailRTE` sans jargon + lien Newswire)

public struct ChatMeCreditsView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @State private var selectedInfoItem: CreditEntry? = nil

    public init() {}

    private struct CreditEntry: Identifiable {
        var id: String { title }
        let icon: String
        let tint: Color
        let title: String
        let creator: String
        let role: String
        let detailedInfo: String?
        let articleUrlString: String?
        let articleButtonTitle: String?
    }

    private static let mailRtePlainExplanation =
        "Cenelis MailRTE est la protection conçue par Cenelis SA pour garder vos messages et vos courriers strictement confidentiels. Lorsqu'elle est activée dans une discussion ou un canal, seules les personnes de l'échange peuvent lire ce que vous partagez, et vous gardez à tout moment la possibilité d'en limiter la durée de lecture ou d'en retirer l'accès instantanément."

    private static let privateRtePlainExplanation =
        "Cenelis PrivateRTE est une version encore plus privée de MailRTE réservée aux comptes autorisés : vos messages et vos courriers sont protégés directement sur vos appareils, et l'entreprise Cenelis SA ne possède aucune clé permettant de les déchiffrer. Seuls vos appareils et ceux de vos correspondants peuvent les lire."

    private static let mailRteNewswireUrl =
        "https://newswire.cenelis.com/article/cenelis-mailrte-protocole-chiffrement-temps-reel-post-quantique"

    private let items: [CreditEntry] = [
        CreditEntry(
            icon: "swift",
            tint: Color(chatMeHex: "#F05138"),
            title: "SwiftUI",
            creator: "Apple Inc.",
            role: "Interface iOS native, animations fluides et gestes tactiles",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "person.badge.shield.checkmark.fill",
            tint: ChatMePalette.electricBlue,
            title: "Viple ID",
            creator: "Cenelis SA",
            role: "Authentification et compte personnel unifié",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "video.badge.waveform.fill",
            tint: ChatMePalette.aquaMint,
            title: "Viple Visio",
            creator: "Cenelis SA",
            role: "Appels vocaux, caméra et vidéo en direct",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "map.fill",
            tint: Color(chatMeHex: "#22C55E"),
            title: "MapKit",
            creator: "Apple Inc.",
            role: "Carte interactive pour retrouver vos amis",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "lock.shield.fill",
            tint: ChatMePalette.violetPulse,
            title: "MailRTE",
            creator: "Cenelis SA",
            role: "Protection en temps réel de vos discussions et canaux privés",
            detailedInfo: mailRtePlainExplanation,
            articleUrlString: mailRteNewswireUrl,
            articleButtonTitle: "Lire l'article sur Cenelis Newswire"
        ),
        CreditEntry(
            icon: "key.fill",
            tint: Color(chatMeHex: "#10B981"),
            title: "PrivateRTE",
            creator: "Cenelis SA",
            role: "Protection confidentielle sans aucune clé détenue par Cenelis",
            detailedInfo: privateRtePlainExplanation,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "books.vertical.fill",
            tint: Color(chatMeHex: "#F59E0B"),
            title: "Livria",
            creator: "Cenelis SA",
            role: "Catalogue de livres, listes de lecture et profil Livria Social",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        ),
        CreditEntry(
            icon: "gamecontroller.fill",
            tint: ChatMePalette.aquaMint,
            title: "Cenelis Games Hub",
            creator: "Cenelis SA",
            role: "Profil joueur, progression et univers LisLife",
            detailedInfo: nil,
            articleUrlString: nil,
            articleButtonTitle: nil
        )
    ]

    public var body: some View {
        ZStack {
            ChatMePalette.screenBackground(for: colorScheme)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 10) {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(ChatMePalette.brandGradient)
                            .frame(width: 72, height: 72)
                            .overlay(
                                Image(systemName: "bubble.left.and.bubble.right.fill")
                                    .font(.system(size: 31, weight: .bold))
                                    .foregroundStyle(.white)
                            )
                            .shadow(color: ChatMePalette.electricBlue.opacity(0.35), radius: 14, y: 6)

                        Text("Viple ChatMe")
                            .font(.system(size: 24, weight: .black, design: .rounded))

                        Text("Créé par Cenelis SA")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ChatMePalette.electricBlue)

                        Text("Technologies et services intégrés à l'application.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 12)

                    VStack(spacing: 12) {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 11) {
                                HStack(alignment: .top, spacing: 14) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 19, weight: .bold))
                                        .foregroundStyle(item.tint)
                                        .frame(width: 44, height: 44)
                                        .background(
                                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                                .fill(item.tint.opacity(0.14))
                                        )

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 7) {
                                            Text(item.title)
                                                .font(.system(size: 16, weight: .bold, design: .rounded))

                                            Text(item.creator)
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Capsule().fill(item.tint.opacity(0.14)))
                                                .foregroundStyle(item.tint)
                                        }

                                        Text("Créateur : \(item.creator)")
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.secondary)

                                        Text(item.role)
                                            .font(.system(size: 13))
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    if item.detailedInfo != nil {
                                        Button {
                                            selectedInfoItem = item
                                        } label: {
                                            Image(systemName: "info.circle.fill")
                                                .font(.system(size: 20))
                                                .foregroundStyle(item.tint)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Informations sur \(item.title)")
                                    }
                                }

                                if let info = item.detailedInfo {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text(info)
                                            .font(.system(size: 13))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                            .fixedSize(horizontal: false, vertical: true)

                                        if let urlStr = item.articleUrlString,
                                           let url = URL(string: urlStr),
                                           let btnLabel = item.articleButtonTitle {
                                            Button {
                                                openURL(url)
                                            } label: {
                                                HStack(spacing: 6) {
                                                    Image(systemName: "newspaper.fill")
                                                        .font(.system(size: 12.5, weight: .bold))
                                                    Text(btnLabel)
                                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                                    Spacer()
                                                    Image(systemName: "arrow.up.right")
                                                        .font(.system(size: 11.5, weight: .bold))
                                                }
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 9)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                        .fill(item.tint.opacity(0.14))
                                                )
                                                .foregroundStyle(item.tint)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(12)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(ChatMePalette.subtleFill(for: colorScheme))
                                    )
                                }
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                            )
                        }
                    }

                    Text("© 2026 Cenelis SA · Viple Network")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)
                }
                .padding(16)
            }
        }
        .navigationTitle("Crédits")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selectedInfoItem) { infoItem in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            Image(systemName: infoItem.icon)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(infoItem.tint)
                                .frame(width: 52, height: 52)
                                .background(
                                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .fill(infoItem.tint.opacity(0.15))
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                Text(infoItem.title)
                                    .font(.system(size: 20, weight: .black, design: .rounded))
                                Text("Créé par \(infoItem.creator)")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(infoItem.tint)
                            }
                        }

                        if let detail = infoItem.detailedInfo {
                            Text(detail)
                                .font(.system(size: 15))
                                .lineSpacing(4)
                        }

                        if let urlStr = infoItem.articleUrlString, let url = URL(string: urlStr) {
                            Link(destination: url) {
                                Label("Lire l'article complet sur Cenelis Newswire", systemImage: "safari.fill")
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 13)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(ChatMePalette.brandGradient)
                                    )
                                    .foregroundStyle(.white)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(20)
                }
                .navigationTitle("À propos de \(infoItem.title)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fermer") {
                            selectedInfoItem = nil
                        }
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

// MARK: - Messages Importants & Appareils Connectés

internal struct StarredMessagesListView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    var body: some View {
        List {
            if vm.starredMessages.isEmpty {
                Text("Aucun message marqué d'une étoile.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.starredMessages) { msg in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(msg.senderName)
                                .font(.system(size: 13.5, weight: .bold))
                            Spacer()
                            Text(ChatMeDateFormatter.shortRelativeTime(from: msg.createdAtUtc))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(msg.body.isEmpty ? "Média important" : msg.body)
                            .font(.system(size: 15))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Messages importants")
        .task {
            await vm.loadStarredMessages()
        }
    }
}

private struct ConnectedDevicesManagerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    var body: some View {
        List {
            ForEach(vm.connectedDevices) { dev in
                HStack(spacing: 12) {
                    Image(systemName: "iphone")
                        .font(.system(size: 24))
                        .foregroundStyle(ChatMePalette.electricBlue)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(dev.deviceName)
                                .font(.system(size: 15, weight: .bold))
                            if dev.isCurrentDevice {
                                Text("Cet iPhone")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.2)))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                            }
                        }
                        Text("\(dev.osVersion) · v\(dev.appVersion)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if !dev.isCurrentDevice {
                        Button("Déconnecter", role: .destructive) {
                            Task { await vm.revokeDevice(dev.deviceId) }
                        }
                        .font(.system(size: 12.5, weight: .bold))
                    }
                }
            }
        }
        .navigationTitle("Appareils connectés")
        .task {
            await vm.loadConnectedDevices()
        }
    }
}

// MARK: - Vues d'Administration Mode Admin (`@chatme` : Signalements, Logs & Tickets Support)

public struct AdminReportsManagementView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @State private var filterStatus: String = "open"

    public init() {}

    private var filteredReports: [ChatMeAdminReportItem] {
        if filterStatus == "all" { return vm.adminReports }
        if filterStatus == "open" { return vm.adminReports.filter { $0.status == "open" } }
        return vm.adminReports.filter { $0.status != "open" }
    }

    public var body: some View {
        List {
            Section {
                Picker("Filtre", selection: $filterStatus) {
                    Text("À traiter (\(vm.adminReports.filter { $0.status == "open" }.count))").tag("open")
                    Text("Traités").tag("resolved")
                    Text("Tous (\(vm.adminReports.count))").tag("all")
                }
                .pickerStyle(.segmented)
            }

            if filteredReports.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .font(.system(size: 34))
                            .foregroundStyle(ChatMePalette.onlineGreen)
                        Text(filterStatus == "open" ? "Aucun signalement en attente" : "Aucun signalement dans cette catégorie")
                            .font(.system(size: 15, weight: .bold))
                        Text("Les signalements envoyés par les utilisateurs apparaissent ici en temps réel.")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                }
            } else {
                ForEach(filteredReports) { rep in
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(rep.category.uppercased())
                                    .font(.system(size: 11, weight: .black, design: .rounded))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule().fill(
                                            rep.status == "open"
                                                ? ChatMePalette.dangerRed.opacity(0.16)
                                                : ChatMePalette.onlineGreen.opacity(0.16)
                                        )
                                    )
                                    .foregroundStyle(rep.status == "open" ? ChatMePalette.dangerRed : ChatMePalette.onlineGreen)

                                Spacer()

                                Text(ChatMeDateFormatter.shortRelativeTime(from: rep.createdAtUtc))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            if let target = rep.reportedUser {
                                HStack(spacing: 10) {
                                    ChatMeAvatarView(
                                        name: target.displayName,
                                        avatarUrl: target.avatarUrl,
                                        colorHex: target.avatarColor,
                                        size: 36
                                    )
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("Compte signalé : \(target.displayName)")
                                            .font(.system(size: 14.5, weight: .bold))
                                        Text("@\(target.handle) · \(target.vipleMail)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }

                            if let reporter = rep.reporter {
                                Text("Signalé par \(reporter.displayName) (@\(reporter.handle))")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }

                            if !rep.details.isEmpty {
                                Text(rep.details)
                                    .font(.system(size: 14))
                            }

                            if !rep.messagePreview.isEmpty {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Contenu du message signalé")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.secondary)
                                    Text(rep.messagePreview)
                                        .font(.system(size: 13.5))
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.1)))
                            }

                            if rep.status == "open" {
                                HStack(spacing: 10) {
                                    Button {
                                        Task { await vm.resolveAdminReport(reportId: rep.id, status: "reviewed", deleteMessage: false) }
                                    } label: {
                                        Label("Traiter", systemImage: "checkmark.circle.fill")
                                            .font(.system(size: 12.5, weight: .bold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ChatMePalette.electricBlue)

                                    if rep.messageId != nil {
                                        Button(role: .destructive) {
                                            Task { await vm.resolveAdminReport(reportId: rep.id, status: "action_taken", deleteMessage: true) }
                                        } label: {
                                            Label("Suppr. message", systemImage: "trash.fill")
                                                .font(.system(size: 12.5, weight: .bold))
                                        }
                                        .buttonStyle(.bordered)
                                    }

                                    Button {
                                        Task { await vm.resolveAdminReport(reportId: rep.id, status: "dismissed", deleteMessage: false) }
                                    } label: {
                                        Text("Classer")
                                            .font(.system(size: 12.5, weight: .semibold))
                                    }
                                    .buttonStyle(.bordered)
                                }
                                .padding(.top, 4)
                            } else {
                                Text("Statut : \(rep.status == "dismissed" ? "Classé sans suite" : "Traité par la modération")")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Signalements")
        .refreshable {
            await vm.loadAdminConsoleOverview()
        }
        .task {
            await vm.loadAdminConsoleOverview()
        }
    }
}

public struct AdminLogsConsoleView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @State private var searchQuery: String = ""

    public init() {}

    private var filteredLogs: [ChatMeAdminLogItem] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return vm.adminLogs }
        return vm.adminLogs.filter {
            $0.action.lowercased().contains(q) ||
            $0.actorEmail.lowercased().contains(q) ||
            $0.actorName.lowercased().contains(q) ||
            $0.targetLabel.lowercased().contains(q) ||
            $0.details.lowercased().contains(q)
        }
    }

    public var body: some View {
        List {
            if filteredLogs.isEmpty {
                Text("Aucune entrée de log pour le moment.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(filteredLogs) { log in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(log.action)
                                .font(.system(size: 12, weight: .black, design: .monospaced))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(ChatMePalette.violetPulse.opacity(0.16)))
                                .foregroundStyle(ChatMePalette.violetPulse)
                            Spacer()
                            Text(ChatMeDateFormatter.shortRelativeTime(from: log.createdAtUtc))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        if !log.targetLabel.isEmpty {
                            Text(log.targetLabel)
                                .font(.system(size: 14, weight: .bold))
                        }

                        if !log.details.isEmpty {
                            Text(log.details)
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                        }

                        Text("Par \(log.actorName.isEmpty ? log.actorEmail : "\(log.actorName) (\(log.actorEmail))")")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Logs Admin")
        .searchable(text: $searchQuery, prompt: "Filtrer par action, admin ou cible…")
        .refreshable {
            await vm.loadAdminConsoleOverview()
        }
        .task {
            await vm.loadAdminConsoleOverview()
        }
    }
}

public struct AdminSupportTicketsDeskView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
        List {
            if vm.adminSupportTickets.isEmpty {
                Text("Aucun ticket support enregistré.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.adminSupportTickets) { ticket in
                    NavigationLink {
                        AdminSupportTicketReplyView(ticket: ticket)
                            .environmentObject(vm)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(ticket.subject)
                                    .font(.system(size: 15, weight: .bold))
                                Spacer()
                                Text(ticket.status == "answered" ? "Répondu" : "À répondre")
                                    .font(.system(size: 11, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(
                                        Capsule().fill(
                                            ticket.status == "answered"
                                                ? ChatMePalette.onlineGreen.opacity(0.18)
                                                : ChatMePalette.dangerRed.opacity(0.16)
                                        )
                                    )
                                    .foregroundStyle(ticket.status == "answered" ? ChatMePalette.onlineGreen : ChatMePalette.dangerRed)
                            }

                            if let u = ticket.user {
                                Text("\(u.displayName) (@\(u.handle)) · \(ticket.category)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }

                            if let last = ticket.messages.last {
                                Text(last.body)
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .navigationTitle("Tickets Support")
        .refreshable {
            await vm.loadAdminConsoleOverview()
        }
        .task {
            await vm.loadAdminConsoleOverview()
        }
    }
}

private struct AdminSupportTicketReplyView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let ticket: ChatMeAdminTicketItem
    @State private var replyBody: String = ""
    @State private var isSending: Bool = false

    private var liveTicket: ChatMeAdminTicketItem {
        vm.adminSupportTickets.first(where: { $0.id == ticket.id }) ?? ticket
    }

    var body: some View {
        VStack(spacing: 0) {
            List {
                if let u = liveTicket.user {
                    Section("Utilisateur") {
                        HStack(spacing: 10) {
                            ChatMeAvatarView(name: u.displayName, avatarUrl: u.avatarUrl, colorHex: u.avatarColor, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(u.displayName).font(.system(size: 14.5, weight: .bold))
                                Text("@\(u.handle) · \(u.vipleMail)").font(.system(size: 12)).foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section(liveTicket.category) {
                    ForEach(liveTicket.messages) { msg in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(msg.senderRole == "support" ? "Équipe ChatMe (@chatme)" : msg.senderName)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(msg.senderRole == "support" ? ChatMePalette.aquaMint : ChatMePalette.electricBlue)
                                Spacer()
                                Text(ChatMeDateFormatter.shortRelativeTime(from: msg.createdAtUtc))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Text(msg.body)
                                .font(.system(size: 14.5))
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            HStack(spacing: 10) {
                TextField("Répondre en tant qu'Équipe ChatMe…", text: $replyBody, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.secondary.opacity(0.12)))

                Button {
                    let text = replyBody.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }
                    isSending = true
                    Task {
                        let ok = await vm.replyAdminSupportTicket(ticketId: liveTicket.id, body: text)
                        isSending = false
                        if ok { replyBody = "" }
                    }
                } label: {
                    if isSending {
                        ProgressView()
                            .frame(width: 38, height: 38)
                    } else {
                        Image(systemName: "paperplane.fill")
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(Circle().fill(ChatMePalette.electricBlue))
                    }
                }
                .disabled(isSending || replyBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)
        }
        .navigationTitle(liveTicket.subject)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Ajouts de fonctions -> PrivateRTE (« Demander l'accès » via Assistance Viple & « C'est quoi PrivateRTE »)

public struct ChatMeFeatureAddonsListView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
        List {
            Section {
                NavigationLink {
                    ChatMeOtpAddonDetailView()
                        .environmentObject(vm)
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(ChatMePalette.electricBlue.opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: "key.radiowaves.forward.fill")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Codes de vérification (OTP)")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                let isOtpOn = vm.otpRoutingDecision == "enabled"
                                Text(isOtpOn ? "Activé" : "Désactivé")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            isOtpOn
                                                ? ChatMePalette.onlineGreen.opacity(0.18)
                                                : Color.secondary.opacity(0.15)
                                        )
                                    )
                                    .foregroundStyle(isOtpOn ? ChatMePalette.onlineGreen : .secondary)
                            }
                            Text("Réception en .mrte chiffré dans ChatMe, logo BIMI, suppression à 10 min & restauration mail")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                NavigationLink {
                    ChatMeNewswireAddonDetailView()
                        .environmentObject(vm)
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(chatMeHex: "#145346").opacity(0.18))
                                .frame(width: 44, height: 44)
                            Image(systemName: "building.columns.fill")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(Color(chatMeHex: "#145346"))
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Cenelis Newswire")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                Text("Officiel")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            Text("Canal officiel regroupant toutes les actualités Cenelis reçues par mail")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                NavigationLink {
                    ChatMeDeliveryAddonDetailView()
                        .environmentObject(vm)
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(ChatMePalette.starAmber.opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: "shippingbox.and.arrow.backward.fill")
                                .font(.system(size: 19, weight: .bold))
                                .foregroundStyle(ChatMePalette.starAmber)
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("Suivis de colis Viple Delivery")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                if !vm.deliverySubscriptions.isEmpty {
                                    Text("\(vm.deliverySubscriptions.count) suivi(s)")
                                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.18)))
                                        .foregroundStyle(ChatMePalette.starAmber)
                                }
                            }
                            Text("Conversation officielle en lecture seule qui prévient dès qu'un colis bouge")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                NavigationLink {
                    ChatMePrivateRteAddonDetailView()
                        .environmentObject(vm)
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(chatMeHex: "#10B981").opacity(0.16))
                                .frame(width: 44, height: 44)
                            Image(systemName: "key.shield.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Color(chatMeHex: "#10B981"))
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("PrivateRTE")
                                    .font(.system(size: 16, weight: .black, design: .rounded))
                                Text(vm.canUsePrivateRte ? "Activé" : "Sur demande")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        Capsule().fill(
                                            vm.canUsePrivateRte
                                                ? ChatMePalette.onlineGreen.opacity(0.18)
                                                : ChatMePalette.electricBlue.opacity(0.15)
                                        )
                                    )
                                    .foregroundStyle(vm.canUsePrivateRte ? ChatMePalette.onlineGreen : ChatMePalette.electricBlue)
                            }
                            Text("Chiffrement post-quantique sans aucune clé détenue par Cenelis")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                Text("Fonctions complémentaires disponibles")
            } footer: {
                Text("Sélectionnez une fonction pour découvrir son fonctionnement ou demander son activation sur votre compte Viple ID.")
            }
        }
        .navigationTitle("Ajouts de fonctions")
    }
}

public struct ChatMePrivateRteAddonDetailView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(chatMeHex: "#10B981").opacity(0.16))
                            .frame(width: 50, height: 50)
                        Image(systemName: "lock.laptopcomputer")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Color(chatMeHex: "#10B981"))
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Cenelis PrivateRTE")
                            .font(.system(size: 17, weight: .black, design: .rounded))
                        Text(vm.canUsePrivateRte ? "Accès actif sur votre compte Viple ID" : "Disponible sur validation Assistance Viple")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(vm.canUsePrivateRte ? ChatMePalette.onlineGreen : .secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Options PrivateRTE") {
                NavigationLink {
                    ChatMePrivateRteRequestFormView()
                        .environmentObject(vm)
                } label: {
                    Label("Demander l'accès", systemImage: "envelope.badge.shield.half.filled.fill")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }

                NavigationLink {
                    ChatMePrivateRteExplainerView()
                } label: {
                    Label("C'est quoi PrivateRTE", systemImage: "questionmark.circle.fill")
                        .font(.system(size: 15.5, weight: .semibold))
                }
            }
        }
        .navigationTitle("PrivateRTE")
        .navigationBarTitleDisplayMode(.inline)
    }
}

public struct ChatMePrivateRteRequestFormView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @State private var usageType: String = "Échanges personnels confidentiels"
    @State private var contactEmail: String = ""
    @State private var details: String = ""
    @State private var isSubmitting: Bool = false
    @State private var createdTicketRef: String? = nil
    @State private var errorMessage: String? = nil

    private let usageOptions = [
        "Échanges personnels confidentiels",
        "Activité professionnelle / Direction",
        "Journalisme, juridique ou médical",
        "Équipe ou projet sensible"
    ]

    public init() {}

    public var body: some View {
        Form {
            if vm.canUsePrivateRte {
                Section {
                    Label("PrivateRTE est déjà activé sur votre compte (\(vm.me.vipleMail)). Vous pouvez tout de même soumettre une demande complémentaire.", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(ChatMePalette.onlineGreen)
                }
            }

            if let ref = createdTicketRef {
                Section("Demande enregistrée") {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(ChatMePalette.onlineGreen)
                            Text("Ticket Assistance Viple créé")
                                .font(.system(size: 16, weight: .black, design: .rounded))
                        }
                        Text("Référence : \(ref)")
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text("Votre demande a été transmise à Assistance Viple. Vous serez notifié dès que l'accès PrivateRTE sera activé sur votre compte Viple Mail et ChatMe.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            } else {
                Section("Votre compte Viple ID") {
                    HStack {
                        Text("Titulaire")
                        Spacer()
                        Text(vm.me.displayName).foregroundStyle(.secondary)
                    }
                    TextField("E-mail de contact", text: $contactEmail)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }

                Section("Votre demande") {
                    Picker("Cadre d'utilisation", selection: $usageType) {
                        ForEach(usageOptions, id: \.self) { opt in
                            Text(opt).tag(opt)
                        }
                    }
                    TextField("Expliquez pourquoi vous souhaitez activer PrivateRTE…", text: $details, axis: .vertical)
                        .lineLimit(4...9)
                }

                if let err = errorMessage {
                    Section {
                        Text(err)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ChatMePalette.dangerRed)
                    }
                }

                Section {
                    Button {
                        errorMessage = nil
                        isSubmitting = true
                        Task {
                            let res = await vm.requestPrivateRteAccessTicket(
                                usageType: usageType,
                                details: details,
                                contactEmail: contactEmail
                            )
                            isSubmitting = false
                            if res.ok {
                                createdTicketRef = res.reference.isEmpty ? "Enregistré" : res.reference
                            } else {
                                errorMessage = res.error ?? "Une erreur est survenue."
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isSubmitting {
                                ProgressView()
                            } else {
                                Label("Envoyer la demande à Assistance Viple", systemImage: "paperplane.fill")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSubmitting || details.trimmingCharacters(in: .whitespacesAndNewlines).count < 5)
                } footer: {
                    Text("Ce formulaire ouvre automatiquement un ticket officiel dans Assistance Viple (assistance.viplenetwork.com) rattaché à votre compte.")
                }
            }
        }
        .navigationTitle("Demander l'accès")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if contactEmail.isEmpty {
                contactEmail = vm.me.vipleMail.isEmpty ? vm.me.email : vm.me.vipleMail
            }
        }
    }
}

public struct ChatMePrivateRteExplainerView: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: "key.shield.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(Color(chatMeHex: "#10B981"))
                        Text("Qu'est-ce que Cenelis PrivateRTE ?")
                            .font(.system(size: 19, weight: .black, design: .rounded))
                    }
                    Text("Cenelis PrivateRTE est le niveau de confidentialité le plus élevé conçu par Cenelis SA pour Viple ChatMe et Viple Mail. Vos messages, courriers et pièces jointes sont chiffrés directement sur votre appareil avant leur envoi avec une encapsulation hybride post-quantique (P-256 + ML-KEM-768) et un renouvellement asymétrique continu des clés.")
                        .font(.system(size: 14.5))
                        .lineSpacing(4)
                    Text("Contrairement à une messagerie classique, Cenelis SA ne détient strictement aucune clé de recouvrement (absence totale de bloc envelope_recovery) : seuls vos appareils enregistrés et ceux de vos destinataires peuvent déchiffrer le contenu.")
                        .font(.system(size: 14.5, weight: .medium))
                        .lineSpacing(4)
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                VStack(alignment: .leading, spacing: 12) {
                    Text("Différences entre MailRTE et PrivateRTE")
                        .font(.system(size: 17, weight: .black, design: .rounded))

                    comparisonRow(
                        title: "1. Détention des clés de déchiffrement",
                        mailRte: "Protection temps réel gérée avec séquestre de continuité Cenelis (HSM / quorum d'administrateurs audité).",
                        privateRte: "Zéro connaissance serveur (Zero-Knowledge) : clés privées uniquement sur les appareils des participants."
                    )

                    comparisonRow(
                        title: "2. Continuité en cas de perte de tous vos appareils",
                        mailRte: "Récupération possible de vos archives protégées après authentification forte.",
                        privateRte: "Aucune récupération possible par Cenelis si tous vos appareils autorisés sont perdus."
                    )

                    comparisonRow(
                        title: "3. Protection post-quantique & anti-rétrogradation",
                        mailRte: "X25519 + ML-KEM-768, Double Ratchet, durée de vie contrôlée (TTL) et révocation serveur instantanée.",
                        privateRte: "P-256 + ML-KEM-768 par appareil, Double Ratchet asymétrique auto-réparateur, profil signé anti-downgrade rejetant tout bloc de recouvrement."
                    )

                    comparisonRow(
                        title: "4. Conditions d'activation",
                        mailRte: "Disponible nativement pour tous les utilisateurs Viple Mail et Viple ChatMe.",
                        privateRte: "Activé sur demande vérifiée via Assistance Viple."
                    )
                }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))
            }
            .padding(16)
        }
        .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
        .navigationTitle("C'est quoi PrivateRTE")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func comparisonRow(title: String, mailRte: String, privateRte: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Text("MailRTE")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(ChatMePalette.violetPulse.opacity(0.16)))
                        .foregroundStyle(ChatMePalette.violetPulse)
                    Text(mailRte)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                HStack(alignment: .top, spacing: 8) {
                    Text("PrivateRTE")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color(chatMeHex: "#10B981").opacity(0.16)))
                        .foregroundStyle(Color(chatMeHex: "#10B981"))
                    Text(privateRte)
                        .font(.system(size: 13))
                }
            }
        }
        .padding(.vertical, 4)
    }
}
