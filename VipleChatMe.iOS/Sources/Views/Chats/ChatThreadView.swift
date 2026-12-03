import SwiftUI
import PhotosUI
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Fil de Discussion Temps Réel « Viple ChatMe » (`ChatThreadView.swift` • Swift 6)

public struct ChatThreadView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    public let conversationId: Int

    @State private var draftText: String = ""
    @State private var replyTarget: ChatMeMessage? = nil
    @State private var editingTarget: ChatMeMessage? = nil
    @State private var forwardingTarget: ChatMeMessage? = nil
    @State private var mrteInspectorTarget: ChatMeMessage? = nil
    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var fullScreenImageURL: URL? = nil

    @State private var showingInfoSheet: Bool = false
    @State private var showingPollComposer: Bool = false
    @State private var showingStickerTray: Bool = false
    @State private var showingGifPicker: Bool = false
    @State private var showingShareContactPicker: Bool = false
    @State private var showingConversationSearchSheet: Bool = false
    @State private var sendNextAsPrivateRte: Bool = false
    @State private var pendingScheduleDate: Date? = nil
    @State private var showingSchedulePickerSheet: Bool = false
    @State private var showingScheduledQueueSheet: Bool = false
    @State private var editingScheduledTarget: ChatMeScheduledMessage? = nil

    private let quickReactions = ["❤️", "😂", "😮", "😢", "😡", "👍"]
    private let quickStickers = ["🔥", "🚀", "🎉", "💎", "⚡", "🥳", "🤝", "💯", "🫶", "🌟", "🙌", "😎"]

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    private var activeTheme: ChatMeThemePreset {
        ChatMeThemePreset.resolve(conversation?.themeId ?? "viple_cobalt")
    }

    private var messages: [ChatMeMessage] {
        vm.messagesByConversation[conversationId] ?? []
    }

    private var scheduledMessages: [ChatMeScheduledMessage] {
        vm.scheduledMessagesByConversation[conversationId] ?? []
    }

    public var body: some View {
        ZStack {
            backgroundLayer
                .ignoresSafeArea()

            VStack(spacing: 0) {
                if conversation?.privateRteEnabled == true || (vm.canUsePrivateRte && sendNextAsPrivateRte) {
                    privateRteProtectionBanner
                } else if conversation?.mailRteEnabled == true {
                    mailRteProtectionBanner
                }

                if let pinned = conversation?.pinnedMessage {
                    pinnedMessageBanner(pinned)
                }

                if !scheduledMessages.isEmpty {
                    scheduledQueueSummaryBanner
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(messages) { msg in
                                MessageBubbleRow(
                                    message: msg,
                                    isMine: msg.senderId == vm.me.id,
                                    isGroup: conversation?.isGroup ?? false,
                                    theme: activeTheme,
                                    quickReactions: quickReactions,
                                    onReply: { replyTarget = msg },
                                    onReact: { emoji in
                                        Task { await vm.toggleReaction(messageId: msg.id, emoji: emoji, in: conversationId) }
                                    },
                                    onVotePoll: { optId in
                                        Task { await vm.votePoll(messageId: msg.id, optionId: optId, in: conversationId) }
                                    },
                                    onEdit: {
                                        editingTarget = msg
                                        draftText = msg.body
                                    },
                                    onDelete: {
                                        Task { await vm.deleteMessageForEveryone(messageId: msg.id, in: conversationId) }
                                    },
                                    onStar: {
                                        Task { await vm.toggleStarMessage(messageId: msg.id, in: conversationId) }
                                    },
                                    onPin: {
                                        Task {
                                            await vm.updateConversationSettings(
                                                conversationId: conversationId,
                                                pinnedMessageId: msg.id
                                            )
                                        }
                                    },
                                    onForward: {
                                        forwardingTarget = msg
                                    },
                                    onInspectMrte: {
                                        mrteInspectorTarget = msg
                                    },
                                    onTapImage: { url in
                                        fullScreenImageURL = url
                                    },
                                    onTapLocation: { lat, lon in
                                        if let mapURL = URL(string: "http://maps.apple.com/?ll=\(lat),\(lon)&q=Position") {
                                            openURL(mapURL)
                                        }
                                    }
                                )
                                .id(msg.id)
                            }

                            if !scheduledMessages.isEmpty {
                                HStack(spacing: 8) {
                                    VStack { Divider() }
                                    Label("Envois programmés (\(scheduledMessages.count))", systemImage: "calendar.badge.clock")
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.starAmber)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.14)))
                                    VStack { Divider() }
                                }
                                .padding(.top, 6)

                                ForEach(scheduledMessages) { sched in
                                    ScheduledMessageBubbleCard(
                                        item: sched,
                                        theme: activeTheme,
                                        onSendNow: {
                                            Task { await vm.sendScheduledMessageNow(scheduledId: sched.id, in: conversationId) }
                                        },
                                        onEdit: {
                                            editingScheduledTarget = sched
                                        },
                                        onCancel: {
                                            Task { await vm.cancelScheduledMessage(scheduledId: sched.id, in: conversationId) }
                                        },
                                        onTapImage: { url in
                                            fullScreenImageURL = url
                                        }
                                    )
                                    .id("sched_\(sched.id)")
                                }
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 14)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: messages.last?.id) { _, lastId in
                        if let lastId {
                            withAnimation(.easeOut(duration: 0.24)) {
                                proxy.scrollTo(lastId, anchor: .bottom)
                            }
                        }
                    }
                    .onChange(of: scheduledMessages.last?.id) { _, lastSchedId in
                        if let lastSchedId {
                            withAnimation(.easeOut(duration: 0.24)) {
                                proxy.scrollTo("sched_\(lastSchedId)", anchor: .bottom)
                            }
                        }
                    }
                    .onAppear {
                        if let lastId = messages.last?.id {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }

                if showingStickerTray {
                    stickerQuickTray
                }

                composerContainer
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                headerTitleButton
            }

            ToolbarItemGroup(placement: .topBarTrailing) {
                if let peer = conversation?.peer {
                    Button {
                        Task { await vm.startCall(with: peer, isVideo: false) }
                    } label: {
                        Image(systemName: "phone.fill")
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(activeTheme.primaryColor)
                    }

                    Button {
                        Task { await vm.startCall(with: peer, isVideo: true) }
                    } label: {
                        Image(systemName: "video.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(activeTheme.primaryColor)
                    }
                }

                if !scheduledMessages.isEmpty {
                    Button {
                        showingScheduledQueueSheet = true
                    } label: {
                        Image(systemName: "clock.badge.checkmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(ChatMePalette.starAmber)
                    }
                }

                Button {
                    showingConversationSearchSheet = true
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                }
            }
        }
        .onAppear {
            vm.activeOpenConversationId = conversationId
        }
        .task(id: conversationId) {
            vm.activeOpenConversationId = conversationId
            ChatMeAPIClient.shared.ensureWebSocketConnected()
            await vm.loadMessages(for: conversationId)

            // Boucle temps réel légère (toutes les 2,5 s tant qu'on est dans la discussion/le canal au premier plan)
            // afin que tout nouveau message envoyé apparaisse instantanément sans jamais avoir à quitter la conversation.
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                guard !Task.isCancelled else { break }
                guard scenePhase == .active, vm.activeOpenConversationId == conversationId else { continue }
                ChatMeAPIClient.shared.ensureWebSocketConnected()
                await vm.pollOpenConversationMessages(for: conversationId)
            }
        }
        .onChange(of: vm.conversationRefreshNonce) { _, _ in
            guard vm.activeOpenConversationId == conversationId else { return }
            ChatMeAPIClient.shared.ensureWebSocketConnected()
            Task { await vm.pollOpenConversationMessages(for: conversationId) }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active && vm.activeOpenConversationId == conversationId {
                ChatMeAPIClient.shared.ensureWebSocketConnected()
                Task { await vm.pollOpenConversationMessages(for: conversationId) }
            }
        }
        .onDisappear {
            if vm.activeOpenConversationId == conversationId {
                vm.activeOpenConversationId = nil
            }
            vm.notifyTyping(in: conversationId, active: false)
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                await handlePickedPhotoOrVideoItem(newItem)
                selectedPhotoItem = nil
            }
        }
        .sheet(isPresented: $showingInfoSheet) {
            if let conv = conversation {
                ConversationInfoSheet(conversation: conv)
                    .environmentObject(vm)
            }
        }
        .sheet(isPresented: $showingGifPicker) {
            GifPickerSheet(conversationId: conversationId, replyToId: replyTarget?.id)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingConversationSearchSheet) {
            ConversationSearchSheet(conversationId: conversationId) { selectedURL in
                fullScreenImageURL = selectedURL
            }
            .environmentObject(vm)
            .environmentObject(audio)
        }
        .sheet(isPresented: $showingPollComposer) {
            PollComposerSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingShareContactPicker) {
            ShareContactPickerSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(item: $forwardingTarget) { msgToForward in
            ForwardMessageTargetSheet(message: msgToForward)
                .environmentObject(vm)
        }
        .sheet(item: $mrteInspectorTarget) { mrteMsg in
            MrteContainerInspectorSheet(message: mrteMsg)
        }
        .sheet(isPresented: $showingSchedulePickerSheet) {
            ScheduleMessageComposerSheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion",
                initialText: draftText,
                initialDate: pendingScheduleDate,
                replyTarget: replyTarget,
                usePrivateRte: vm.canUsePrivateRte && (sendNextAsPrivateRte || conversation?.privateRteEnabled == true),
                onScheduledImmediately: {
                    draftText = ""
                    replyTarget = nil
                    pendingScheduleDate = nil
                },
                onSelectDateForComposer: { chosenDate, updatedDraft in
                    pendingScheduleDate = chosenDate
                    if !updatedDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        draftText = updatedDraft
                    }
                }
            )
            .environmentObject(vm)
        }
        .sheet(isPresented: $showingScheduledQueueSheet) {
            ScheduledMessagesQueueSheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion",
                onRequestNewScheduled: {
                    showingScheduledQueueSheet = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        showingSchedulePickerSheet = true
                    }
                },
                onEditScheduled: { item in
                    showingScheduledQueueSheet = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        editingScheduledTarget = item
                    }
                }
            )
            .environmentObject(vm)
        }
        .sheet(item: $editingScheduledTarget) { schedItem in
            EditScheduledMessageSheet(item: schedItem)
                .environmentObject(vm)
        }
        .fullScreenCover(isPresented: Binding(
            get: { fullScreenImageURL != nil },
            set: { if !$0 { fullScreenImageURL = nil } }
        )) {
            if let imgURL = fullScreenImageURL {
                FullScreenPhotoViewer(url: imgURL) {
                    fullScreenImageURL = nil
                }
            }
        }
    }

    // MARK: - Envoi Propre Photo / GIF / Vidéo sans Erreur 500

    private func handlePickedPhotoOrVideoItem(_ item: PhotosPickerItem) async {
        let caption = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let replyId = replyTarget?.id
        let activeSchedDate: Date? = {
            if let d = pendingScheduleDate, d > Date().addingTimeInterval(10) { return d }
            return nil
        }()
        let types = item.supportedContentTypes
        let isMovie = types.contains(where: { $0.conforms(to: .movie) || $0.conforms(to: .video) })
        let isGif = types.contains(where: { $0.conforms(to: .gif) })

        if isMovie {
            if let movie = try? await item.loadTransferable(type: ChatMeMovieFileTransferable.self),
               let data = try? Data(contentsOf: movie.fileURL),
               !data.isEmpty {
                let ext = movie.fileURL.pathExtension.lowercased()
                let mime = ext == "mov" ? "video/quicktime" : "video/mp4"
                let fname = "video_\(Int(Date().timeIntervalSince1970)).\(ext.isEmpty ? "mp4" : ext)"
                if let schedDate = activeSchedDate {
                    await vm.schedulePhotoOrVideo(
                        data: data,
                        fileName: fname,
                        mimeType: mime,
                        explicitKind: "video",
                        caption: caption,
                        at: schedDate,
                        in: conversationId,
                        replyToId: replyId
                    )
                } else {
                    await vm.sendPhotoOrVideo(
                        data: data,
                        fileName: fname,
                        mimeType: mime,
                        explicitKind: "video",
                        caption: caption,
                        in: conversationId,
                        replyToId: replyId
                    )
                }
                try? FileManager.default.removeItem(at: movie.fileURL)
                draftText = ""
                replyTarget = nil
                pendingScheduleDate = nil
                return
            }
        }

        if let rawData = try? await item.loadTransferable(type: Data.self), !rawData.isEmpty {
            let hasGifHeader = rawData.count >= 4 && String(data: rawData.prefix(3), encoding: .ascii) == "GIF"
            if isGif || hasGifHeader {
                let fname = "gif_\(Int(Date().timeIntervalSince1970)).gif"
                if let schedDate = activeSchedDate {
                    await vm.schedulePhotoOrVideo(
                        data: rawData,
                        fileName: fname,
                        mimeType: "image/gif",
                        explicitKind: "gif",
                        caption: caption,
                        at: schedDate,
                        in: conversationId,
                        replyToId: replyId
                    )
                } else {
                    await vm.sendPhotoOrVideo(
                        data: rawData,
                        fileName: fname,
                        mimeType: "image/gif",
                        explicitKind: "gif",
                        caption: caption,
                        in: conversationId,
                        replyToId: replyId
                    )
                }
            } else {
                #if canImport(UIKit)
                let normalizedData = UIImage(data: rawData)?.jpegData(compressionQuality: 0.88) ?? rawData
                #else
                let normalizedData = rawData
                #endif
                let fname = "photo_\(Int(Date().timeIntervalSince1970)).jpg"
                if let schedDate = activeSchedDate {
                    await vm.schedulePhotoOrVideo(
                        data: normalizedData,
                        fileName: fname,
                        mimeType: "image/jpeg",
                        explicitKind: "image",
                        caption: caption,
                        at: schedDate,
                        in: conversationId,
                        replyToId: replyId
                    )
                } else {
                    await vm.sendPhotoOrVideo(
                        data: normalizedData,
                        fileName: fname,
                        mimeType: "image/jpeg",
                        explicitKind: "image",
                        caption: caption,
                        in: conversationId,
                        replyToId: replyId
                    )
                }
            }
            draftText = ""
            replyTarget = nil
            pendingScheduleDate = nil
        }
    }

    // MARK: - Fond (avec Photo d'Arrière-Plan Personnalisée) & Bandeau Cenelis MailRTE

    private var backgroundLayer: some View {
        GeometryReader { geo in
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                if colorScheme == .dark {
                    activeTheme.tintBackgroundColor.opacity(0.42)
                } else {
                    activeTheme.primaryColor.opacity(0.04)
                }

                if let wp = conversation?.wallpaperUrl, !wp.isEmpty,
                   let wpURL = ChatMeAPIClient.shared.resolveMediaURL(wp) {
                    AsyncImage(url: wpURL) { phase in
                        if case .success(let img) = phase {
                            img.resizable()
                                .scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .clipped()
                                .overlay(
                                    Color.black.opacity(colorScheme == .dark ? 0.38 : 0.16)
                                )
                        }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private var privateRteProtectionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "key.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color(chatMeHex: "#10B981"))
            Text("Cenelis PrivateRTE actif · Aucune clé détenue par Cenelis")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            Spacer()
            if sendNextAsPrivateRte && conversation?.privateRteEnabled != true {
                Button {
                    sendNextAsPrivateRte = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(Color(chatMeHex: "#10B981").opacity(0.15))
    }

    private var mailRteProtectionBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(ChatMePalette.aquaMint)
            Text("Chiffré avec Cenelis MailRTE 1.2 · Double Ratchet actif")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(ChatMePalette.aquaMint.opacity(0.14))
    }

    private var headerTitleButton: some View {
        Button {
            showingInfoSheet = true
        } label: {
            HStack(spacing: 9) {
                ChatMeAvatarView(
                    name: conversation?.title ?? "Discussion",
                    avatarUrl: conversation?.avatarUrl ?? "",
                    colorHex: conversation?.avatarColor ?? "#1A66FF",
                    size: 34,
                    isOnline: conversation?.isOnline ?? false,
                    isGroup: conversation?.isGroup ?? false
                )

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(conversation?.title ?? "Discussion")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .lineLimit(1)

                        if conversation?.mailRteEnabled == true {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(ChatMePalette.aquaMint)
                        }

                        if conversation?.peer?.isVerified == true {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                    }

                    Text(headerSubtitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(headerSubtitleIsActive ? ChatMePalette.aquaMint : ChatMePalette.secondaryText(for: colorScheme))
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var headerSubtitleIsActive: Bool {
        if let conv = conversation {
            return !conv.typingUsers.isEmpty || conv.isOnline
        }
        return false
    }

    private var headerSubtitle: String {
        guard let conv = conversation else { return "" }
        if let t = conv.typingUsers.first {
            return t.kind == "voice" ? "Enregistre un vocal…" : "En train d'écrire…"
        }
        if conv.isChannel {
            return "Canal · \(conv.members.count) membre(s)"
        }
        if conv.isGroup {
            return "\(conv.members.count) participants · toucher pour infos"
        }
        if conv.peer?.handle == "chatme" {
            return "Compte officiel @chatme"
        }
        if conv.isOnline {
            return "En ligne"
        }
        if conv.peer?.usesChatMe == true,
           let seen = conv.peer?.lastSeenUtc,
           let realSeen = ChatMeDateFormatter.realSyncedLastSeenText(from: seen) {
            return realSeen
        }
        return ""
    }

    private var scheduledQueueSummaryBanner: some View {
        Button {
            showingScheduledQueueSheet = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.starAmber)

                VStack(alignment: .leading, spacing: 1) {
                    Text(scheduledMessages.count == 1
                         ? "1 message programmé en attente"
                         : "\(scheduledMessages.count) messages programmés en attente")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    if let next = scheduledMessages.first {
                        Text("Prochain envoi : \(ChatMeDateFormatter.scheduledSummaryText(from: next.scheduledForUtc))")
                            .font(.system(size: 11))
                            .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                            .lineLimit(1)
                    }
                }

                Spacer()

                Text("Gérer")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.starAmber)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(ChatMePalette.starAmber.opacity(0.16)))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(ChatMePalette.cardBackground(for: colorScheme).opacity(0.96))
        }
        .buttonStyle(.plain)
    }

    private func pinnedMessageBanner(_ pinned: ChatMePinnedMessageSummary) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "pin.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(activeTheme.primaryColor)

            VStack(alignment: .leading, spacing: 1) {
                Text("Message épinglé")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(activeTheme.primaryColor)
                Text(pinned.body.isEmpty ? "Média épinglé" : pinned.body)
                    .font(.system(size: 12.5))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    .lineLimit(1)
            }

            Spacer()

            Button {
                Task {
                    await vm.updateConversationSettings(conversationId: conversationId, clearPinned: true)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ChatMePalette.cardBackground(for: colorScheme).opacity(0.95))
    }

    private var stickerQuickTray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(quickStickers, id: \.self) { st in
                    Button {
                        showingStickerTray = false
                        Task { await vm.sendSticker(st, in: conversationId) }
                    } label: {
                        Text(st)
                            .font(.system(size: 34))
                            .padding(6)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(ChatMePalette.cardBackground(for: colorScheme))
    }

    // MARK: - Barre de Rédaction (Photos/Vidéos, GIFs, Vocaux .m4a, Sondages)

    private var composerContainer: some View {
        VStack(spacing: 0) {
            if let rep = replyTarget {
                HStack(spacing: 10) {
                    Rectangle()
                        .fill(activeTheme.primaryColor)
                        .frame(width: 3.5, height: 34)
                        .clipShape(Capsule())

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Répondre à \(rep.senderName)")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(activeTheme.primaryColor)
                        Text(rep.body.isEmpty ? "Média" : rep.body)
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Button { replyTarget = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(ChatMePalette.cardBackground(for: colorScheme))
            }

            if let editMsg = editingTarget {
                HStack(spacing: 10) {
                    Image(systemName: "pencil.circle.fill")
                        .foregroundStyle(.orange)
                    Text("Modification : \(editMsg.body)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        editingTarget = nil
                        draftText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(ChatMePalette.cardBackground(for: colorScheme))
            }

            if let schedDate = pendingScheduleDate, editingTarget == nil {
                HStack(spacing: 10) {
                    Image(systemName: "calendar.badge.clock")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ChatMePalette.starAmber)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Envoi programmé activé")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(ChatMePalette.starAmber)
                        Text(ChatMeDateFormatter.scheduledSummaryText(for: schedDate))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                    }
                    Spacer()
                    Button {
                        showingSchedulePickerSheet = true
                    } label: {
                        Text("Modifier")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(activeTheme.primaryColor)
                    }
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            pendingScheduleDate = nil
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(ChatMePalette.starAmber.opacity(0.12))
            }

            if audio.isRecording {
                voiceRecordingActiveBar
            } else {
                standardInputBar
            }
        }
        .background(ChatMePalette.cardBackground(for: colorScheme))
    }

    private var voiceRecordingActiveBar: some View {
        HStack(spacing: 12) {
            Button {
                audio.cancelRecording()
                vm.notifyTyping(in: conversationId, kind: "voice", active: false)
            } label: {
                Image(systemName: "trash.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(ChatMePalette.dangerRed)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(ChatMePalette.dangerRed.opacity(0.14)))
            }

            HStack(spacing: 8) {
                Circle()
                    .fill(ChatMePalette.dangerRed)
                    .frame(width: 9, height: 9)
                Text(ChatMeDateFormatter.durationLabel(seconds: audio.recordingElapsed))
                    .font(.system(size: 14.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
            }

            ChatMeWaveformBarsView(
                samples: audio.liveWaveformSamples,
                progress: 1.0,
                activeColor: activeTheme.primaryColor,
                inactiveColor: activeTheme.primaryColor.opacity(0.35)
            )
            .frame(maxWidth: .infinity, maxHeight: 28)

            Button {
                vm.notifyTyping(in: conversationId, kind: "voice", active: false)
                if let result = audio.finishRecording() {
                    let replyId = replyTarget?.id
                    replyTarget = nil
                    Task {
                        await vm.sendVoiceMessage(
                            data: result.data,
                            duration: result.duration,
                            waveform: result.waveform,
                            in: conversationId,
                            replyToId: replyId
                        )
                    }
                }
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(activeTheme.bubbleGradient))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var standardInputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Menu {
                Button {
                    showingSchedulePickerSheet = true
                } label: {
                    Label("Envoyer plus tard…", systemImage: "calendar.badge.clock")
                }

                if !scheduledMessages.isEmpty {
                    Button {
                        showingScheduledQueueSheet = true
                    } label: {
                        Label("Messages programmés (\(scheduledMessages.count))", systemImage: "clock.badge.checkmark")
                    }
                }

                Divider()

                Button {
                    showingGifPicker = true
                } label: {
                    Label("Envoyer un GIF animé", systemImage: "sparkles.tv.fill")
                }

                Button {
                    showingPollComposer = true
                } label: {
                    Label("Créer un sondage", systemImage: "chart.bar.doc.horizontal.fill")
                }

                Button {
                    Task {
                        await vm.sendLocation(
                            latitude: 48.8566,
                            longitude: 2.3522,
                            label: "Position actuelle partagée",
                            in: conversationId
                        )
                    }
                } label: {
                    Label("Partager ma position", systemImage: "location.fill")
                }

                Button {
                    showingShareContactPicker = true
                } label: {
                    Label("Partager un contact", systemImage: "person.crop.rectangle.fill")
                }

                if vm.canUsePrivateRte {
                    Divider()
                    Button {
                        sendNextAsPrivateRte.toggle()
                        ChatMeHaptics.light()
                    } label: {
                        Label(
                            (sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
                                ? "Envoyer en PrivateRTE (actif)"
                                : "Envoyer en PrivateRTE",
                            systemImage: "key.fill"
                        )
                    }
                }
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(activeTheme.primaryColor)
                    .padding(.bottom, 3)
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .any(of: [.images, .videos])) {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(activeTheme.primaryColor)
                    .padding(.bottom, 6)
            }

            Button {
                showingGifPicker = true
            } label: {
                Text("GIF")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(activeTheme.primaryColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(activeTheme.primaryColor, lineWidth: 1.5)
                    )
                    .padding(.bottom, 5)
            }

            HStack(alignment: .bottom, spacing: 6) {
                TextField("Message…", text: $draftText, axis: .vertical)
                    .lineLimit(1...5)
                    .font(.system(size: 15.5))
                    .padding(.vertical, 8)
                    .padding(.leading, 12)
                    .onChange(of: draftText) { _, newValue in
                        let hasText = !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        vm.notifyTyping(in: conversationId, kind: "typing", active: hasText)
                    }

                if editingTarget == nil {
                    Button {
                        ChatMeHaptics.light()
                        showingSchedulePickerSheet = true
                    } label: {
                        Image(systemName: pendingScheduleDate != nil ? "clock.badge.checkmark.fill" : "calendar.badge.clock")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(pendingScheduleDate != nil ? ChatMePalette.starAmber : activeTheme.primaryColor.opacity(0.88))
                            .padding(.bottom, 7)
                    }
                }

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        showingStickerTray.toggle()
                    }
                } label: {
                    Image(systemName: showingStickerTray ? "face.smiling.inverse" : "face.smiling")
                        .font(.system(size: 19))
                        .foregroundStyle(activeTheme.primaryColor)
                        .padding(.trailing, 9)
                        .padding(.bottom, 7)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(ChatMePalette.subtleFill(for: colorScheme))
            )

            if !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    submitTextOrEdit()
                } label: {
                    Image(systemName: editingTarget != nil
                          ? "checkmark"
                          : (pendingScheduleDate != nil ? "clock.arrow.circlepath" : "paperplane.fill"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(
                            Circle().fill(
                                pendingScheduleDate != nil && editingTarget == nil
                                    ? AnyShapeStyle(LinearGradient(colors: [ChatMePalette.starAmber, Color(chatMeHex: "#F97316")], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    : AnyShapeStyle(activeTheme.bubbleGradient)
                            )
                        )
                }
                .contextMenu {
                    if editingTarget == nil {
                        Button {
                            submitTextOrEdit(forceImmediate: true)
                        } label: {
                            Label("Envoyer maintenant", systemImage: "paperplane.fill")
                        }
                        Button {
                            showingSchedulePickerSheet = true
                        } label: {
                            Label("Envoyer plus tard…", systemImage: "calendar.badge.clock")
                        }
                    }
                }
            } else {
                Button {
                    Task {
                        let started = await audio.startRecording()
                        if started {
                            vm.notifyTyping(in: conversationId, kind: "voice", active: true)
                        } else {
                            vm.showToast("Autorisez le microphone dans les Réglages de l'iPhone.")
                        }
                    }
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(activeTheme.bubbleGradient))
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
    }

    private func submitTextOrEdit(forceImmediate: Bool = false) {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        if let editMsg = editingTarget {
            draftText = ""
            editingTarget = nil
            Task { await vm.editMessage(messageId: editMsg.id, newBody: text, in: conversationId) }
        } else if !forceImmediate, let schedDate = pendingScheduleDate {
            if schedDate <= Date().addingTimeInterval(5) {
                vm.showToast("Choisissez une heure future pour l'envoi programmé.")
                showingSchedulePickerSheet = true
                return
            }
            let replyId = replyTarget?.id
            let usePrte = vm.canUsePrivateRte && (sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
            draftText = ""
            replyTarget = nil
            pendingScheduleDate = nil
            Task {
                _ = await vm.scheduleText(
                    text,
                    at: schedDate,
                    in: conversationId,
                    replyToId: replyId,
                    usePrivateRte: usePrte
                )
            }
        } else {
            let replyId = replyTarget?.id
            let usePrte = vm.canUsePrivateRte && (sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
            draftText = ""
            replyTarget = nil
            pendingScheduleDate = nil
            Task { await vm.sendText(text, in: conversationId, replyToId: replyId, usePrivateRte: usePrte) }
        }
    }
}

// MARK: - Bulle de Message Riche (GIF Animé, Vidéo, Vocal, MailRTE `.mrte`, Réactions)

private struct MessageBubbleRow: View {
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let message: ChatMeMessage
    let isMine: Bool
    let isGroup: Bool
    let theme: ChatMeThemePreset
    let quickReactions: [String]
    let onReply: () -> Void
    let onReact: (String) -> Void
    let onVotePoll: (String) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onStar: () -> Void
    let onPin: () -> Void
    let onForward: () -> Void
    let onInspectMrte: () -> Void
    let onTapImage: (URL) -> Void
    let onTapLocation: (Double, Double) -> Void

    @State private var swipeOffset: CGFloat = 0
    @State private var showHorizontalReactionsBar: Bool = false

    private var horizontalReactionPickerBar: some View {
        HStack(spacing: 10) {
            ForEach(quickReactions, id: \.self) { em in
                let isSelected = message.reactions.contains(where: { $0.emoji == em && $0.reactedByMe })
                Button {
                    ChatMeHaptics.light()
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                        showHorizontalReactionsBar = false
                    }
                    onReact(em)
                } label: {
                    Text(em)
                        .font(.system(size: 23))
                        .padding(6)
                        .background(
                            Circle()
                                .fill(isSelected ? theme.primaryColor.opacity(0.24) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
            }

            Button {
                withAnimation(.easeOut(duration: 0.18)) {
                    showHorizontalReactionsBar = false
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().stroke(Color.primary.opacity(0.12), lineWidth: 1))
                .shadow(color: .black.opacity(0.16), radius: 10, y: 4)
        )
        .transition(.scale(scale: 0.86, anchor: isMine ? .bottomTrailing : .bottomLeading).combined(with: .opacity))
    }

    var body: some View {
        if message.kind == "system" || message.kind == "call" {
            centeredPill
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                if isMine { Spacer(minLength: 36) }

                if !isMine && isGroup {
                    ChatMeAvatarView(
                        name: message.senderName,
                        avatarUrl: message.senderAvatarUrl,
                        colorHex: message.senderAvatarColor,
                        size: 28
                    )
                }

                VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                    if !isMine && isGroup {
                        Text(message.senderName)
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(theme.primaryColor)
                            .padding(.leading, 6)
                    }

                    if showHorizontalReactionsBar && !message.deletedForEveryone {
                        horizontalReactionPickerBar
                    }

                    HStack(alignment: .bottom, spacing: 6) {
                        if isMine && !message.deletedForEveryone {
                            Button {
                                ChatMeHaptics.light()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                    showHorizontalReactionsBar.toggle()
                                }
                            } label: {
                                Image(systemName: "face.smiling")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.secondary.opacity(0.75))
                                    .padding(4)
                            }
                            .buttonStyle(.plain)
                        }

                        bubbleBody
                            .onTapGesture(count: 2) {
                                guard !message.deletedForEveryone else { return }
                                ChatMeHaptics.light()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                    showHorizontalReactionsBar.toggle()
                                }
                            }
                            .contextMenu {
                                ControlGroup {
                                    ForEach(quickReactions.prefix(4), id: \.self) { em in
                                        Button {
                                            onReact(em)
                                        } label: {
                                            Text(em)
                                        }
                                    }
                                    Button {
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                            showHorizontalReactionsBar = true
                                        }
                                    } label: {
                                        Image(systemName: "face.smiling")
                                    }
                                }
                                .controlGroupStyle(.compactMenu)

                                Section("Actions") {
                                    Button {
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                            showHorizontalReactionsBar = true
                                        }
                                    } label: {
                                        Label("Réagir avec un emoji", systemImage: "face.smiling")
                                    }
                                    Button { onReply() } label: { Label("Répondre", systemImage: "arrowshape.turn.up.left.fill") }
                                    if !message.body.isEmpty && !message.deletedForEveryone {
                                        Button {
                                            #if canImport(UIKit)
                                            UIPasteboard.general.string = message.body
                                            #endif
                                        } label: {
                                            Label("Copier", systemImage: "doc.on.doc")
                                        }
                                    }
                                    if message.isMailRteEncrypted {
                                        Button {
                                            onInspectMrte()
                                        } label: {
                                            Label("Conteneur sécurisé (.mrte)", systemImage: "lock.shield.fill")
                                        }
                                    }
                                    Button { onStar() } label: {
                                        Label(message.isStarred ? "Retirer des importants" : "Marquer important", systemImage: message.isStarred ? "star.slash.fill" : "star.fill")
                                    }
                                    Button { onPin() } label: { Label("Épingler dans la discussion", systemImage: "pin.fill") }
                                    Button { onForward() } label: { Label("Transférer", systemImage: "arrowshape.turn.up.right.fill") }
                                    if isMine && message.kind == "text" && !message.deletedForEveryone {
                                        Button { onEdit() } label: { Label("Modifier", systemImage: "pencil") }
                                    }
                                    if isMine && !message.deletedForEveryone {
                                        Button(role: .destructive) { onDelete() } label: {
                                            Label("Retirer pour tout le monde", systemImage: "trash.fill")
                                        }
                                    }
                                }
                            }

                        if !isMine && !message.deletedForEveryone {
                            Button {
                                ChatMeHaptics.light()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                    showHorizontalReactionsBar.toggle()
                                }
                            } label: {
                                Image(systemName: "face.smiling")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.secondary.opacity(0.75))
                                    .padding(4)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !message.reactions.isEmpty {
                        reactionsCapsules
                    }

                    metadataFooter
                }
                .offset(x: swipeOffset)
                .gesture(
                    DragGesture(minimumDistance: 18)
                        .onChanged { val in
                            if val.translation.width > 0 && val.translation.width < 68 {
                                swipeOffset = val.translation.width
                            }
                        }
                        .onEnded { val in
                            if val.translation.width > 46 {
                                ChatMeHaptics.light()
                                onReply()
                            }
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                                swipeOffset = 0
                            }
                        }
                )

                if !isMine { Spacer(minLength: 42) }
            }
        }
    }

    private var centeredPill: some View {
        HStack {
            Spacer()
            Text(message.body)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
            Spacer()
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var bubbleBody: some View {
        if message.kind == "sticker" && !message.deletedForEveryone {
            Text(message.body)
                .font(.system(size: 56))
                .padding(4)
        } else {
            VStack(alignment: .leading, spacing: 7) {
                if !message.forwardedFromName.isEmpty && !message.deletedForEveryone {
                    HStack(spacing: 4) {
                        Image(systemName: "arrowshape.turn.up.right.fill")
                            .font(.system(size: 10))
                        Text("Transféré de \(message.forwardedFromName)")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(isMine ? .white.opacity(0.82) : .secondary)
                }

                if let reply = message.replyTo, !message.deletedForEveryone {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(reply.senderName)
                            .font(.system(size: 11.5, weight: .bold))
                        Text(reply.snippet)
                            .font(.system(size: 12))
                            .lineLimit(2)
                            .opacity(0.88)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isMine ? Color.black.opacity(0.18) : Color.primary.opacity(0.06))
                    )
                }

                switch message.kind {
                case "deleted":
                    HStack(spacing: 6) {
                        Image(systemName: "nosign")
                            .font(.system(size: 13))
                        Text("Ce message a été retiré")
                            .italic()
                            .font(.system(size: 14))
                    }
                    .opacity(0.75)

                case "gif":
                    if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                        #if canImport(UIKit)
                        AnimatedGIFView(url: url)
                            .frame(width: 224, height: 168)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        #else
                        AsyncImage(url: url)
                            .frame(width: 224, height: 168)
                        #endif
                    }
                    if !message.body.isEmpty {
                        Text(message.body)
                            .font(.system(size: 15))
                    }

                case "video":
                    if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                        ChatVideoBubbleView(url: url)
                    }
                    if !message.body.isEmpty {
                        Text(message.body)
                            .font(.system(size: 15))
                    }

                case "image":
                    if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                        Button {
                            onTapImage(url)
                        } label: {
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let img):
                                    img
                                        .resizable()
                                        .scaledToFill()
                                        .frame(maxWidth: 240, maxHeight: 260)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                default:
                                    RoundedRectangle(cornerRadius: 14)
                                        .fill(Color.black.opacity(0.15))
                                        .frame(width: 210, height: 150)
                                        .overlay(ProgressView().tint(.white))
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if !message.body.isEmpty {
                        Text(message.body)
                            .font(.system(size: 15))
                    }

                case "voice":
                    voiceNoteContent

                case "poll":
                    if let poll = message.poll {
                        pollContent(poll)
                    }

                case "location":
                    Button {
                        if let lat = message.latitude, let lon = message.longitude {
                            onTapLocation(lat, lon)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "map.fill")
                                .font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(message.locationLabel.isEmpty ? "Position partagée" : message.locationLabel)
                                    .font(.system(size: 14.5, weight: .bold))
                                Text("Ouvrir dans Plans →")
                                    .font(.system(size: 12))
                                    .opacity(0.85)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                case "contact":
                    if let c = message.sharedContact {
                        HStack(spacing: 10) {
                            ChatMeAvatarView(name: c.displayName, avatarUrl: c.avatarUrl, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.displayName)
                                    .font(.system(size: 14.5, weight: .bold))
                                Text("@\(c.handle) · \(c.vipleMail)")
                                    .font(.system(size: 12))
                                    .opacity(0.85)
                            }
                        }
                    }

                default:
                    Text(message.body)
                        .font(.system(size: 15.5))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(isMine ? Color.white : ChatMePalette.primaryText(for: colorScheme))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .fill(isMine ? AnyShapeStyle(theme.bubbleGradient) : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
            )
        }
    }

    private var voiceNoteContent: some View {
        let isThisPlaying = audio.playingMessageId == message.id && audio.isPlayingAudio
        let prog = audio.playingMessageId == message.id ? audio.playbackProgress : 0.0

        return HStack(spacing: 10) {
            Button {
                Task { await audio.togglePlayback(for: message) }
            } label: {
                Image(systemName: isThisPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isMine ? theme.primaryColor : .white)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isMine ? Color.white : theme.primaryColor))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                ChatMeWaveformBarsView(
                    samples: message.waveform,
                    progress: prog,
                    activeColor: isMine ? .white : theme.primaryColor,
                    inactiveColor: isMine ? .white.opacity(0.38) : theme.primaryColor.opacity(0.32)
                )
                Text(ChatMeDateFormatter.durationLabel(seconds: message.durationSeconds))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .opacity(0.82)
            }

            Button {
                audio.cyclePlaybackRate()
            } label: {
                Text(String(format: "%.1gx", audio.playbackRate))
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.black.opacity(0.2)))
            }
            .buttonStyle(.plain)
        }
    }

    private func pollContent(_ poll: ChatMePollData) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.fill")
                Text(poll.question)
                    .font(.system(size: 15, weight: .bold))
            }

            ForEach(poll.options) { opt in
                let pct = poll.totalVotes > 0 ? Double(opt.votes) / Double(poll.totalVotes) : 0
                Button {
                    onVotePoll(opt.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: opt.votedByMe ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 14, weight: .bold))
                            Text(opt.text)
                                .font(.system(size: 13.5, weight: .semibold))
                            Spacer()
                            Text("\(opt.votes)")
                                .font(.system(size: 12, weight: .bold))
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.22))
                                Capsule()
                                    .fill(isMine ? Color.white : theme.primaryColor)
                                    .frame(width: max(4, geo.size.width * pct))
                            }
                        }
                        .frame(height: 5)
                    }
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }

            Text("\(poll.totalVotes) vote(s)")
                .font(.system(size: 11))
                .opacity(0.8)
        }
        .frame(minWidth: 210)
    }

    private var reactionsCapsules: some View {
        HStack(spacing: 4) {
            ForEach(message.reactions, id: \.emoji) { rx in
                Button {
                    onReact(rx.emoji)
                } label: {
                    HStack(spacing: 3) {
                        Text(rx.emoji)
                            .font(.system(size: 12.5))
                        if rx.count > 1 {
                            Text("\(rx.count)")
                                .font(.system(size: 11, weight: .bold))
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(rx.reactedByMe ? theme.primaryColor.opacity(0.22) : ChatMePalette.cardBackground(for: colorScheme))
                            .overlay(Capsule().stroke(Color.primary.opacity(0.1), lineWidth: 1))
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var metadataFooter: some View {
        HStack(spacing: 4) {
            if message.isMailRteEncrypted {
                Button {
                    onInspectMrte()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 9.5))
                        Text(".mrte")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(ChatMePalette.aquaMint)
                }
                .buttonStyle(.plain)
            }
            if message.isStarred {
                Image(systemName: "star.fill")
                    .font(.system(size: 9.5))
                    .foregroundStyle(ChatMePalette.starAmber)
            }
            if !message.editedAtUtc.isEmpty && !message.deletedForEveryone {
                Text("Modifié ·")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Text(ChatMeDateFormatter.messageClockTime(from: message.createdAtUtc))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)

            if isMine {
                HStack(spacing: -3) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9.5, weight: .bold))
                    if message.receiptState == "delivered" || message.receiptState == "read" {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9.5, weight: .bold))
                    }
                }
                .foregroundStyle(message.receiptState == "read" ? ChatMePalette.aquaMint : .secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}

// MARK: - Modales Auxiliaires (Sondage, Partage Contact, Transfert, Visionneuse Plein Écran)

private struct PollComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    let conversationId: Int
    @State private var question: String = ""
    @State private var options: [String] = ["", ""]
    @State private var allowMultiple: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Posez votre question…", text: $question)
                }
                Section("Options") {
                    ForEach(options.indices, id: \.self) { idx in
                        TextField("Choix \(idx + 1)", text: $options[idx])
                    }
                    if options.count < 6 {
                        Button {
                            options.append("")
                        } label: {
                            Label("Ajouter un choix", systemImage: "plus.circle.fill")
                        }
                    }
                }
                Section {
                    Toggle("Autoriser plusieurs réponses", isOn: $allowMultiple)
                }
            }
            .navigationTitle("Nouveau sondage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Envoyer") {
                        let validOpts = options.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        Task {
                            await vm.sendPoll(
                                question: question,
                                options: validOpts,
                                allowMultiple: allowMultiple,
                                in: conversationId
                            )
                            dismiss()
                        }
                    }
                    .fontWeight(.bold)
                    .disabled(question.trimmingCharacters(in: .whitespaces).isEmpty || options.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count < 2)
                }
            }
        }
    }
}

