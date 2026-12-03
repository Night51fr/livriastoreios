import SwiftUI
import AVFoundation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Dossiers, Coffre Face ID, Sujets/Fils, Modération/Rôles, Événements RSVP, Surnoms, Musique/WatchTogether, Mini-Jeux, Signalement & IA (`ChatMeMegaGroupAndGamesViews.swift` • Swift 6)

// MARK: 1. Dossiers de Discussions Personnalisés (`ChatFoldersManagerSheet`)

public struct ChatFoldersManagerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var folderName: String = ""
    @State private var selectedIcon: String = "folder.fill"
    @State private var selectedColorHex: String = "#1A66FF"
    @State private var includeGroups: Bool = false
    @State private var includeUnreadOnly: Bool = false
    @State private var selectedConversationIds: Set<Int> = []
    @State private var editingFolderId: Int? = nil
    @State private var showingJoinInviteSheet: Bool = false

    private let icons = ["folder.fill", "briefcase.fill", "house.fill", "star.fill", "gamecontroller.fill", "graduationcap.fill", "heart.fill", "flame.fill"]
    private let colors = ["#1A66FF", "#00C9B1", "#7C4DFF", "#F59E0B", "#EF4444", "#EC4899", "#10B981"]

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                if !vm.chatFolders.isEmpty {
                    Section("Mes dossiers existants") {
                        ForEach(vm.chatFolders) { folder in
                            HStack(spacing: 12) {
                                Image(systemName: folder.icon)
                                    .foregroundStyle(Color(chatMeHex: folder.colorHex))
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(folder.name)
                                        .font(.system(size: 15, weight: .bold))
                                    Text("\(folder.conversationIds.count) discussion(s)\(folder.includeGroups ? " · +Groupes" : "")\(folder.includeUnreadOnly ? " · Non lus" : "")")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Modifier") {
                                    editingFolderId = folder.id
                                    folderName = folder.name
                                    selectedIcon = folder.icon
                                    selectedColorHex = folder.colorHex
                                    includeGroups = folder.includeGroups
                                    includeUnreadOnly = folder.includeUnreadOnly
                                    selectedConversationIds = Set(folder.conversationIds)
                                }
                                .font(.system(size: 12.5, weight: .bold))
                            }
                            .swipeActions {
                                Button(role: .destructive) {
                                    Task { await vm.deleteFolder(folder.id) }
                                } label: {
                                    Label("Supprimer", systemImage: "trash.fill")
                                }
                            }
                        }
                    }
                }

                Section(editingFolderId == nil ? "Créer un nouveau dossier" : "Modifier le dossier") {
                    TextField("Nom du dossier (ex. Travail, Famille, VIP)", text: $folderName)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(icons, id: \.self) { ic in
                                Button {
                                    selectedIcon = ic
                                } label: {
                                    Image(systemName: ic)
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(selectedIcon == ic ? .white : .primary)
                                        .frame(width: 36, height: 36)
                                        .background(Circle().fill(selectedIcon == ic ? Color(chatMeHex: selectedColorHex) : Color.secondary.opacity(0.14)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(colors, id: \.self) { hex in
                                Button {
                                    selectedColorHex = hex
                                } label: {
                                    Circle()
                                        .fill(Color(chatMeHex: hex))
                                        .frame(width: 28, height: 28)
                                        .overlay(Circle().stroke(Color.primary, lineWidth: selectedColorHex == hex ? 2.5 : 0))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    Toggle("Inclure automatiquement tous les groupes", isOn: $includeGroups)
                    Toggle("Afficher uniquement les non lus", isOn: $includeUnreadOnly)
                }

                Section("Discussions incluses (\(selectedConversationIds.count))") {
                    ForEach(vm.conversations.filter { !$0.isArchived && !$0.isLocked }) { conv in
                        let isChecked = selectedConversationIds.contains(conv.id)
                        Button {
                            if isChecked { selectedConversationIds.remove(conv.id) }
                            else { selectedConversationIds.insert(conv.id) }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isChecked ? ChatMePalette.electricBlue : .secondary)
                                ChatMeAvatarView(name: conv.title, avatarUrl: conv.avatarUrl, colorHex: conv.avatarColor, size: 32, isGroup: conv.isGroup)
                                Text(conv.title)
                                    .font(.system(size: 14.5, weight: .medium))
                                    .foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                    }
                }

                Section {
                    Button {
                        let clean = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        Task {
                            await vm.upsertFolder(
                                id: editingFolderId,
                                name: clean,
                                icon: selectedIcon,
                                colorHex: selectedColorHex,
                                includeGroups: includeGroups,
                                includeUnreadOnly: includeUnreadOnly,
                                conversationIds: Array(selectedConversationIds)
                            )
                            folderName = ""
                            editingFolderId = nil
                            selectedConversationIds = []
                        }
                    } label: {
                        HStack {
                            Spacer()
                            Label(editingFolderId == nil ? "Enregistrer ce dossier" : "Mettre à jour ce dossier", systemImage: "folder.badge.plus")
                                .font(.system(size: 15, weight: .bold))
                            Spacer()
                        }
                    }
                    .disabled(folderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button {
                        showingJoinInviteSheet = true
                    } label: {
                        Label("Rejoindre un groupe via un lien d'invitation…", systemImage: "link.badge.plus")
                            .font(.system(size: 14, weight: .semibold))
                    }
                }
            }
            .navigationTitle("Dossiers de discussions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .sheet(isPresented: $showingJoinInviteSheet) {
                JoinByInviteCodeSheet()
                    .environmentObject(vm)
            }
        }
    }
}

public struct JoinByInviteCodeSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var inviteInput: String = ""

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section("Lien ou code d'invitation") {
                    TextField("Ex. cminv_a1b2c3d4 ou viplechatme://join?code=...", text: $inviteInput)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                Section {
                    Button {
                        Task {
                            let ok = await vm.joinGroupByInviteCode(inviteInput)
                            if ok { dismiss() }
                        }
                    } label: {
                        Label("Rejoindre le groupe", systemImage: "person.badge.plus")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .disabled(inviteInput.trimmingCharacters(in: .whitespacesAndNewlines).count < 4)
                }
            }
            .navigationTitle("Rejoindre par lien")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

// MARK: 2. Coffre Secret Verrouillé par Face ID (`SecretLockedVaultSheet`)

public struct SecretLockedVaultSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let onOpenConversation: (Int) -> Void

    public init(onOpenConversation: @escaping (Int) -> Void) {
        self.onOpenConversation = onOpenConversation
    }

    private var lockedConversations: [ChatMeConversation] {
        vm.conversations.filter { $0.isLocked }
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "faceid")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(ChatMePalette.aquaMint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Coffre secret déverrouillé")
                                .font(.system(size: 15.5, weight: .black, design: .rounded))
                            Text("Ces discussions sont masquées de votre liste principale et protégées par Face ID / code.")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if lockedConversations.isEmpty {
                    Section {
                        Text("Aucune discussion verrouillée pour le moment. Faites glisser une conversation ou ouvrez son menu en haut à droite pour la placer dans le coffre Face ID.")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    }
                } else {
                    Section("Discussions protégées (\(lockedConversations.count))") {
                        ForEach(lockedConversations) { conv in
                            Button {
                                dismiss()
                                onOpenConversation(conv.id)
                            } label: {
                                HStack(spacing: 12) {
                                    ChatMeAvatarView(name: conv.title, avatarUrl: conv.avatarUrl, colorHex: conv.avatarColor, size: 46, isOnline: conv.isOnline, isGroup: conv.isGroup)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(conv.title)
                                            .font(.system(size: 15.5, weight: .bold))
                                            .foregroundStyle(.primary)
                                        Text(conv.lastMessagePreview.isEmpty ? "Discussion protégée" : conv.lastMessagePreview)
                                            .font(.system(size: 13))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if conv.unreadCount > 0 {
                                        Text("\(conv.unreadCount)")
                                            .font(.system(size: 11.5, weight: .bold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(ChatMePalette.electricBlue))
                                    }
                                }
                            }
                            .swipeActions {
                                Button {
                                    Task { await vm.setConversationPreference(conv, isLocked: false) }
                                } label: {
                                    Label("Déverrouiller", systemImage: "lock.open.fill")
                                }
                                .tint(ChatMePalette.onlineGreen)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Discussions verrouillées")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        vm.isVaultUnlocked = false
                        dismiss()
                    } label: {
                        Label("Refermer", systemImage: "lock.fill")
                    }
                }
            }
        }
    }
}

// MARK: 3. Sujets (« Topics ») & Fils de Réponses (« Threads »)

public struct TopicCreatorSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    @State private var title: String = ""
    @State private var emoji: String = "💬"
    @State private var colorHex: String = "#1A66FF"

    private let emojis = ["💬", "🚀", "📢", "🛠️", "🎮", "📸", "📚", "💡"]

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Nouveau sujet thématique") {
                    TextField("Titre du sujet (ex. Annonces, Projet iOS, Sorties)", text: $title)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(emojis, id: \.self) { em in
                                Button {
                                    emoji = em
                                } label: {
                                    Text(em)
                                        .font(.system(size: 24))
                                        .padding(6)
                                        .background(Circle().fill(emoji == em ? ChatMePalette.electricBlue.opacity(0.2) : Color.clear))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Créer un sujet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        Task {
                            let ok = await vm.createTopic(in: conversationId, title: title, emoji: emoji, colorHex: colorHex)
                            if ok { dismiss() }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

public struct MessageThreadSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public let rootMessage: ChatMeMessage
    @State private var replies: [ChatMeMessage] = []
    @State private var draftReply: String = ""
    @State private var isLoading: Bool = true

    public init(rootMessage: ChatMeMessage) {
        self.rootMessage = rootMessage
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(rootMessage.senderName)
                                    .font(.system(size: 13.5, weight: .black))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                Spacer()
                                Text("Message d'origine")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            Text(rootMessage.body.isEmpty ? "📎 Média partagé" : rootMessage.body)
                                .font(.system(size: 15))
                        }
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                        Divider()

                        if isLoading {
                            ProgressView().frame(maxWidth: .infinity).padding()
                        } else if replies.isEmpty {
                            Text("Aucune réponse dans ce fil pour le moment. Soyez le premier à répondre sans encombrer la discussion principale !")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 20)
                        } else {
                            ForEach(replies) { rep in
                                HStack(alignment: .top, spacing: 10) {
                                    ChatMeAvatarView(name: rep.senderName, avatarUrl: rep.senderAvatarUrl, colorHex: rep.senderAvatarColor, size: 32)
                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(rep.senderName)
                                                .font(.system(size: 13, weight: .bold))
                                            Text(ChatMeDateFormatter.messageClockTime(from: rep.createdAtUtc))
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(rep.body)
                                            .font(.system(size: 14.5))
                                    }
                                    Spacer()
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ChatMePalette.subtleFill(for: colorScheme)))
                            }
                        }
                    }
                    .padding(16)
                }

                HStack(spacing: 10) {
                    TextField("Répondre dans ce fil…", text: $draftReply, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 18).fill(ChatMePalette.subtleFill(for: colorScheme)))

                    Button {
                        let txt = draftReply.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !txt.isEmpty else { return }
                        draftReply = ""
                        Task {
                            await vm.sendText(txt, in: rootMessage.conversationId, threadRootId: rootMessage.id)
                            let (_, updatedReplies) = await vm.loadMessageThread(rootMessageId: rootMessage.id)
                            replies = updatedReplies
                            await vm.loadMessages(for: rootMessage.conversationId)
                        }
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .disabled(draftReply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(12)
                .background(ChatMePalette.cardBackground(for: colorScheme))
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Fil de réponses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                let (_, loaded) = await vm.loadMessageThread(rootMessageId: rootMessage.id)
                replies = loaded
                isLoading = false
            }
        }
    }
}

