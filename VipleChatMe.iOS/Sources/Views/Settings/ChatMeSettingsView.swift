import SwiftUI
import PhotosUI

// MARK: - Onglet 5 : Profil Personnalisé, Support, Actualités `@chatme`, Confidentialité & Crédits (`ChatMeSettingsView.swift` • Swift 6)

public struct ChatMeSettingsView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedAvatarItem: PhotosPickerItem? = nil
    @State private var showingSignOutConfirm: Bool = false
    @State private var readReceipts: Bool = true
    @State private var onlineVisible: Bool = true
    @State private var locationSharing: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                List {
                    Section {
                        profileHeaderCard

                        NavigationLink {
                            CompleteProfileCustomizationView()
                                .environmentObject(vm)
                        } label: {
                            Label("Personnaliser mon profil", systemImage: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 15, weight: .semibold))
                        }

                        NavigationLink {
                            UserProfileDetailView(initialUser: vm.me)
                                .environmentObject(vm)
                        } label: {
                            Label("Aperçu de mon profil public", systemImage: "person.crop.rectangle.stack.fill")
                        }
                    }

                    if vm.isAdmin {
                        Section("Administration ChatMe") {
                            NavigationLink {
                                AdminNewsBroadcastView()
                                    .environmentObject(vm)
                            } label: {
                                Label("Diffuser une actualité (@chatme)", systemImage: "megaphone.fill")
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .fontWeight(.semibold)
                            }
                        }
                    }

                    Section("Contenus & Actualités") {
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
                    }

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
                        Text("Viple ChatMe pour iOS · v\(ChatMeDeviceIdentity.clientMarketingVersion)")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 8)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Réglages")
            .onAppear {
                readReceipts = vm.me.readReceiptsEnabled
                onlineVisible = vm.me.onlineVisible
                locationSharing = vm.me.locationSharingEnabled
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

// MARK: - Vue « Crédits » (Strictement `Viple ID` pour l'auth et `Viple Visio` pour appels/caméra)

public struct ChatMeCreditsView: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    private struct CreditEntry: Identifiable {
        let id = UUID()
        let icon: String
        let tint: Color
        let title: String
        let role: String
    }

    private let items: [CreditEntry] = [
        CreditEntry(
            icon: "swift",
            tint: Color(chatMeHex: "#F05138"),
            title: "SwiftUI",
            role: "Interface iOS native, animations fluides et gestes tactiles"
        ),
        CreditEntry(
            icon: "person.badge.shield.checkmark.fill",
            tint: ChatMePalette.electricBlue,
            title: "Viple ID",
            role: "Authentification et compte personnel unifié"
        ),
        CreditEntry(
            icon: "video.badge.waveform.fill",
            tint: ChatMePalette.aquaMint,
            title: "Viple Visio",
            role: "Appels vocaux, caméra et vidéo en direct"
        ),
        CreditEntry(
            icon: "map.fill",
            tint: Color(chatMeHex: "#22C55E"),
            title: "MapKit",
            role: "Carte interactive pour retrouver vos amis"
        ),
        CreditEntry(
            icon: "lock.shield.fill",
            tint: ChatMePalette.violetPulse,
            title: "Cenelis MailRTE",
            role: "Protection des canaux chiffrés au format .mrte"
        ),
        CreditEntry(
            icon: "books.vertical.fill",
            tint: Color(chatMeHex: "#F59E0B"),
            title: "Livria",
            role: "Catalogue de livres, listes de lecture et profil Livria Social"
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

                        Text("Conçu avec soin par les équipes Viple & Cenelis.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 12)

                    VStack(spacing: 10) {
                        ForEach(items) { item in
                            HStack(spacing: 14) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 44, height: 44)
                                    .background(
                                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                                            .fill(item.tint.opacity(0.14))
                                    )

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                    Text(item.role)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                            .padding(14)
                            .background(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                            )
                        }
                    }

                    Text("© 2026 Viple Network · Tous droits réservés")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.top, 6)
                }
                .padding(16)
            }
        }
        .navigationTitle("Crédits")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Messages Importants & Appareils Connectés

private struct StarredMessagesListView: View {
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