private struct ShareContactPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    let conversationId: Int

    var body: some View {
        NavigationStack {
            List(vm.contacts) { c in
                Button {
                    Task {
                        await vm.sendSharedContact(c, in: conversationId)
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 12) {
                        ChatMeAvatarView(name: c.displayName, avatarUrl: c.avatarUrl, colorHex: c.avatarColor, size: 40)
                        VStack(alignment: .leading) {
                            Text(c.displayName).font(.headline)
                            Text("@\(c.handle)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Partager un contact")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}

private struct ForwardMessageTargetSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    let message: ChatMeMessage

    var body: some View {
        NavigationStack {
            List(vm.conversations) { conv in
                Button {
                    Task {
                        await vm.forwardMessage(message, to: conv.id)
                        dismiss()
                    }
                } label: {
                    HStack(spacing: 12) {
                        ChatMeAvatarView(name: conv.title, avatarUrl: conv.avatarUrl, colorHex: conv.avatarColor, size: 42, isGroup: conv.isGroup)
                        Text(conv.title).font(.headline)
                        Spacer()
                        Image(systemName: "paperplane.fill")
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }
            }
            .navigationTitle("Transférer vers…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

private struct FullScreenPhotoViewer: View {
    let url: URL
    let onClose: () -> Void
    @State private var scale: CGFloat = 1.0

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            if url.pathExtension.lowercased() == "gif" {
                #if canImport(UIKit)
                AnimatedGIFView(url: url)
                    .aspectRatio(contentMode: .fit)
                    .padding()
                #endif
            } else if ["mp4", "mov", "m4v"].contains(url.pathExtension.lowercased()) {
                ChatVideoBubbleView(url: url)
            } else {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFit()
                            .scaleEffect(scale)
                            .gesture(
                                MagnificationGesture()
                                    .onChanged { val in scale = max(1.0, min(4.0, val)) }
                                    .onEnded { _ in
                                        withAnimation(.spring()) { scale = 1.0 }
                                    }
                            )
                    } else {
                        ProgressView().tint(.white)
                    }
                }
            }

            Button {
                onClose()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.white.opacity(0.88))
                    .padding(20)
            }
        }
    }
}

// MARK: - Envoi Programmé de Messages (Bulle en attente, Sélecteur Date/Heure, File d'attente & Édition)

private struct ScheduledMessageBubbleCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let item: ChatMeScheduledMessage
    let theme: ChatMeThemePreset
    let onSendNow: () -> Void
    let onEdit: () -> Void
    let onCancel: () -> Void
    let onTapImage: (URL) -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 42)

            VStack(alignment: .trailing, spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 12, weight: .bold))
                        Text("Envoi programmé · \(ChatMeDateFormatter.scheduledSummaryText(from: item.scheduledForUtc))")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        if item.isPrivateRte {
                            Image(systemName: "key.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(chatMeHex: "#10B981"))
                        }
                    }
                    .foregroundStyle(ChatMePalette.starAmber)

                    if let reply = item.replyTo {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(reply.senderName)
                                .font(.system(size: 11, weight: .bold))
                            Text(reply.snippet)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                                .opacity(0.85)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color.primary.opacity(0.07))
                        )
                    }

                    if (item.kind == "image" || item.kind == "gif"),
                       let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                        Button {
                            onTapImage(url)
                        } label: {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable()
                                        .scaledToFill()
                                        .frame(maxWidth: 210, maxHeight: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                } else {
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.black.opacity(0.12))
                                        .frame(width: 180, height: 110)
                                        .overlay(ProgressView())
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    } else if item.kind == "video" {
                        HStack(spacing: 8) {
                            Image(systemName: "video.fill")
                                .foregroundStyle(theme.primaryColor)
                            Text(item.mediaName.isEmpty ? "Vidéo programmée" : item.mediaName)
                                .font(.system(size: 13.5, weight: .semibold))
                                .lineLimit(1)
                        }
                    }

                    if !item.body.isEmpty {
                        Text(item.body)
                            .font(.system(size: 15))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 10) {
                        Button {
                            onSendNow()
                        } label: {
                            Label("Envoyer", systemImage: "paperplane.fill")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(theme.primaryColor)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(theme.primaryColor.opacity(0.13)))
                        }
                        .buttonStyle(.plain)

                        Button {
                            onEdit()
                        } label: {
                            Label("Modifier", systemImage: "slider.horizontal.3")
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                        }
                        .buttonStyle(.plain)

                        Spacer(minLength: 4)

                        Button(role: .destructive) {
                            onCancel()
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(ChatMePalette.dangerRed)
                                .padding(6)
                                .background(Circle().fill(ChatMePalette.dangerRed.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                        .overlay(
                            RoundedRectangle(cornerRadius: 19, style: .continuous)
                                .strokeBorder(
                                    ChatMePalette.starAmber.opacity(0.72),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                                )
                        )
                )
                .contextMenu {
                    Button {
                        onSendNow()
                    } label: {
                        Label("Envoyer maintenant", systemImage: "paperplane.fill")
                    }
                    Button {
                        onEdit()
                    } label: {
                        Label("Modifier la date ou le message", systemImage: "calendar.badge.clock")
                    }
                    Button(role: .destructive) {
                        onCancel()
                    } label: {
                        Label("Annuler l'envoi programmé", systemImage: "trash.fill")
                    }
                }
            }
        }
    }
}

