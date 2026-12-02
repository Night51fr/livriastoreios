import SwiftUI

// MARK: - Onglet 4 : Contacts, Demandes d'Amis & Recherche Viple ID (`ContactsDirectoryView.swift` • Swift 6)

public struct ContactsDirectoryView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchQuery: String = ""
    @State private var showingAddFriendsCompose: Bool = false

    public init() {}

    private var filteredFriends: [ChatMeUser] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return vm.contacts }
        return vm.contacts.filter {
            $0.displayName.lowercased().contains(q) ||
            $0.handle.lowercased().contains(q) ||
            $0.vipleMail.lowercased().contains(q)
        }
    }

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                List {
                    Section {
                        myIdentityShareCard
                    }

                    if !vm.incomingRequests.isEmpty {
                        Section("Invitations reçues (\(vm.incomingRequests.count))") {
                            ForEach(vm.incomingRequests) { req in
                                HStack(spacing: 12) {
                                    NavigationLink {
                                        UserProfileDetailView(initialUser: req)
                                            .environmentObject(vm)
                                    } label: {
                                        HStack(spacing: 12) {
                                            ChatMeAvatarView(
                                                name: req.displayName,
                                                avatarUrl: req.avatarUrl,
                                                colorHex: req.avatarColor,
                                                size: 44
                                            )
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(req.displayName)
                                                    .font(.system(size: 15, weight: .bold))
                                                Text("@\(req.handle)")
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }

                                    Spacer()

                                    Button("Accepter") {
                                        Task { await vm.respondFriendRequest(peerUserId: req.id, accept: true) }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ChatMePalette.electricBlue)

                                    Button("Refuser") {
                                        Task { await vm.respondFriendRequest(peerUserId: req.id, accept: false) }
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    if !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                        Section("Comptes Viple trouvés") {
                            if vm.isSearchingDirectory {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("Recherche en cours…")
                                        .font(.system(size: 13.5))
                                }
                            } else if vm.directoryResults.isEmpty {
                                Text("Aucun compte trouvé pour « \(searchQuery) ».")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(vm.directoryResults) { user in
                                    directoryUserRow(user)
                                }
                            }
                        }
                    }

                    Section("Mes amis (\(filteredFriends.count))") {
                        ForEach(filteredFriends) { contact in
                            friendRow(contact)
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await vm.reloadContacts()
                }
            }
            .navigationTitle("Contacts")
            .searchable(text: $searchQuery, prompt: "Rechercher un ami ou un compte Viple")
            .onChange(of: searchQuery) { _, val in
                Task { await vm.searchDirectory(query: val) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddFriendsCompose = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
            }
            .sheet(isPresented: $showingAddFriendsCompose) {
                AddFriendsComposeSheet()
                    .environmentObject(vm)
            }
        }
    }

    private var myIdentityShareCard: some View {
        NavigationLink {
            UserProfileDetailView(initialUser: vm.me)
                .environmentObject(vm)
        } label: {
            HStack(spacing: 13) {
                ChatMeAvatarView(
                    name: vm.me.displayName,
                    avatarUrl: vm.me.avatarUrl,
                    colorHex: vm.me.avatarColor,
                    size: 52,
                    isOnline: true
                )
                VStack(alignment: .leading, spacing: 3) {
                    Text(vm.me.displayName)
                        .font(.system(size: 16, weight: .bold))
                    Text("@\(vm.me.handle) · Voir mon profil")
                        .font(.system(size: 12.5))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                Spacer()
                ShareLink(item: "Retrouve-moi sur Viple ChatMe : @\(vm.me.handle) (\(vm.me.vipleMail))") {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                        .padding(8)
                        .background(Circle().fill(ChatMePalette.electricBlue.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
        }
    }

    private func directoryUserRow(_ user: ChatMeUser) -> some View {
        HStack(spacing: 12) {
            NavigationLink {
                UserProfileDetailView(initialUser: user)
                    .environmentObject(vm)
            } label: {
                HStack(spacing: 12) {
                    ChatMeAvatarView(
                        name: user.displayName,
                        avatarUrl: user.avatarUrl,
                        colorHex: user.avatarColor,
                        size: 46,
                        isOnline: user.isOnline
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(user.displayName)
                                .font(.system(size: 15, weight: .semibold))
                            if user.isVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                        HStack(spacing: 5) {
                            Text("@\(user.handle)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Text(user.usesChatMe ? "Utilise ChatMe" : "Compte Viple")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(
                                    Capsule().fill(
                                        user.usesChatMe
                                            ? ChatMePalette.onlineGreen.opacity(0.16)
                                            : Color.secondary.opacity(0.12)
                                    )
                                )
                                .foregroundStyle(user.usesChatMe ? ChatMePalette.onlineGreen : .secondary)
                        }
                    }
                }
            }

            Spacer()

            if user.relationshipStatus == "accepted" {
                Button("Supprimer", role: .destructive) {
                    Task { await vm.removeFriend(peerUserId: user.id) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            } else if user.relationshipStatus == "pending_outgoing" {
                Text("En attente")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            } else {
                Button("Ajouter") {
                    Task { await vm.sendFriendRequest(target: "\(user.id)") }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .tint(ChatMePalette.electricBlue)
            }
        }
    }

    private func friendRow(_ contact: ChatMeUser) -> some View {
        HStack(spacing: 12) {
            NavigationLink {
                UserProfileDetailView(initialUser: contact)
                    .environmentObject(vm)
            } label: {
                HStack(spacing: 12) {
                    ChatMeAvatarView(
                        name: contact.displayName,
                        avatarUrl: contact.avatarUrl,
                        colorHex: contact.avatarColor,
                        size: 46,
                        isOnline: contact.isOnline
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text(contact.displayName)
                                .font(.system(size: 15.5, weight: .semibold))
                            if contact.isVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            if contact.isFavorite {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(ChatMePalette.starAmber)
                            }
                        }
                        Text(contact.isOnline ? "En ligne · @\(contact.handle)" : "@\(contact.handle)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(contact.isOnline ? ChatMePalette.onlineGreen : .secondary)
                    }
                }
            }

            Spacer()

            Button {
                openChatWith(contact.id)
            } label: {
                Image(systemName: "bubble.left.fill")
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .padding(7)
            }
            .buttonStyle(.plain)

            Button {
                Task { await vm.startCall(with: contact, isVideo: false) }
            } label: {
                Image(systemName: "phone.fill")
                    .foregroundStyle(ChatMePalette.aquaMint)
                    .padding(7)
            }
            .buttonStyle(.plain)
        }
        .swipeActions(edge: .trailing) {
            if contact.handle != "chatme" {
                Button(role: .destructive) {
                    Task { await vm.removeFriend(peerUserId: contact.id) }
                } label: {
                    Label("Supprimer", systemImage: "person.badge.minus")
                }

                Button {
                    Task { await vm.blockUser(peerUserId: contact.id) }
                } label: {
                    Label("Bloquer", systemImage: "hand.raised.fill")
                }
                .tint(.orange)
            }

            Button {
                Task { await vm.toggleFavoriteContact(peerUserId: contact.id, isFavorite: !contact.isFavorite) }
            } label: {
                Label(contact.isFavorite ? "Retirer favori" : "Favori", systemImage: "star.fill")
            }
            .tint(ChatMePalette.starAmber)
        }
    }

    private func openChatWith(_ peerId: Int) {
        Task {
            if let conv = await vm.startDirectConversation(with: peerId) {
                vm.requestOpenConversation(conv.id, forceRefresh: false)
            }
        }
    }
}

// MARK: - Vue « Ajouter des amis » (Style Rédaction d'un Nouveau Message + Aperçu Profil Avant Ajout)

public struct AddFriendsComposeSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var query: String = ""
    @State private var reportTarget: ChatMeUser? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.badge.plus.fill")
                                .symbolRenderingMode(.hierarchical)
                                .font(.system(size: 38))
                                .foregroundStyle(ChatMePalette.electricBlue)
                            Text("Rechercher sur Viple")
                                .font(.system(size: 16.5, weight: .bold, design: .rounded))
                            Text("Tapez un prénom, un @pseudo ou une adresse @viplemail.fr pour voir le profil complet d'une personne avant de l'ajouter.")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                    }
                } else {
                    Section("Résultats (\(vm.directoryResults.count))") {
                        if vm.isSearchingDirectory {
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Recherche des comptes Viple…")
                                    .font(.system(size: 13.5))
                            }
                        } else if vm.directoryResults.isEmpty {
                            Text("Aucun compte Viple ne correspond à « \(query) ».")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(vm.directoryResults) { person in
                                personResultRow(person)
                            }
                        }
                    }
                }

                if !vm.outgoingRequests.isEmpty {
                    Section("Invitations en attente (\(vm.outgoingRequests.count))") {
                        ForEach(vm.outgoingRequests) { pending in
                            NavigationLink {
                                UserProfileDetailView(initialUser: pending)
                                    .environmentObject(vm)
                            } label: {
                                HStack(spacing: 12) {
                                    ChatMeAvatarView(
                                        name: pending.displayName,
                                        avatarUrl: pending.avatarUrl,
                                        colorHex: pending.avatarColor,
                                        size: 42
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(pending.displayName)
                                            .font(.system(size: 15, weight: .semibold))
                                        Text("@\(pending.handle) · En attente")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Ajouter des amis")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Nom, @pseudo ou adresse Viple…")
            .onChange(of: query) { _, val in
                Task { await vm.searchDirectory(query: val) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .sheet(item: $reportTarget) { target in
                ReportUserSheet(targetUser: target)
                    .environmentObject(vm)
            }
        }
    }

    private func personResultRow(_ person: ChatMeUser) -> some View {
        HStack(spacing: 12) {
            NavigationLink {
                UserProfileDetailView(initialUser: person)
                    .environmentObject(vm)
            } label: {
                HStack(spacing: 12) {
                    ChatMeAvatarView(
                        name: person.displayName,
                        avatarUrl: person.avatarUrl,
                        colorHex: person.avatarColor,
                        size: 48,
                        isOnline: person.isOnline
                    )

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(person.displayName)
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(.primary)
                            if person.isVerified {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }

                        Text("@\(person.handle)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 5) {
                            Circle()
                                .fill(person.usesChatMe ? ChatMePalette.onlineGreen : Color.gray.opacity(0.5))
                                .frame(width: 6.5, height: 6.5)
                            Text(person.usesChatMe ? "Utilise ChatMe" : "Pas encore sur ChatMe")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(person.usesChatMe ? ChatMePalette.onlineGreen : .secondary)
                        }
                    }
                }
            }

            Spacer()

            actionControl(for: person)
        }
        .contextMenu {
            if person.relationshipStatus == "accepted" {
                Button(role: .destructive) {
                    Task { await vm.removeFriend(peerUserId: person.id) }
                } label: {
                    Label("Supprimer de mes amis", systemImage: "person.badge.minus")
                }
            }
            Button(role: .destructive) {
                Task { await vm.blockUser(peerUserId: person.id) }
            } label: {
                Label("Bloquer", systemImage: "hand.raised.fill")
            }
            Button(role: .destructive) {
                reportTarget = person
            } label: {
                Label("Signaler", systemImage: "exclamationmark.bubble.fill")
            }
        }
    }

    @ViewBuilder
    private func actionControl(for person: ChatMeUser) -> some View {
        switch person.relationshipStatus {
        case "accepted":
            Button(role: .destructive) {
                Task { await vm.removeFriend(peerUserId: person.id) }
            } label: {
                Text("Supprimer")
                    .font(.system(size: 12.5, weight: .bold))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

        case "pending_outgoing":
            Text("Invité")
                .font(.system(size: 12, weight: .bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.secondary.opacity(0.14)))
                .foregroundStyle(.secondary)

        case "pending_incoming":
            Button {
                Task { await vm.respondFriendRequest(peerUserId: person.id, accept: true) }
            } label: {
                Text("Accepter")
                    .font(.system(size: 12.5, weight: .bold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(ChatMePalette.onlineGreen)

        default:
            Button {
                Task { await vm.sendFriendRequest(target: "\(person.id)") }
            } label: {
                Label("Ajouter", systemImage: "plus")
                    .font(.system(size: 12.5, weight: .bold))
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(ChatMePalette.electricBlue)
        }
    }
}
