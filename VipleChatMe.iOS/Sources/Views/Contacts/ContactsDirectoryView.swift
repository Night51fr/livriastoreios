import SwiftUI

// MARK: - Onglet 4 : Contacts, Demandes d'Amis & Annuaire Viple Live ID (`ContactsDirectoryView.swift` • Swift 6)

public struct ContactsDirectoryView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var searchQuery: String = ""
    @State private var addTargetInput: String = ""
    @State private var showingAddContactAlert: Bool = false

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
                                    ChatMeAvatarView(
                                        name: req.displayName,
                                        avatarUrl: req.avatarUrl,
                                        colorHex: req.avatarColor,
                                        size: 44
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(req.displayName)
                                            .font(.system(size: 15, weight: .bold))
                                        Text("@\(req.handle) · \(req.vipleMail)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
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
                        Section("Résultats Annuaire Viple Live ID") {
                            if vm.isSearchingDirectory {
                                HStack(spacing: 10) {
                                    ProgressView()
                                    Text("Recherche dans l'annuaire Viple Live ID…")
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

                    Section("Mes contacts (\(filteredFriends.count))") {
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
            .searchable(text: $searchQuery, prompt: "Chercher @pseudo ou adresse @viplemail.fr")
            .onChange(of: searchQuery) { _, val in
                Task { await vm.searchDirectory(query: val) }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddContactAlert = true
                    } label: {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
            }
            .alert("Ajouter sur Viple ChatMe", isPresented: $showingAddContactAlert) {
                TextField("@pseudo ou adresse @viplemail.fr", text: $addTargetInput)
                    .textInputAutocapitalization(.never)
                Button("Annuler", role: .cancel) { addTargetInput = "" }
                Button("Envoyer l'invitation") {
                    let target = addTargetInput
                    addTargetInput = ""
                    Task { await vm.sendFriendRequest(target: target) }
                }
            } message: {
                Text("Saisissez le @pseudo Viple ChatMe ou l'adresse e-mail Viple Live ID de votre contact.")
            }
        }
    }

    private var myIdentityShareCard: some View {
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
                Text("@\(vm.me.handle) · \(vm.me.vipleMail)")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            ShareLink(item: "Retrouve-moi sur Viple ChatMe (iOS) : @\(vm.me.handle) (\(vm.me.vipleMail))") {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .padding(9)
                    .background(Circle().fill(ChatMePalette.electricBlue.opacity(0.14)))
            }
        }
        .padding(.vertical, 4)
    }

    private func directoryUserRow(_ user: ChatMeUser) -> some View {
        HStack(spacing: 12) {
            ChatMeAvatarView(
                name: user.displayName,
                avatarUrl: user.avatarUrl,
                colorHex: user.avatarColor,
                size: 44,
                isOnline: user.isOnline
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.system(size: 15, weight: .semibold))
                Text("@\(user.handle) · \(user.vipleMail)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if user.relationshipStatus == "accepted" {
                Button("Écrire") {
                    openChatWith(user.id)
                }
                .buttonStyle(.borderedProminent)
            } else if user.relationshipStatus == "pending_outgoing" {
                Text("En attente")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
            } else {
                Button("Ajouter") {
                    Task { await vm.sendFriendRequest(target: "\(user.id)") }
                }
                .buttonStyle(.borderedProminent)
                .tint(ChatMePalette.electricBlue)
            }
        }
    }

    private func friendRow(_ contact: ChatMeUser) -> some View {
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
                vm.selectedTab = .chats
                vm.activeOpenConversationId = conv.id
            }
        }
    }
}