private enum ChatMeSchedulePresetHelper {
    struct Preset: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let icon: String
        let date: Date
    }

    static func defaultInitialDate() -> Date {
        let raw = Date().addingTimeInterval(3600)
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: raw)
        let mins = comps.minute ?? 0
        let rounded = ((mins + 4) / 5) * 5
        if rounded >= 60 {
            comps.minute = 0
            return cal.date(byAdding: .hour, value: 1, to: cal.date(from: comps) ?? raw) ?? raw
        } else {
            comps.minute = rounded
            return cal.date(from: comps) ?? raw
        }
    }

    static func buildPresets() -> [Preset] {
        let now = Date()
        let cal = Calendar.current
        var result: [Preset] = []

        let in30m = now.addingTimeInterval(30 * 60)
        result.append(Preset(
            id: "in30m",
            title: "Dans 30 min",
            subtitle: ChatMeDateFormatter.messageClockTime(from: ChatMeDateFormatter.toUTCISOString(in30m)),
            icon: "timer",
            date: in30m
        ))

        if let tonight = cal.date(bySettingHour: 20, minute: 0, second: 0, of: now),
           tonight > now.addingTimeInterval(15 * 60) {
            result.append(Preset(
                id: "tonight20",
                title: "Ce soir",
                subtitle: "20:00",
                icon: "moon.stars.fill",
                date: tonight
            ))
        }

        if let tomorrowBase = cal.date(byAdding: .day, value: 1, to: now),
           let tomorrowMorning = cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrowBase) {
            result.append(Preset(
                id: "tmrw9",
                title: "Demain matin",
                subtitle: "09:00",
                icon: "sunrise.fill",
                date: tomorrowMorning
            ))
        }

        if let tomorrowBase = cal.date(byAdding: .day, value: 1, to: now),
           let tomorrowEve = cal.date(bySettingHour: 19, minute: 0, second: 0, of: tomorrowBase) {
            result.append(Preset(
                id: "tmrw19",
                title: "Demain soir",
                subtitle: "19:00",
                icon: "sunset.fill",
                date: tomorrowEve
            ))
        }

        var nextMonComps = DateComponents()
        nextMonComps.weekday = 2 // Lundi
        nextMonComps.hour = 9
        nextMonComps.minute = 0
        if let nextMonday = cal.nextDate(after: now, matching: nextMonComps, matchingPolicy: .nextTime) {
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "fr_FR")
            dayFmt.dateFormat = "EEE d MMM · 09:00"
            result.append(Preset(
                id: "mon9",
                title: "Lundi matin",
                subtitle: dayFmt.string(from: nextMonday),
                icon: "calendar",
                date: nextMonday
            ))
        }

        return result
    }
}