// MARK: 4. Rôles, Modération Avancée, Slow Mode & Liens d'Invitation Révocables

public struct GroupModerationAndInviteSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    @State private var slowMode: Int = 0
    @State private var approvalRequired: Bool = false
    @State private var joinRequests: [ChatMeJoinRequestItem] = []

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    private var conv: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Mode lent (anti-spam)", selection: $slowMode) {
                        Text("Désactivé").tag(0)
                        Text("1 message / 10 s").tag(10)
                        Text("1 message / 30 s").tag(30)
                        Text("1 message / 1 min").tag(60)
                        Text("1 message / 5 min").tag(300)
                    }
                    .onChange(of: slowMode) { _, val in
                        guard val != (conv?.slowModeSeconds ?? 0) else { return }
                        Task { await vm.updateGroupModeration(conversationId: conversationId, slowModeSeconds: val) }
                    }

                    Toggle("Approbation des nouveaux membres", isOn: $approvalRequired)
                        .onChange(of: approvalRequired) { _, val in
                            guard val != (conv?.approvalRequired ?? false) else { return }
                            Task { await vm.updateGroupModeration(conversationId: conversationId, approvalRequired: val) }
                        }
                } header: {
                    Text("Règles & Cadence du groupe")
                } footer: {
                    Text("Le mode lent limite l'intervalle entre deux messages pour les membres standards (les administrateurs et modérateurs ne sont pas limités).")
                }

                Section("Lien d'invitation révocable") {
                    if let code = conv?.inviteCode, !code.isEmpty {
                        let fullLink = "viplechatme://join?code=\(code)"
                        VStack(alignment: .leading, spacing: 8) {
                            Text(fullLink)
                                .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(ChatMePalette.electricBlue)

                            HStack(spacing: 12) {
                                Button {
                                    #if canImport(UIKit)
                                    UIPasteboard.general.string = fullLink
                                    #endif
                                    vm.showToast("Lien d'invitation copié")
                                } label: {
                                    Label("Copier", systemImage: "doc.on.doc.fill")
                                        .font(.system(size: 12.5, weight: .bold))
                                }
                                .buttonStyle(.borderedProminent)

                                Button {
                                    Task { await vm.updateGroupModeration(conversationId: conversationId, regenerateInvite: true) }
                                } label: {
                                    Label("Renouveler", systemImage: "arrow.clockwise")
                                        .font(.system(size: 12.5, weight: .semibold))
                                }
                                .buttonStyle(.bordered)

                                Button(role: .destructive) {
                                    Task { await vm.updateGroupModeration(conversationId: conversationId, revokeInvite: true) }
                                } label: {
                                    Text("Révoquer")
                                        .font(.system(size: 12.5, weight: .semibold))
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 4)
                    } else {
                        Button {
                            Task { await vm.updateGroupModeration(conversationId: conversationId, regenerateInvite: true) }
                        } label: {
                            Label("Générer un lien d'invitation", systemImage: "link.badge.plus")
                                .font(.system(size: 15, weight: .bold))
                        }
                    }
                }

                if !joinRequests.isEmpty {
                    Section("Demandes d'adhésion en attente (\(joinRequests.count))") {
                        ForEach(joinRequests) { req in
                            HStack(spacing: 10) {
                                ChatMeAvatarView(name: req.user?.displayName ?? "Membre", avatarUrl: req.user?.avatarUrl ?? "", size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(req.user?.displayName ?? "Membre Viple")
                                        .font(.system(size: 14.5, weight: .bold))
                                    Text("@\(req.user?.handle ?? "")")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button("Accepter") {
                                    Task {
                                        joinRequests = await vm.respondGroupJoinRequest(conversationId: conversationId, requestId: req.id, approve: true)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(ChatMePalette.onlineGreen)

                                Button("Refuser", role: .destructive) {
                                    Task {
                                        joinRequests = await vm.respondGroupJoinRequest(conversationId: conversationId, requestId: req.id, approve: false)
                                    }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }

                if let members = conv?.members {
                    Section("Rôles des membres (\(members.count))") {
                        ForEach(members) { m in
                            HStack(spacing: 10) {
                                ChatMeAvatarView(name: m.displayName, avatarUrl: m.avatarUrl, colorHex: m.avatarColor, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(m.displayName)
                                        .font(.system(size: 14.5, weight: .semibold))
                                    Text("@\(m.handle)")
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if m.id == conv?.createdById {
                                    Text("Créateur")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                } else if m.id != vm.me.id {
                                    Menu {
                                        Button("Nommer Administrateur") {
                                            Task { await vm.setGroupMemberRole(conversationId: conversationId, targetUserId: m.id, roleOrKick: "admin") }
                                        }
                                        Button("Nommer Modérateur") {
                                            Task { await vm.setGroupMemberRole(conversationId: conversationId, targetUserId: m.id, roleOrKick: "moderator") }
                                        }
                                        Button("Rétrograder en Membre") {
                                            Task { await vm.setGroupMemberRole(conversationId: conversationId, targetUserId: m.id, roleOrKick: "member") }
                                        }
                                        Divider()
                                        Button("Retirer du groupe", role: .destructive) {
                                            Task { await vm.setGroupMemberRole(conversationId: conversationId, targetUserId: m.id, roleOrKick: "kick") }
                                        }
                                    } label: {
                                        Label("Gérer", systemImage: "ellipsis.circle")
                                            .font(.system(size: 13, weight: .bold))
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Modération & Rôles")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .onAppear {
                slowMode = conv?.slowModeSeconds ?? 0
                approvalRequired = conv?.approvalRequired ?? false
            }
            .task {
                joinRequests = await vm.loadGroupJoinRequests(conversationId: conversationId)
            }
        }
    }
}

// MARK: 5. Surnoms Personnalisés dans la Discussion

public struct ConversationNicknamesSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    @State private var editingMember: ChatMeUser? = nil
    @State private var nicknameInput: String = ""

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    private var conv: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    public var body: some View {
        NavigationStack {
            List {
                if let members = conv?.members {
                    Section("Participants") {
                        ForEach(members) { member in
                            let currentNick = conv?.nicknames["\(member.id)"] ?? ""
                            Button {
                                editingMember = member
                                nicknameInput = currentNick
                            } label: {
                                HStack(spacing: 12) {
                                    ChatMeAvatarView(name: member.displayName, avatarUrl: member.avatarUrl, colorHex: member.avatarColor, size: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(currentNick.isEmpty ? member.displayName : currentNick)
                                            .font(.system(size: 15, weight: .bold))
                                            .foregroundStyle(.primary)
                                        Text(currentNick.isEmpty ? "Définir un surnom…" : "Nom réel : \(member.displayName)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "pencil")
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Surnoms")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .alert("Modifier le surnom", isPresented: Binding(
                get: { editingMember != nil },
                set: { if !$0 { editingMember = nil } }
            )) {
                TextField("Surnom dans cette discussion", text: $nicknameInput)
                Button("Réinitialiser", role: .destructive) {
                    if let m = editingMember {
                        Task { await vm.setConversationNickname(conversationId: conversationId, targetUserId: m.id, nickname: "") }
                    }
                    editingMember = nil
                }
                Button("Enregistrer") {
                    if let m = editingMember {
                        let nick = nicknameInput
                        Task { await vm.setConversationNickname(conversationId: conversationId, targetUserId: m.id, nickname: nick) }
                    }
                    editingMember = nil
                }
                Button("Annuler", role: .cancel) { editingMember = nil }
            } message: {
                Text("Ce surnom s'affichera uniquement dans cette discussion.")
            }
        }
    }
}

// MARK: 6. Événements de Groupe & RSVP Natifs

public struct EventComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    @State private var title: String = ""
    @State private var startsAt: Date = Date().addingTimeInterval(3600 * 24)
    @State private var locationLabel: String = ""
    @State private var details: String = ""

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Détails de l'événement") {
                    TextField("Titre (ex. Dîner d'équipe, Soirée gaming)", text: $title)
                    DatePicker("Date et heure", selection: $startsAt, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                    TextField("Lieu ou adresse (optionnel)", text: $locationLabel)
                    TextField("Description (optionnelle)", text: $details, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Nouvel événement")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publier") {
                        Task {
                            let ok = await vm.createGroupEvent(
                                in: conversationId,
                                title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                startsAt: startsAt,
                                locationLabel: locationLabel,
                                description: details
                            )
                            if ok { dismiss() }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

public struct EventBubbleCardView: View {
    public let event: ChatMeEventPayload
    public let myUserId: Int
    public let isMine: Bool
    public let onRSVP: (String) -> Void

    public init(event: ChatMeEventPayload, myUserId: Int, isMine: Bool, onRSVP: @escaping (String) -> Void) {
        self.event = event
        self.myUserId = myUserId
        self.isMine = isMine
        self.onRSVP = onRSVP
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: "calendar.badge.plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isMine ? .white : ChatMePalette.electricBlue)
                Text("ÉVÉNEMENT")
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .opacity(0.86)
            }

            Text(event.title)
                .font(.system(size: 16, weight: .black, design: .rounded))

            Label(ChatMeDateFormatter.scheduledSummaryText(from: event.startsAtUtc), systemImage: "clock.fill")
                .font(.system(size: 12.5, weight: .semibold))

            if !event.locationLabel.isEmpty {
                Label(event.locationLabel, systemImage: "mappin.and.ellipse")
                    .font(.system(size: 12.5))
            }
            if !event.description.isEmpty {
                Text(event.description)
                    .font(.system(size: 12.5))
                    .opacity(0.88)
            }

            HStack(spacing: 6) {
                rsvpButton(code: "going", label: "J'y vais (\(event.goingIds.count))", active: event.goingIds.contains(myUserId))
                rsvpButton(code: "maybe", label: "Peut-être (\(event.maybeIds.count))", active: event.maybeIds.contains(myUserId))
                rsvpButton(code: "declined", label: "Absent (\(event.declinedIds.count))", active: event.declinedIds.contains(myUserId))
            }
            .padding(.top, 2)
        }
        .frame(minWidth: 238, alignment: .leading)
    }

    private func rsvpButton(code: String, label: String, active: Bool) -> some View {
        Button {
            onRSVP(code)
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(
                        active
                            ? (isMine ? Color.white : ChatMePalette.electricBlue)
                            : Color.black.opacity(0.18)
                    )
                )
                .foregroundStyle(
                    active
                        ? (isMine ? ChatMePalette.electricBlue : .white)
                        : (isMine ? .white : .primary)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: 7. Musique dans les Bulles & Écoute Synchronisée (« Watch / Listen Together »)

public struct ShareMusicAndWatchTogetherSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    @State private var query: String = ""
    @State private var tracks: [ChatMeStoryMusicTrack] = []
    @State private var startSyncedListening: Bool = true
    @State private var isSearching: Bool = false

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Lancer l'écoute synchronisée avec la discussion", isOn: $startSyncedListening)
                        .tint(ChatMePalette.aquaMint)
                } footer: {
                    Text("Lorsque l'écoute synchronisée est activée, tous les participants présents dans la conversation entendent le morceau exactement au même instant.")
                }

                Section("Rechercher un titre musical") {
                    HStack {
                        TextField("Artiste ou morceau…", text: $query)
                            .onSubmit { runSearch() }
                        if isSearching {
                            ProgressView()
                        } else {
                            Button("Chercher") { runSearch() }
                                .fontWeight(.bold)
                        }
                    }
                }

                Section("Résultats") {
                    ForEach(tracks) { track in
                        Button {
                            Task {
                                await vm.sendMusicTrackInChat(track, in: conversationId, startWatchTogether: startSyncedListening)
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                AsyncImage(url: URL(string: track.coverUrl)) { phase in
                                    if case .success(let img) = phase {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.purple.opacity(0.25)
                                    }
                                }
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title)
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text(track.artist)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: startSyncedListening ? "dot.radiowaves.left.and.right" : "paperplane.fill")
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Musique & Écoute Sync")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                tracks = await vm.searchStoryMusic(query: "Pop Hits")
            }
        }
    }

    private func runSearch() {
        isSearching = true
        Task {
            tracks = await vm.searchStoryMusic(query: query.isEmpty ? "Hits" : query)
            isSearching = false
        }
    }
}

public struct WatchTogetherBannerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    public let session: ChatMeWatchSession
    @State private var player: AVPlayer? = nil

    public init(session: ChatMeWatchSession) {
        self.session = session
    }

    public var body: some View {
        HStack(spacing: 10) {
            Image(systemName: session.isPlaying ? "waveform.circle.fill" : "pause.circle.fill")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(ChatMePalette.aquaMint)

            VStack(alignment: .leading, spacing: 1) {
                Text("Écoute synchronisée · \(session.mediaTitle)")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .lineLimit(1)
                Text("\(session.artistSubtitle) · lancé par \(session.updatedByName)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button {
                Task {
                    await vm.syncWatchTogether(
                        conversationId: session.conversationId,
                        mediaTitle: session.mediaTitle,
                        artistSubtitle: session.artistSubtitle,
                        streamUrl: session.streamUrl,
                        coverUrl: session.coverUrl,
                        isPlaying: !session.isPlaying,
                        positionSec: 0
                    )
                }
            } label: {
                Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 13, weight: .bold))
                    .padding(7)
                    .background(Circle().fill(ChatMePalette.electricBlue.opacity(0.16)))
            }
            .buttonStyle(.plain)

            Button {
                player?.pause()
                Task {
                    await vm.syncWatchTogether(
                        conversationId: session.conversationId,
                        mediaTitle: "",
                        artistSubtitle: "",
                        streamUrl: "",
                        coverUrl: "",
                        isPlaying: false,
                        positionSec: 0,
                        stop: true
                    )
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ChatMePalette.aquaMint.opacity(0.14))
        .onAppear { syncAudioPlayback() }
        .onChange(of: session.isPlaying) { _, _ in syncAudioPlayback() }
        .onChange(of: session.streamUrl) { _, _ in
            player?.pause()
            player = nil
            syncAudioPlayback()
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }

    private func syncAudioPlayback() {
        guard let url = URL(string: session.streamUrl) else { return }
        if player == nil {
            player = AVPlayer(url: url)
        }
        if session.isPlaying {
            player?.play()
        } else {
            player?.pause()
        }
    }
}

public struct MusicTrackBubbleCardView: View {
    public let music: ChatMeMusicPayload
    public let isMine: Bool
    @State private var player: AVPlayer? = nil
    @State private var isPlaying: Bool = false

    public init(music: ChatMeMusicPayload, isMine: Bool) {
        self.music = music
        self.isMine = isMine
    }

    public var body: some View {
        HStack(spacing: 11) {
            ZStack {
                AsyncImage(url: URL(string: music.coverUrl)) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFill()
                    } else {
                        Color.black.opacity(0.25)
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    togglePlay()
                } label: {
                    Image(systemName: isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.white)
                        .shadow(radius: 3)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(music.title)
                    .font(.system(size: 14.5, weight: .bold))
                    .lineLimit(1)
                Text(music.artist)
                    .font(.system(size: 12))
                    .opacity(0.85)
                    .lineLimit(1)
                Label(isPlaying ? "Lecture en cours…" : "Extrait écoutable", systemImage: "music.note")
                    .font(.system(size: 10.5, weight: .bold))
                    .opacity(0.8)
            }
        }
        .frame(minWidth: 215, alignment: .leading)
        .onDisappear {
            player?.pause()
            isPlaying = false
        }
    }

    private func togglePlay() {
        guard let url = URL(string: music.previewUrl) else { return }
        if player == nil {
            player = AVPlayer(url: url)
        }
        if isPlaying {
            player?.pause()
            isPlaying = false
        } else {
            player?.seek(to: .zero)
            player?.play()
            isPlaying = true
        }
    }
}

// MARK: 8. Mini-Jeux Multijoueurs dans les Bulles (Morpion, Puissance 4, Bataille Navale, Quiz)

public struct MiniGameLauncherSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let conversationId: Int

    private let games: [(id: String, title: String, subtitle: String, icon: String, tint: Color)] = [
        ("tictactoe", "Morpion (3×3)", "Duel rapide classique dans la bulle", "grid", ChatMePalette.electricBlue),
        ("connect4", "Puissance 4 (7×6)", "Alignez 4 jetons rouges ou jaunes", "circle.grid.3x3.fill", ChatMePalette.dangerRed),
        ("naval", "Bataille Navale Express", "Coulez les 3 navires adverses sur grille 5×5", "ferry.fill", ChatMePalette.aquaMint),
        ("quiz", "Quiz Duel Express", "Soyez le plus rapide à trouver la bonne réponse", "brain.head.profile", ChatMePalette.starAmber)
    ]

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    public var body: some View {
        NavigationStack {
            List(games, id: \.id) { g in
                Button {
                    Task {
                        await vm.startMiniGame(gameType: g.id, in: conversationId)
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: g.icon)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(g.tint)
                            .frame(width: 40, height: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(g.tint.opacity(0.15)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(g.title).font(.system(size: 15.5, weight: .bold)).foregroundStyle(.primary)
                            Text(g.subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(g.tint)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Mini-jeux dans le chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}

public struct MiniGameBubbleCardView: View {
    public let game: ChatMeMiniGamePayload
    public let myUserId: Int
    public let isMine: Bool
    public let onMove: (Int) -> Void

    public init(game: ChatMeMiniGamePayload, myUserId: Int, isMine: Bool, onMove: @escaping (Int) -> Void) {
        self.game = game
        self.myUserId = myUserId
        self.isMine = isMine
        self.onMove = onMove
    }

    private var statusBanner: String {
        if game.status == "won" {
            return "🏆 Victoire de \(game.winnerName.isEmpty ? "Joueur \(game.winnerPlayer)" : game.winnerName) !"
        }
        if game.status == "draw" {
            return "🤝 Match nul !"
        }
        if game.gameType == "quiz" {
            return "Répondez en premier !"
        }
        let nextName = game.nextTurnPlayer == 1
            ? game.player1Name
            : (game.player2Name.isEmpty ? "Adversaire (touchez pour jouer)" : game.player2Name)
        return "Tour : \(nextName)"
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(game.title, systemImage: "gamecontroller.fill")
                    .font(.system(size: 13.5, weight: .black, design: .rounded))
                Spacer()
            }

            Text(statusBanner)
                .font(.system(size: 11.5, weight: .bold))
                .opacity(0.9)

            switch game.gameType {
            case "connect4":
                let cols = Array(repeating: GridItem(.fixed(28), spacing: 4), count: 7)
                LazyVGrid(columns: cols, spacing: 4) {
                    ForEach(0..<min(42, max(42, game.cells.count)), id: \.self) { idx in
                        let val = idx < game.cells.count ? game.cells[idx] : ""
                        Button {
                            onMove(idx % 7)
                        } label: {
                            Circle()
                                .fill(val == "R" ? Color.red : (val == "Y" ? Color.yellow : Color.black.opacity(0.28)))
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(.plain)
                        .disabled(game.status != "active")
                    }
                }

            case "naval":
                let mySlot = myUserId == game.player1Id ? 1 : 2
                let myShots = Set(mySlot == 1 ? game.shotsOnP2 : game.shotsOnP1)
                let enemyShips = Set(mySlot == 1 ? game.p2Ships : game.p1Ships)
                let cols = Array(repeating: GridItem(.fixed(36), spacing: 5), count: 5)
                LazyVGrid(columns: cols, spacing: 5) {
                    ForEach(0..<25, id: \.self) { idx in
                        let shot = myShots.contains(idx)
                        let hit = shot && enemyShips.contains(idx)
                        Button {
                            onMove(idx)
                        } label: {
                            RoundedRectangle(cornerRadius: 7)
                                .fill(hit ? Color.red.opacity(0.85) : (shot ? Color.white.opacity(0.28) : Color.blue.opacity(0.32)))
                                .frame(width: 36, height: 32)
                                .overlay(
                                    Text(hit ? "💥" : (shot ? "•" : "~"))
                                        .font(.system(size: 14, weight: .bold))
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(game.status != "active" || shot)
                    }
                }

            case "quiz":
                Text(game.question)
                    .font(.system(size: 14, weight: .bold))
                    .padding(.vertical, 2)
                ForEach(Array(game.options.enumerated()), id: \.offset) { idx, opt in
                    let myPick = game.answers["\(myUserId)"]
                    let reveal = game.status != "active"
                    Button {
                        onMove(idx)
                    } label: {
                        HStack {
                            Text(opt)
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            if reveal && idx == game.correctIndex {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                            } else if myPick == idx {
                                Image(systemName: "circle.inset.filled")
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 9).fill(Color.black.opacity(0.2)))
                    }
                    .buttonStyle(.plain)
                    .disabled(game.status != "active" || myPick != nil)
                }

            default: // Morpion 3x3
                let cols = Array(repeating: GridItem(.fixed(56), spacing: 6), count: 3)
                LazyVGrid(columns: cols, spacing: 6) {
                    ForEach(0..<9, id: \.self) { idx in
                        let mark = idx < game.cells.count ? game.cells[idx] : ""
                        Button {
                            onMove(idx)
                        } label: {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.black.opacity(0.22))
                                .frame(width: 56, height: 52)
                                .overlay(
                                    Text(mark == "X" ? "❌" : (mark == "O" ? "⭕" : ""))
                                        .font(.system(size: 22))
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(game.status != "active" || !mark.isEmpty)
                    }
                }
            }
        }
        .frame(minWidth: 215, alignment: .leading)
    }
}

// MARK: 9. Feuille de Signalement (« Signaler » dans le Menu Haut-Droite d'une Discussion)

public struct ReportConversationUserSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public let targetUser: ChatMeUser?
    public let conversationTitle: String

    @State private var selectedReason: String = "Spam ou sollicitation indésirable"
    @State private var details: String = ""
    @State private var alsoBlockUser: Bool = false

    private let reasons = [
        "Spam ou sollicitation indésirable",
        "Harcèlement ou propos offensants",
        "Usurpation d'identité ou arnaque",
        "Contenu inapproprié ou dangereux",
        "Autre motif"
    ]

    public init(conversationId: Int, targetUser: ChatMeUser?, conversationTitle: String) {
        self.conversationId = conversationId
        self.targetUser = targetUser
        self.conversationTitle = conversationTitle
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section("Motif du signalement (\(conversationTitle))") {
                    Picker("Motif", selection: $selectedReason) {
                        ForEach(reasons, id: \.self) { r in
                            Text(r).tag(r)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section("Précisions complémentaires (optionnel)") {
                    TextField("Décrivez brièvement le problème…", text: $details, axis: .vertical)
                        .lineLimit(3...5)
                }

                if targetUser != nil {
                    Section {
                        Toggle("Bloquer également ce compte", isOn: $alsoBlockUser)
                            .tint(ChatMePalette.dangerRed)
                    }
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
                        let targetId = targetUser?.id ?? vm.conversations.first(where: { $0.id == conversationId })?.createdById ?? 1
                        Task {
                            await vm.reportUser(
                                peerUserId: targetId,
                                reason: selectedReason,
                                details: details,
                                conversationId: conversationId
                            )
                            if alsoBlockUser, let u = targetUser {
                                await vm.blockUser(peerUserId: u.id, reason: selectedReason)
                            }
                            dismiss()
                        }
                    }
                    .fontWeight(.bold)
                    .foregroundStyle(ChatMePalette.dangerRed)
                }
            }
        }
    }
}

// MARK: 10. Résumé IA des Messages Manqués & Palette des Commandes Slash (`/`)

public struct AiConversationSummarySheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversationId: Int
    public let conversationTitle: String

    @State private var isLoading: Bool = true
    @State private var headline: String = ""
    @State private var bullets: [String] = []

    public init(conversationId: Int, conversationTitle: String) {
        self.conversationId = conversationId
        self.conversationTitle = conversationTitle
    }

    public var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    Section {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Analyse et synthèse des messages récents…")
                                .font(.system(size: 14, weight: .semibold))
                        }
                        .padding(.vertical, 8)
                    }
                } else {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(ChatMePalette.violetPulse)
                            Text(headline.isEmpty ? "Résumé intelligent" : headline)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                        }
                        .padding(.vertical, 4)
                    }

                    if !bullets.isEmpty {
                        Section("Points essentiels retenus") {
                            ForEach(Array(bullets.enumerated()), id: \.offset) { _, b in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: "sparkle")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                        .padding(.top, 3)
                                    Text(b)
                                        .font(.system(size: 14))
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Résumé IA · \(conversationTitle)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                if let res = await vm.summarizeConversationWithAI(conversationId: conversationId) {
                    headline = res.summary ?? ""
                    bullets = res.bullets ?? []
                }
                isLoading = false
            }
        }
    }
}

public struct SlashCommandAutocompleteBar: View {
    @Environment(\.colorScheme) private var colorScheme
    public let input: String
    public let onSelectCommand: (String) -> Void

    private let commands: [(cmd: String, sample: String, desc: String, icon: String)] = [
        ("/tache ", "/tache Préparer la réunion", "Créer une tâche cochable partagée", "checkmark.square.fill"),
        ("/livre ", "/livre Dune", "Partager un livre du catalogue Livria Store", "book.closed.fill"),
        ("/colis", "/colis", "Partager l'état de votre colis Viple Delivery", "shippingbox.fill"),
        ("/jeu", "/jeu", "Lancer un Morpion dans la discussion", "gamecontroller.fill"),
        ("/puissance4", "/puissance4", "Lancer un Puissance 4 multijoueur", "circle.grid.3x3.fill"),
        ("/de", "/de 20", "Lancer un dé aléatoire", "die.face.5.fill"),
        ("/piece", "/piece", "Tirer à pile ou face", "centsign.circle.fill"),
        ("/confetti ", "/confetti Bravo à tous !", "Envoyer avec pluie de confettis plein écran", "party.popper.fill")
    ]

    public init(input: String, onSelectCommand: @escaping (String) -> Void) {
        self.input = input
        self.onSelectCommand = onSelectCommand
    }

    private var filtered: [(cmd: String, sample: String, desc: String, icon: String)] {
        let q = input.lowercased()
        if q == "/" { return commands }
        return commands.filter { $0.cmd.lowercased().hasPrefix(q) || q.hasPrefix($0.cmd.trimmingCharacters(in: .whitespaces)) }
    }

    public var body: some View {
        if !filtered.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filtered, id: \.cmd) { item in
                        Button {
                            onSelectCommand(item.cmd)
                        } label: {
                            HStack(spacing: 7) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.cmd.trimmingCharacters(in: .whitespaces))
                                        .font(.system(size: 12.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    Text(item.desc)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                }
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(ChatMePalette.subtleFill(for: colorScheme))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
            }
            .background(ChatMePalette.cardBackground(for: colorScheme))
        }
    }
}
