import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Onglet 1 : Liste des Discussions, Canaux MailRTE, Notes & Stories (`ConversationsListView.swift` • Swift 6)

public struct ConversationsListView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var navigationPath: [Int] = []
    @State private var searchText: String = ""
    @State private var showingNewDirectSheet: Bool = false
    @State private var showingNewGroupSheet: Bool = false
    @State private var showingNoteComposer: Bool = false
    @State private var showingStoryComposer: Bool = false
    @State private var showingStoriesHub: Bool = false
    @State private var showingRemindersSheet: Bool = false
    @State private var showingFoldersSheet: Bool = false
    @State private var showingVaultSheet: Bool = false
    @State private var showingAccountSwitcher: Bool = false
    @State private var selectedStoryGroup: ChatMeStoryGroup? = nil

    public init() {}

    private var filteredConversations: [ChatMeConversation] {
        let unlockedPool = vm.conversations.filter { !$0.isLocked }
        let base: [ChatMeConversation]
        if let customFolderId = vm.activeCustomFolderId,
           let folder = vm.chatFolders.first(where: { $0.id == customFolderId }) {
            let explicitIds = Set(folder.conversationIds)
            base = unlockedPool.filter { conv in
                guard !conv.isArchived else { return false }
                if folder.includeUnreadOnly && conv.unreadCount == 0 { return false }
                if explicitIds.contains(conv.id) { return true }
                if folder.includeGroups && conv.isGroup { return true }
                return false
            }
        } else {
            switch vm.activeChatFilter {
            case .all:
                base = unlockedPool.filter { !$0.isArchived }
            case .unread:
                base = unlockedPool.filter { !$0.isArchived && $0.unreadCount > 0 }
            case .groups:
                base = unlockedPool.filter { !$0.isArchived && $0.isGroup }
            case .favorites:
                let favIds = Set(vm.contacts.filter { $0.isFavorite }.map(\.id))
                base = unlockedPool.filter { conv in
                    guard !conv.isArchived else { return false }
                    if conv.isPinned { return true }
                    if let p = conv.peer { return favIds.contains(p.id) }
                    return false
                }
            case .archived:
                base = unlockedPool.filter { $0.isArchived }
            }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return base }
        return base.filter {
            $0.title.lowercased().contains(q) ||
            $0.lastMessagePreview.lowercased().contains(q) ||
            ($0.peer?.handle.lowercased().contains(q) ?? false)
        }
    }

    public var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                List {
                    Section {
                        storiesAndNotesStrip
                            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 8, trailing: 0))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        filterChipsRow
                            .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 8, trailing: 16))
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)

                        if !vm.reminders.isEmpty {
                            remindersSummaryBanner
                                .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 8, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                    }

                    Section {
                        if filteredConversations.isEmpty {
                            emptyConversationsState
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        } else {
                            ForEach(filteredConversations) { conv in
                                Button {
                                    navigationPath.append(conv.id)
                                } label: {
                                    conversationRow(conv)
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        Task { await vm.setConversationPreference(conv, isPinned: !conv.isPinned) }
                                    } label: {
                                        Label(conv.isPinned ? "Désépingler" : "Épingler", systemImage: conv.isPinned ? "pin.slash.fill" : "pin.fill")
                                    }
                                    .tint(ChatMePalette.electricBlue)

                                    Button {
                                        Task { await vm.setConversationPreference(conv, unreadOverride: conv.unreadCount == 0) }
                                    } label: {
                                        Label("Non lu", systemImage: "envelope.badge.fill")
                                    }
                                    .tint(ChatMePalette.violetPulse)
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button {
                                        Task { await vm.setConversationPreference(conv, isArchived: !conv.isArchived) }
                                    } label: {
                                        Label(conv.isArchived ? "Désarchiver" : "Archiver", systemImage: "archivebox.fill")
                                    }
                                    .tint(.indigo)

                                    Button {
                                        Task { await vm.setConversationPreference(conv, isMuted: !conv.isMuted) }
                                    } label: {
                                        Label(conv.isMuted ? "Réactiver" : "Sourdine", systemImage: conv.isMuted ? "bell.fill" : "bell.slash.fill")
                                    }
                                    .tint(.orange)

                                    Button {
                                        Task { await vm.toggleConversationVaultLock(conv) }
                                    } label: {
                                        Label("Coffre Face ID", systemImage: "faceid")
                                    }
                                    .tint(ChatMePalette.aquaMint)
                                }
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .refreshable {
                    await vm.refreshBootstrap()
                }
            }
            .navigationTitle("Discussions")
            .searchable(text: $searchText, prompt: "Rechercher une discussion ou @pseudo")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingNoteComposer = true
                    } label: {
                        ChatMeAvatarView(
                            name: vm.me.displayName,
                            avatarUrl: vm.me.avatarUrl,
                            colorHex: vm.me.avatarColor,
                            size: 32,
                            isOnline: true
                        )
                    }
                    .contextMenu {
                        Button {
                            showingNoteComposer = true
                        } label: {
                            Label("Modifier ma note", systemImage: "bubble.left.fill")
                        }
                        Button {
                            showingAccountSwitcher = true
                        } label: {
                            Label("Changer ou ajouter un compte…", systemImage: "person.2.badge.gearshape.fill")
                        }
                    }
                }

                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !vm.reminders.isEmpty {
                        Button {
                            showingRemindersSheet = true
                        } label: {
                            Image(systemName: vm.reminders.contains(where: \.isFired) ? "bell.badge.fill" : "bell.fill")
                                .font(.system(size: 15.5, weight: .bold))
                                .foregroundStyle(vm.reminders.contains(where: \.isFired) ? ChatMePalette.starAmber : ChatMePalette.electricBlue)
                        }
                    }

                    Button {
                        showingStoriesHub = true
                    } label: {
                        Image(systemName: "circle.dashed.inset.filled")
                            .font(.system(size: 16, weight: .bold))
                    }

                    Button {
                        showingNewGroupSheet = true
                    } label: {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 15, weight: .bold))
                    }

                    Button {
                        showingNewDirectSheet = true
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 16, weight: .bold))
                    }
                }
            }
            .navigationDestination(for: Int.self) { convId in
                ChatThreadView(conversationId: convId)
            }
            .sheet(isPresented: $showingStoriesHub) {
                StoriesAndNotesView()
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingNewDirectSheet) {
                NewDirectConversationSheet { openedConv in
                    navigationPath.append(openedConv.id)
                }
                .environmentObject(vm)
            }
            .sheet(isPresented: $showingNewGroupSheet) {
                NewGroupConversationSheet { createdGroup in
                    navigationPath.append(createdGroup.id)
                }
                .environmentObject(vm)
            }
            .sheet(isPresented: $showingNoteComposer) {
                ChatMeNote24hComposerSheet()
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingRemindersSheet) {
                ActiveRemindersSheet { rem in
                    vm.highlightedReminderMessageId = rem.messageId
                    navigationPath = [rem.conversationId]
                }
                .environmentObject(vm)
            }
            .sheet(isPresented: $showingFoldersSheet) {
                ChatFoldersManagerSheet()
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingVaultSheet) {
                SecretLockedVaultSheet { convId in
                    navigationPath = [convId]
                }
                .environmentObject(vm)
            }
            .sheet(isPresented: $showingAccountSwitcher) {
                MultiAccountSwitcherSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(isPresented: $showingStoryComposer) {
                StoryComposerSheet()
                    .environmentObject(vm)
            }
            .fullScreenCover(item: $selectedStoryGroup) { group in
                StoryPlayerFullScreenView(storyGroup: group)
                    .environmentObject(vm)
            }
            .onAppear {
                consumePendingConversationNavigation()
            }
            .onChange(of: vm.pendingNavigationConversationId) { _, _ in
                consumePendingConversationNavigation()
            }
        }
    }

    private func consumePendingConversationNavigation() {
        guard let targetId = vm.pendingNavigationConversationId else { return }
        vm.pendingNavigationConversationId = nil
        if navigationPath.last != targetId {
            navigationPath = [targetId]
        }
    }

    // MARK: - Bandeau Horizontal Notes & Stories

    private var storiesAndNotesStrip: some View {
        let myStoryGroup = vm.stories.first(where: { $0.author.id == vm.me.id })
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                VStack(spacing: 5) {
                    ZStack(alignment: .top) {
                        ZStack(alignment: .bottomTrailing) {
                            Button {
                                if let myStoryGroup {
                                    selectedStoryGroup = myStoryGroup
                                } else {
                                    showingStoryComposer = true
                                }
                            } label: {
                                ChatMeAvatarView(
                                    name: vm.me.displayName,
                                    avatarUrl: vm.me.avatarUrl,
                                    colorHex: vm.me.avatarColor,
                                    size: 58,
                                    isOnline: true,
                                    hasUnseenStory: myStoryGroup != nil
                                )
                            }
                            .buttonStyle(.plain)

                            Button {
                                showingStoryComposer = true
                            } label: {
                                Image(systemName: "plus.circle.fill")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                                    .background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.top, 14)

                        Button {
                            showingNoteComposer = true
                        } label: {
                            let myBubbleText = !vm.me.noteMusicTitle.isEmpty
                                ? "🎵 \(vm.me.noteMusicTitle)"
                                : (vm.me.noteText.isEmpty ? "+ Votre note" : vm.me.noteText)
                            Text(myBubbleText)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .lineLimit(1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(
                                    Capsule()
                                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                                        .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
                                )
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        .buttonStyle(.plain)
                    }
                    Text(vm.isAdminModeActive ? "@chatme" : "Votre story")
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                }
                .frame(width: 78)

                ForEach(vm.stories.filter { $0.author.id != vm.me.id }) { group in
                    Button {
                        selectedStoryGroup = group
                    } label: {
                        VStack(spacing: 5) {
                            ZStack(alignment: .top) {
                                ChatMeAvatarView(
                                    name: group.author.displayName,
                                    avatarUrl: group.author.avatarUrl,
                                    colorHex: group.author.avatarColor,
                                    size: 58,
                                    isOnline: group.author.isOnline,
                                    hasUnseenStory: group.hasUnseen
                                )
                                .padding(.top, 14)

                                if !group.author.noteText.isEmpty {
                                    Text(group.author.noteText)
                                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            Capsule()
                                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                                                .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
                                        )
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                }
                            }
                            Text(group.author.firstName.isEmpty ? group.author.displayName : group.author.firstName)
                                .font(.system(size: 11.5, weight: group.hasUnseen ? .bold : .medium))
                                .lineLimit(1)
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        .frame(width: 78)
                    }
                    .buttonStyle(.plain)
                }

                let storyAuthorIds = Set(vm.stories.map(\.author.id))
                ForEach(vm.contacts.filter { !storyAuthorIds.contains($0.id) }) { friend in
                    Button {
                        Task {
                            if let conv = await vm.startDirectConversation(with: friend.id) {
                                navigationPath.append(conv.id)
                            }
                        }
                    } label: {
                        VStack(spacing: 5) {
                            ZStack(alignment: .top) {
                                ChatMeAvatarView(
                                    name: friend.displayName,
                                    avatarUrl: friend.avatarUrl,
                                    colorHex: friend.avatarColor,
                                    size: 58,
                                    isOnline: friend.isOnline
                                )
                                .padding(.top, 14)

                                if !friend.noteText.isEmpty {
                                    Text(friend.noteText)
                                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(
                                            Capsule()
                                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                                                .shadow(color: .black.opacity(0.14), radius: 5, y: 2)
                                        )
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                }
                            }
                            Text(friend.firstName.isEmpty ? friend.displayName : friend.firstName)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        .frame(width: 78)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var filterChipsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                NavigationLink {
                    ChatMeFriendshipPlanetSheet()
                        .environmentObject(vm)
                } label: {
                    Text("🪐 Planète & Flammes")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.16)))
                        .foregroundStyle(ChatMePalette.starAmber)
                }
                .buttonStyle(.plain)

                ForEach(ChatMeViewModel.ChatFilter.allCases) { filter in
                    let isSelected = vm.activeCustomFolderId == nil && vm.activeChatFilter == filter
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            vm.activeCustomFolderId = nil
                            vm.activeChatFilter = filter
                        }
                    } label: {
                        Text(filter.rawValue)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isSelected ? AnyShapeStyle(ChatMePalette.brandGradient) : AnyShapeStyle(ChatMePalette.subtleFill(for: colorScheme)))
                            )
                            .foregroundStyle(isSelected ? .white : ChatMePalette.secondaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                ForEach(vm.chatFolders) { folder in
                    let isSelected = vm.activeCustomFolderId == folder.id
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            vm.activeCustomFolderId = isSelected ? nil : folder.id
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: folder.icon)
                                .font(.system(size: 11.5, weight: .bold))
                            Text(folder.name)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 7)
                        .background(
                            Capsule().fill(
                                isSelected
                                    ? AnyShapeStyle(Color(chatMeHex: folder.colorHex))
                                    : AnyShapeStyle(ChatMePalette.subtleFill(for: colorScheme))
                            )
                        )
                        .foregroundStyle(isSelected ? .white : ChatMePalette.secondaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showingFoldersSheet = true
                } label: {
                    Label("Dossiers", systemImage: "folder.badge.plus")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)

                if vm.conversations.contains(where: \.isLocked) {
                    Button {
                        Task {
                            if await vm.unlockSecretVaultWithBiometrics() {
                                showingVaultSheet = true
                            }
                        }
                    } label: {
                        Label("Coffre", systemImage: "faceid")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(ChatMePalette.aquaMint.opacity(0.16)))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var remindersSummaryBanner: some View {
        let fired = vm.reminders.filter { $0.isFired }
        let pendingCount = vm.reminders.count - fired.count

        return VStack(spacing: 8) {
            if let topFired = fired.first {
                HStack(spacing: 11) {
                    Image(systemName: "bell.and.waves.left.and.right.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(ChatMePalette.starAmber)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(fired.count > 1 ? "⏰ \(fired.count) messages rappelés à traiter" : "⏰ Rappel · \(topFired.conversationTitle)")
                            .font(.system(size: 13, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Text("\(topFired.senderName) : \(topFired.messageSnippet)")
                            .font(.system(size: 12))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .lineLimit(1)
                    }

                    Spacer()

                    Button {
                        vm.highlightedReminderMessageId = topFired.messageId
                        navigationPath = [topFired.conversationId]
                    } label: {
                        Text("Ouvrir")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ChatMePalette.electricBlue))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await vm.dismissReminder(topFired.id) }
                    } label: {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(ChatMePalette.onlineGreen)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(ChatMePalette.starAmber.opacity(0.45), lineWidth: 1.2)
                        )
                )
            } else if pendingCount > 0 {
                Button {
                    showingRemindersSheet = true
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "bell.badge.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text(pendingCount == 1 ? "1 rappel de message programmé" : "\(pendingCount) rappels de messages programmés")
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        Spacer()
                        Text("Voir")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(ChatMePalette.subtleFill(for: colorScheme))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func conversationRow(_ conv: ChatMeConversation) -> some View {
        let hasUnread = conv.unreadCount > 0
        let typingFirst = conv.typingUsers.first

        return HStack(spacing: 13) {
            ChatMeAvatarView(
                name: conv.title,
                avatarUrl: conv.avatarUrl,
                colorHex: conv.avatarColor,
                size: 56,
                isOnline: conv.isOnline,
                isGroup: conv.isGroup
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text(conv.title)
                        .font(.system(size: 16.5, weight: hasUnread ? .bold : .semibold))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .lineLimit(1)

                    if conv.mailRteEnabled {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(ChatMePalette.aquaMint)
                    }

                    if conv.isVerified || conv.peer?.isVerified == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }

                    if conv.streakDays > 0 {
                        Text("🔥\(conv.streakDays)")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(Color(chatMeHex: "#FF5722"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Color(chatMeHex: "#FF5722").opacity(0.14), in: Capsule())
                    }

                    if conv.hasActiveEphemeralMode {
                        Image(systemName: "hourglass")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.violetPulse)
                    }

                    if conv.isReadOnly {
                        Text("Service")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    if conv.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    if vm.scheduledCount(for: conv.id) > 0 {
                        Image(systemName: "clock.badge.checkmark")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.starAmber)
                    }

                    Spacer()

                    Text(ChatMeDateFormatter.shortRelativeTime(from: conv.lastMessageAtUtc))
                        .font(.system(size: 12.5, weight: hasUnread ? .bold : .regular))
                        .foregroundStyle(hasUnread ? ChatMePalette.electricBlue : ChatMePalette.secondaryText(for: colorScheme))
                }

                HStack(spacing: 6) {
                    let savedDraft = vm.draftText(for: conv.id).trimmingCharacters(in: .whitespacesAndNewlines)
                    if let typing = typingFirst {
                        Text(typing.kind == "voice" ? "🎙️ Enregistre un vocal…" : "✍️ En train d'écrire…")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(ChatMePalette.aquaMint)
                            .lineLimit(1)
                    } else if !savedDraft.isEmpty {
                        Text("Brouillon :")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.dangerRed)
                        Text(savedDraft)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .lineLimit(1)
                    } else {
                        if conv.lastSenderId == vm.me.id {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(ChatMePalette.aquaMint)
                        }
                        Text(conv.lastMessagePreview.isEmpty ? "Démarrer la discussion" : conv.lastMessagePreview)
                            .font(.system(size: 14, weight: hasUnread ? .semibold : .regular))
                            .foregroundStyle(hasUnread ? ChatMePalette.primaryText(for: colorScheme) : ChatMePalette.secondaryText(for: colorScheme))
                            .lineLimit(1)
                    }

                    Spacer()

                    if conv.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    }

                    if conv.unreadCount > 0 {
                        Text("\(conv.unreadCount)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(ChatMePalette.electricBlue))
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var emptyConversationsState: some View {
        VStack(spacing: 14) {
            Image(systemName: "bubble.left.and.exclamationmark.bubble.right.fill")
                .font(.system(size: 42))
                .foregroundStyle(ChatMePalette.electricBlue.opacity(0.8))

            Text("Aucune discussion ici")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

            Text("Lancez une conversation avec un ami ou créez un canal avec vos proches.")
                .font(.system(size: 13.5))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                .multilineTextAlignment(.center)

            Button {
                showingNewDirectSheet = true
            } label: {
                Label("Nouvelle discussion", systemImage: "plus.bubble.fill")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(ChatMePalette.brandGradient))
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

// MARK: - Modale Nouvelle Discussion Directe (Aperçu Profil + Statut ChatMe)

public struct NewDirectConversationSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var onConversationReady: (ChatMeConversation) -> Void
    @State private var query: String = ""
    @State private var encryptWithMailRte: Bool = false

    public init(onConversationReady: @escaping (ChatMeConversation) -> Void) {
        self.onConversationReady = onConversationReady
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: $encryptWithMailRte) {
                        Label("Chiffrer avec Cenelis MailRTE", systemImage: "lock.shield.fill")
                            .font(.system(size: 14.5, weight: .semibold))
                    }
                    .tint(ChatMePalette.aquaMint)
                }

                if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section("Comptes Viple") {
                        if vm.isSearchingDirectory {
                            HStack {
                                ProgressView()
                                Text("Recherche…")
                                    .font(.system(size: 13.5))
                            }
                        } else if vm.directoryResults.isEmpty {
                            Text("Aucun compte trouvé pour « \(query) ».")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(vm.directoryResults) { user in
                                userButtonRow(user)
                            }
                        }
                    }
                }

                Section("Vos amis") {
                    ForEach(vm.contacts) { friend in
                        userButtonRow(friend)
                    }
                }
            }
            .navigationTitle("Nouveau message")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Nom, @pseudo ou adresse Viple")
            .onChange(of: query) { _, newVal in
                Task { await vm.searchDirectory(query: newVal) }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    private func userButtonRow(_ user: ChatMeUser) -> some View {
        HStack(spacing: 12) {
            Button {
                Task {
                    if let conv = await vm.startDirectConversation(with: user.id, mailRteEnabled: encryptWithMailRte) {
                        dismiss()
                        onConversationReady(conv)
                    }
                }
            } label: {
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
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text(user.usesChatMe ? "@\(user.handle) · Utilise ChatMe" : "@\(user.handle)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(user.usesChatMe ? ChatMePalette.onlineGreen : .secondary)
                    }
                    Spacer()
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Modale Création d'un Groupe ou d'un Canal (avec Option Cenelis MailRTE `.mrte`)

public struct NewGroupConversationSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public var onGroupCreated: (ChatMeConversation) -> Void

    @State private var kind: String = "group" // "group" | "channel"
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var mailRteEnabled: Bool = false
    @State private var selectedThemeId: String = "viple_cobalt"
    @State private var selectedMemberIds: Set<Int> = []

    public init(onGroupCreated: @escaping (ChatMeConversation) -> Void) {
        self.onGroupCreated = onGroupCreated
    }

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        Text("Groupe").tag("group")
                        Text("Canal").tag("channel")
                    }
                    .pickerStyle(.segmented)

                    TextField(kind == "channel" ? "Nom du canal" : "Nom du groupe", text: $title)
                    TextField("Description (optionnelle)", text: $description)
                } header: {
                    Text(kind == "channel" ? "Nouveau canal" : "Identité du groupe")
                }

                Section {
                    Toggle(isOn: $mailRteEnabled) {
                        VStack(alignment: .leading, spacing: 3) {
                            Label("Chiffrer avec Cenelis MailRTE", systemImage: "lock.shield.fill")
                                .font(.system(size: 14.5, weight: .semibold))
                            Text("Chaque message du canal sera scellé dans un conteneur .mrte.")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(ChatMePalette.aquaMint)
                }

                Section("Couleurs") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(vm.themes) { preset in
                                Button {
                                    selectedThemeId = preset.id
                                } label: {
                                    VStack(spacing: 6) {
                                        Circle()
                                            .fill(preset.bubbleGradient)
                                            .frame(width: 40, height: 40)
                                            .overlay(
                                                Circle().stroke(Color.primary, lineWidth: selectedThemeId == preset.id ? 2.5 : 0)
                                            )
                                        Text(preset.name)
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                }

                Section("Participants (\(selectedMemberIds.count) sélectionné(s))") {
                    if vm.contacts.isEmpty {
                        Text("Ajoutez d'abord un ami depuis l'onglet Contacts.")
                            .font(.system(size: 13.5))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(vm.contacts) { contact in
                            Button {
                                if selectedMemberIds.contains(contact.id) {
                                    selectedMemberIds.remove(contact.id)
                                } else {
                                    selectedMemberIds.insert(contact.id)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ChatMeAvatarView(
                                        name: contact.displayName,
                                        avatarUrl: contact.avatarUrl,
                                        colorHex: contact.avatarColor,
                                        size: 38,
                                        isOnline: contact.isOnline
                                    )
                                    Text(contact.displayName)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: selectedMemberIds.contains(contact.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                        .font(.system(size: 20))
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(kind == "channel" ? "Nouveau canal" : "Nouveau groupe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        Task {
                            if let created = await vm.createGroupConversation(
                                title: title,
                                description: description,
                                themeId: selectedThemeId,
                                memberIds: Array(selectedMemberIds),
                                kind: kind,
                                mailRteEnabled: mailRteEnabled
                            ) {
                                dismiss()
                                onGroupCreated(created)
                            }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(title.trimmingCharacters(in: .whitespaces).count < 2 || (kind == "group" && selectedMemberIds.isEmpty))
                }
            }
        }
    }
}

// MARK: - Modale Note Bulle (60 caractères)

public struct BubbleNoteComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var noteDraft: String = ""
    @State private var emojiDraft: String = "⚡"

    private let quickEmojis = ["⚡", "🔥", "🎧", "☕", "🚀", "🌙", "💼", "🎮"]

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                ZStack(alignment: .top) {
                    ChatMeAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        size: 84,
                        isOnline: true
                    )
                    .padding(.top, 26)

                    Text(noteDraft.isEmpty ? "Partagez une pensée…" : "\(emojiDraft) \(noteDraft)")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(
                            Capsule()
                                .fill(Color(UIColor.secondarySystemBackground))
                                .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                        )
                }
                .padding(.top, 16)

                TextField("Votre note visible par vos amis (60 car. max)", text: $noteDraft)
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(UIColor.secondarySystemBackground)))
                    .onChange(of: noteDraft) { _, val in
                        if val.count > 60 { noteDraft = String(val.prefix(60)) }
                    }

                HStack(spacing: 12) {
                    ForEach(quickEmojis, id: \.self) { em in
                        Button {
                            emojiDraft = em
                        } label: {
                            Text(em)
                                .font(.system(size: 24))
                                .padding(8)
                                .background(
                                    Circle().fill(emojiDraft == em ? ChatMePalette.electricBlue.opacity(0.22) : Color.clear)
                                )
                        }
                    }
                }

                if !vm.me.noteText.isEmpty {
                    Button(role: .destructive) {
                        Task {
                            _ = await vm.updateProfile(noteText: "")
                            dismiss()
                        }
                    } label: {
                        Text("Effacer ma note actuelle")
                            .font(.system(size: 14, weight: .semibold))
                    }
                }

                Spacer()
            }
            .padding(20)
            .navigationTitle("Votre Note")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                noteDraft = vm.me.noteText
                emojiDraft = vm.me.moodEmoji.isEmpty ? "⚡" : vm.me.moodEmoji
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publier") {
                        let finalNote = noteDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                        Task {
                            _ = await vm.updateProfile(
                                moodEmoji: emojiDraft,
                                noteText: finalNote.isEmpty ? "" : "\(emojiDraft) \(finalNote)"
                            )
                            dismiss()
                        }
                    }
                    .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