private struct ScheduleMessageComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let conversationTitle: String
    let initialText: String
    let initialDate: Date?
    let replyTarget: ChatMeMessage?
    let usePrivateRte: Bool
    let onScheduledImmediately: () -> Void
    let onSelectDateForComposer: (Date, String) -> Void

    @State private var messageText: String
    @State private var selectedDate: Date
    @State private var isSubmitting: Bool = false

    init(
        conversationId: Int,
        conversationTitle: String,
        initialText: String,
        initialDate: Date?,
        replyTarget: ChatMeMessage?,
        usePrivateRte: Bool,
        onScheduledImmediately: @escaping () -> Void,
        onSelectDateForComposer: @escaping (Date, String) -> Void
    ) {
        self.conversationId = conversationId
        self.conversationTitle = conversationTitle
        self.initialText = initialText
        self.initialDate = initialDate
        self.replyTarget = replyTarget
        self.usePrivateRte = usePrivateRte
        self.onScheduledImmediately = onScheduledImmediately
        self.onSelectDateForComposer = onSelectDateForComposer
        _messageText = State(initialValue: initialText)
        let start = initialDate ?? ChatMeSchedulePresetHelper.defaultInitialDate()
        _selectedDate = State(initialValue: max(Date().addingTimeInterval(60), start))
    }

    private var minAllowedDate: Date {
        Date().addingTimeInterval(60)
    }

    private var maxAllowedDate: Date {
        Date().addingTimeInterval(86_400 * 365)
    }

    private var trimmedText: String {
        messageText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Résumé dynamique
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(ChatMePalette.starAmber.opacity(0.18))
                                .frame(width: 44, height: 44)
                            Image(systemName: "calendar.badge.clock")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(ChatMePalette.starAmber)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("À destination de \(conversationTitle)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(ChatMeDateFormatter.scheduledSummaryText(for: selectedDate))
                                .font(.system(size: 16.5, weight: .bold, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(ChatMePalette.cardBackground(for: colorScheme))
                    )

                    // Zone de rédaction directe du message
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label("Message à envoyer", systemImage: "text.bubble.fill")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if usePrivateRte {
                                Label("PrivateRTE", systemImage: "key.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color(chatMeHex: "#10B981"))
                            }
                        }

                        TextField("Écrivez le message à envoyer plus tard…", text: $messageText, axis: .vertical)
                            .lineLimit(3...7)
                            .font(.system(size: 15.5))
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(ChatMePalette.cardBackground(for: colorScheme))
                            )
                    }

                    // Raccourcis intelligents
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Raccourcis rapides", systemImage: "bolt.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(ChatMeSchedulePresetHelper.buildPresets()) { preset in
                                    Button {
                                        ChatMeHaptics.light()
                                        selectedDate = preset.date
                                    } label: {
                                        VStack(alignment: .leading, spacing: 4) {
                                            HStack(spacing: 5) {
                                                Image(systemName: preset.icon)
                                                    .font(.system(size: 12, weight: .bold))
                                                    .foregroundStyle(ChatMePalette.starAmber)
                                                Text(preset.title)
                                                    .font(.system(size: 13, weight: .bold))
                                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                            }
                                            Text(preset.subtitle)
                                                .font(.system(size: 11.5, weight: .medium))
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                        .stroke(
                                                            abs(selectedDate.timeIntervalSince(preset.date)) < 60
                                                                ? ChatMePalette.starAmber
                                                                : Color.primary.opacity(0.08),
                                                            lineWidth: 1.5
                                                        )
                                                )
                                        )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Calendrier & Heure précise au choix
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Date et heure exactes", systemImage: "clock.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        DatePicker(
                            "Date et heure d'envoi",
                            selection: $selectedDate,
                            in: minAllowedDate...maxAllowedDate,
                            displayedComponents: [.date, .hourAndMinute]
                        )
                        .datePickerStyle(.graphical)
                        .environment(\.locale, Locale(identifier: "fr_FR"))
                        .tint(ChatMePalette.electricBlue)
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(ChatMePalette.cardBackground(for: colorScheme))
                        )
                    }

                    // Boutons d'action
                    VStack(spacing: 10) {
                        Button {
                            guard !trimmedText.isEmpty, !isSubmitting else { return }
                            isSubmitting = true
                            let targetDate = max(Date().addingTimeInterval(15), selectedDate)
                            Task {
                                let ok = await vm.scheduleText(
                                    trimmedText,
                                    at: targetDate,
                                    in: conversationId,
                                    replyToId: replyTarget?.id,
                                    usePrivateRte: usePrivateRte
                                )
                                isSubmitting = false
                                if ok {
                                    onScheduledImmediately()
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if isSubmitting {
                                    ProgressView().tint(.white)
                                } else {
                                    Image(systemName: "calendar.badge.clock")
                                        .font(.system(size: 16, weight: .bold))
                                }
                                Text("Programmer l'envoi (\(ChatMeDateFormatter.scheduledSummaryText(for: selectedDate)))")
                                    .font(.system(size: 15, weight: .bold, design: .rounded))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(trimmedText.isEmpty ? AnyShapeStyle(Color.gray.opacity(0.4)) : AnyShapeStyle(ChatMePalette.brandGradient))
                            )
                        }
                        .disabled(trimmedText.isEmpty || isSubmitting)

                        Button {
                            let targetDate = max(Date().addingTimeInterval(30), selectedDate)
                            onSelectDateForComposer(targetDate, messageText)
                            ChatMeHaptics.light()
                            dismiss()
                        } label: {
                            Label("Appliquer cet horaire à la barre de discussion (photo, GIF ou texte)", systemImage: "arrow.down.to.line.compact")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(ChatMePalette.electricBlue)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                        }
                    }
                }
                .padding(16)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Envoyer plus tard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
        }
    }
}

private struct ScheduledMessagesQueueSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let conversationTitle: String
    let onRequestNewScheduled: () -> Void
    let onEditScheduled: (ChatMeScheduledMessage) -> Void

    private var items: [ChatMeScheduledMessage] {
        vm.scheduledMessagesByConversation[conversationId] ?? []
    }

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView(
                        "Aucun envoi programmé",
                        systemImage: "calendar.badge.clock",
                        description: Text("Programmez un message pour qu'il soit envoyé automatiquement à la date et à l'heure de votre choix, même si votre iPhone est éteint.")
                    )
                } else {
                    List {
                        ForEach(items) { item in
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Label(ChatMeDateFormatter.scheduledSummaryText(from: item.scheduledForUtc), systemImage: "calendar.badge.clock")
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.starAmber)
                                    Spacer()
                                    if item.isPrivateRte {
                                        Label("PrivateRTE", systemImage: "key.fill")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(Color(chatMeHex: "#10B981"))
                                    }
                                }

                                Text(item.body.isEmpty ? "📎 Média programmé (\(item.kind))" : item.body)
                                    .font(.system(size: 15))
                                    .lineLimit(4)

                                HStack(spacing: 12) {
                                    Button {
                                        Task { await vm.sendScheduledMessageNow(scheduledId: item.id, in: conversationId) }
                                    } label: {
                                        Label("Envoyer maintenant", systemImage: "paperplane.fill")
                                            .font(.system(size: 12.5, weight: .bold))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ChatMePalette.electricBlue)

                                    Button {
                                        onEditScheduled(item)
                                    } label: {
                                        Label("Modifier", systemImage: "pencil")
                                            .font(.system(size: 12.5, weight: .semibold))
                                    }
                                    .buttonStyle(.bordered)

                                    Spacer()

                                    Button(role: .destructive) {
                                        Task { await vm.cancelScheduledMessage(scheduledId: item.id, in: conversationId) }
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.bordered)
                                }
                                .padding(.top, 2)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("Messages programmés")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        onRequestNewScheduled()
                    } label: {
                        Label("Programmer", systemImage: "plus")
                    }
                }
            }
            .task {
                await vm.loadScheduledMessages(for: conversationId)
            }
        }
    }
}

private struct EditScheduledMessageSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    let item: ChatMeScheduledMessage
    @State private var editedBody: String
    @State private var editedDate: Date
    @State private var isSaving: Bool = false

    init(item: ChatMeScheduledMessage) {
        self.item = item
        _editedBody = State(initialValue: item.body)
        let parsed = item.scheduledDate ?? Date().addingTimeInterval(1800)
        _editedDate = State(initialValue: max(Date().addingTimeInterval(60), parsed))
    }

    var body: some View {
        NavigationStack {
            Form {
                if item.kind == "text" {
                    Section("Message") {
                        TextField("Contenu du message…", text: $editedBody, axis: .vertical)
                            .lineLimit(2...6)
                    }
                }

                Section("Nouvelle date et heure d'envoi") {
                    DatePicker(
                        "Envoyer le",
                        selection: $editedDate,
                        in: Date().addingTimeInterval(60)...Date().addingTimeInterval(86_400 * 365),
                        displayedComponents: [.date, .hourAndMinute]
                    )
                    .datePickerStyle(.graphical)
                    .environment(\.locale, Locale(identifier: "fr_FR"))
                }

                Section {
                    Button {
                        Task {
                            await vm.sendScheduledMessageNow(scheduledId: item.id, in: item.conversationId)
                            dismiss()
                        }
                    } label: {
                        Label("Envoyer immédiatement maintenant", systemImage: "paperplane.fill")
                    }

                    Button(role: .destructive) {
                        Task {
                            await vm.cancelScheduledMessage(scheduledId: item.id, in: item.conversationId)
                            dismiss()
                        }
                    } label: {
                        Label("Annuler cet envoi programmé", systemImage: "trash.fill")
                    }
                }
            }
            .navigationTitle("Modifier la programmation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        guard !isSaving else { return }
                        isSaving = true
                        Task {
                            let ok = await vm.updateScheduledMessage(
                                scheduledId: item.id,
                                in: item.conversationId,
                                newBody: item.kind == "text" ? editedBody : nil,
                                newDate: editedDate,
                                isPrivateRte: item.isPrivateRte
                            )
                            isSaving = false
                            if ok { dismiss() }
                        }
                    }
                    .fontWeight(.bold)
                    .disabled((item.kind == "text" && editedBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) || isSaving)
                }
            }
        }
    }
}
