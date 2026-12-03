import SwiftUI
import PhotosUI
import MapKit
import CoreLocation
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
    @State private var showingLiveLocationSheet: Bool = false
    @State private var showingThemeStudioSheet: Bool = false
    @State private var sendSilently: Bool = false
    @State private var reminderTargetMessage: ChatMeMessage? = nil
    @State private var showingOtpRecoverySheet: Bool = false
    @State private var showingFollowParcelSheet: Bool = false
    @State private var showingVideoNoteRecorder: Bool = false
    @State private var showingSendEffectPicker: Bool = false
    @State private var showingFileImporter: Bool = false
    @State private var showingEventComposer: Bool = false
    @State private var showingMusicShareSheet: Bool = false
    @State private var showingMiniGameLauncher: Bool = false
    @State private var showingTopicCreator: Bool = false
    @State private var showingNicknamesSheet: Bool = false
    @State private var showingGroupModerationSheet: Bool = false
    @State private var showingReportSheet: Bool = false
    @State private var showingBlockConfirmAlert: Bool = false
    @State private var showingAiSummarySheet: Bool = false
    @State private var threadRootTarget: ChatMeMessage? = nil
    @State private var viewOnceOpenPayload: (messageId: Int, url: URL, kind: String)? = nil
    @State private var quickLookTarget: (url: URL, name: String)? = nil
    @State private var stickerCutoutPhotoItem: PhotosPickerItem? = nil
    #if canImport(UIKit)
    @State private var pendingEditorUIImage: UIImage? = nil
    #endif

    private var quickReactions: [String] {
        let fav = conversation?.quickReactionEmoji.trimmingCharacters(in: .whitespacesAndNewlines) ?? "❤️"
        let base = ["❤️", "😂", "😮", "😢", "😡", "👍"]
        if fav.isEmpty || base.first == fav { return base }
        return [fav] + base.filter { $0 != fav }
    }
    private let quickStickers = ["🔥", "🚀", "🎉", "💎", "⚡", "🥳", "🤝", "💯", "🫶", "🌟", "🙌", "😎"]

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    private var activeTheme: ChatMeThemePreset {
        ChatMeThemePreset.resolve(
            conversation?.themeId ?? "viple_cobalt",
            customPrimaryHex: conversation?.customPrimaryHex ?? "",
            customSecondaryHex: conversation?.customSecondaryHex ?? ""
        )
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

                if conversation?.hasActiveEphemeralMode == true {
                    ephemeralModeBanner
                }

                if conversation?.hasActiveGroupCall == true {
                    activeGroupCallJoinBanner
                }

                if let ws = conversation?.watchSession {
                    WatchTogetherBannerView(session: ws)
                        .environmentObject(vm)
                }

                if let topics = conversation?.topics, !topics.isEmpty {
                    topicsHorizontalBar(topics)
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
                                    myUserId: vm.me.id,
                                    isMine: msg.senderId == vm.me.id,
                                    isGroup: conversation?.isGroup ?? false,
                                    isReadOnlyChat: conversation?.isReadOnly ?? false,
                                    hasActiveReminder: vm.reminders.contains(where: { $0.messageId == msg.id }),
                                    isHighlightedReminder: vm.highlightedReminderMessageId == msg.id,
                                    theme: activeTheme,
                                    bubbleStyle: conversation?.bubbleStyle ?? "modern",
                                    fontScale: conversation?.fontScale ?? "normal",
                                    quickReactions: quickReactions,
                                    inlineTranslation: vm.translationsByMessageId[msg.id],
                                    isTranslating: vm.translatingMessageIds.contains(msg.id),
                                    onReply: { replyTarget = msg },
                                    onOpenThread: { threadRootTarget = msg },
                                    onOpenViewOnce: {
                                        Task {
                                            if let res = await vm.openViewOnceMedia(message: msg),
                                               let rawUrl = res.mediaUrl,
                                               let resolved = ChatMeAPIClient.shared.resolveMediaURL(rawUrl) {
                                                viewOnceOpenPayload = (msg.id, resolved, res.kind ?? msg.kind)
                                            }
                                        }
                                    },
                                    onOpenDocument: { url, name in
                                        quickLookTarget = (url, name)
                                    },
                                    onCreateCutoutStickerFromImage: { url in
                                        #if canImport(UIKit)
                                        Task {
                                            if let raw = try? await ChatMeAPIClient.shared.downloadRawData(from: url),
                                               let img = UIImage(data: raw),
                                               let png = SubjectCutoutExtractor.isolateSubjectPNG(from: img) {
                                                await vm.createAndSaveCutoutSticker(pngData: png, label: "Sticker")
                                            }
                                        }
                                        #endif
                                    },
                                    onEventRsvp: { status in
                                        Task { await vm.rsvpToEvent(messageId: msg.id, status: status, in: conversationId) }
                                    },
                                    onGameMove: { moveIdx in
                                        Task { await vm.playMiniGameMove(messageId: msg.id, moveIndex: moveIdx, in: conversationId) }
                                    },
                                    onToggleTask: {
                                        Task { await vm.toggleSharedTask(messageId: msg.id, in: conversationId) }
                                    },
                                    onRemind: { reminderTargetMessage = msg },
                                    onRestoreOtpMail: { interceptId in
                                        Task { _ = await vm.restoreInterceptedOtpMail(interceptId: interceptId) }
                                    },
                                    onOpenDeliveryUrl: { rawUrl in
                                        if let u = URL(string: rawUrl) {
                                            openURL(u)
                                        }
                                    },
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
                                    onTranslate: { targetLang in
                                        Task { await vm.translateMessage(msg, targetLang: targetLang) }
                                    },
                                    onHideTranslation: {
                                        vm.hideTranslation(for: msg.id)
                                    },
                                    onStopLiveLocation: {
                                        Task { await vm.stopLiveLocation(messageId: msg.id, in: conversationId) }
                                    },
                                    onTapImage: { url in
                                        fullScreenImageURL = url
                                    },
                                    onTapLocation: { lat, lon in
                                        if let mapURL = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lon)&dirflg=d&q=Position") {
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
                        if let hl = vm.highlightedReminderMessageId {
                            proxy.scrollTo(hl, anchor: .center)
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 4_000_000_000)
                                if vm.highlightedReminderMessageId == hl {
                                    vm.highlightedReminderMessageId = nil
                                }
                            }
                        } else if let lastId = messages.last?.id {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                    .onChange(of: vm.highlightedReminderMessageId) { _, newHl in
                        if let newHl {
                            withAnimation(.easeInOut(duration: 0.28)) {
                                proxy.scrollTo(newHl, anchor: .center)
                            }
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 4_000_000_000)
                                if vm.highlightedReminderMessageId == newHl {
                                    vm.highlightedReminderMessageId = nil
                                }
                            }
                        }
                    }
                }

                if showingStickerTray {
                    stickerQuickTray
                }

                composerContainer
            }

            if let screenEff = vm.activeScreenEffect {
                FullScreenMessageEffectOverlay(effect: screenEff)
                    .zIndex(90)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                headerTitleButton
            }

            ToolbarItemGroup(placement: .topBarTrailing) {
                if conversation?.isReadOnly != true {
                    if let peer = conversation?.peer {
                        Button {
                            Task { await vm.startCall(with: peer, isVideo: false) }
                        } label: {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundStyle(activeTheme.primaryColor)
                        }
                    } else if conversation?.isGroup == true {
                        Button {
                            Task { await vm.startOrJoinGroupCall(conversationId: conversationId, isVideo: false) }
                        } label: {
                            Image(systemName: "phone.fill")
                                .font(.system(size: 15.5, weight: .semibold))
                                .foregroundStyle(activeTheme.primaryColor)
                        }
                    }
                }

                Menu {
                    if conversation?.isReadOnly != true {
                        Button {
                            if let peer = conversation?.peer {
                                Task { await vm.startCall(with: peer, isVideo: true) }
                            } else if conversation?.isGroup == true {
                                Task { await vm.startOrJoinGroupCall(conversationId: conversationId, isVideo: true) }
                            }
                        } label: {
                            Label("Appel vidéo", systemImage: "video.fill")
                        }
                    }

                    Button {
                        showingConversationSearchSheet = true
                    } label: {
                        Label("Recherche", systemImage: "magnifyingglass")
                    }

                    if conversation?.isReadOnly != true {
                        Menu {
                            Button {
                                Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "off") }
                            } label: {
                                Label(
                                    "Désactivé",
                                    systemImage: (conversation?.hasActiveEphemeralMode != true) ? "checkmark.circle.fill" : "circle"
                                )
                            }
                            Button {
                                Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "after_read") }
                            } label: {
                                Label(
                                    "Après lecture",
                                    systemImage: (conversation?.ephemeralMode == "after_read") ? "checkmark.circle.fill" : "eye.trianglebadge.exclamationmark"
                                )
                            }
                            Button {
                                Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "24h") }
                            } label: {
                                Label(
                                    "Après 24 heures",
                                    systemImage: (conversation?.ephemeralMode == "24h") ? "checkmark.circle.fill" : "clock.arrow.circlepath"
                                )
                            }
                        } label: {
                            Label(
                                conversation?.hasActiveEphemeralMode == true ? "Mode éphémère (actif)" : "Mode éphémère",
                                systemImage: "hourglass"
                            )
                        }
                    }

                    Divider()

                    Button {
                        showingAiSummarySheet = true
                    } label: {
                        Label("Résumer les messages (IA)", systemImage: "sparkles")
                    }

                    if conversation?.isReadOnly != true {
                        Button {
                            showingMusicShareSheet = true
                        } label: {
                            Label("Écouter ensemble", systemImage: "music.quarternote.3")
                        }

                        Button {
                            showingNicknamesSheet = true
                        } label: {
                            Label("Surnoms dans la discussion", systemImage: "tag.fill")
                        }

                        if conversation?.isGroup == true {
                            Button {
                                showingTopicCreator = true
                            } label: {
                                Label("Nouveau sujet (Topic)", systemImage: "bubble.left.and.text.bubble.right.fill")
                            }

                            Button {
                                showingGroupModerationSheet = true
                            } label: {
                                Label("Rôles, mode lent & invitation", systemImage: "shield.lefthalf.filled.badge.checkmark")
                            }
                        }

                        if let conv = conversation {
                            Button {
                                Task { await vm.toggleConversationVaultLock(conv) }
                            } label: {
                                Label(conv.isLocked ? "Déverrouiller du coffre" : "Verrouiller par Face ID", systemImage: "faceid")
                            }
                        }
                    }

                    if !scheduledMessages.isEmpty {
                        Button {
                            showingScheduledQueueSheet = true
                        } label: {
                            Label("Messages programmés (\(scheduledMessages.count))", systemImage: "clock.badge.checkmark")
                        }
                    }

                    if conversation?.isReadOnly != true {
                        Divider()

                        Button {
                            showingReportSheet = true
                        } label: {
                            Label("Signaler", systemImage: "exclamationmark.bubble.fill")
                        }

                        if let peer = conversation?.peer, peer.handle != "chatme" {
                            let isAlreadyBlocked = peer.isBlockedByMe || vm.blockedUsers.contains(where: { $0.id == peer.id })
                            if isAlreadyBlocked {
                                Button {
                                    Task { await vm.unblockUser(peerUserId: peer.id) }
                                } label: {
                                    Label("Débloquer", systemImage: "hand.raised.slash.fill")
                                }
                            } else {
                                Button(role: .destructive) {
                                    showingBlockConfirmAlert = true
                                } label: {
                                    Label("Bloquer", systemImage: "hand.raised.fill")
                                }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(activeTheme.primaryColor)
                }
            }
        }
        .onAppear {
            vm.activeOpenConversationId = conversationId
            if editingTarget == nil && draftText.isEmpty {
                let saved = vm.draftText(for: conversationId)
                if !saved.isEmpty {
                    draftText = saved
                }
                if let savedReplyId = vm.draftReplyMessageId(for: conversationId),
                   let found = messages.first(where: { $0.id == savedReplyId }) {
                    replyTarget = found
                }
            }
        }
        .task(id: conversationId) {
            vm.activeOpenConversationId = conversationId
            if editingTarget == nil {
                draftText = vm.draftText(for: conversationId)
            }
            ChatMeAPIClient.shared.ensureWebSocketConnected()
            await vm.loadMessages(for: conversationId)
            if editingTarget == nil, replyTarget == nil,
               let savedReplyId = vm.draftReplyMessageId(for: conversationId),
               let found = (vm.messagesByConversation[conversationId] ?? []).first(where: { $0.id == savedReplyId }) {
                replyTarget = found
            }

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
            if newPhase != .active && editingTarget == nil {
                vm.saveDraft(text: draftText, replyToMessageId: replyTarget?.id, for: conversationId)
            }
            if newPhase == .active && vm.activeOpenConversationId == conversationId {
                ChatMeAPIClient.shared.ensureWebSocketConnected()
                Task { await vm.pollOpenConversationMessages(for: conversationId) }
            }
        }
        .onChange(of: replyTarget?.id) { _, newReplyId in
            if editingTarget == nil {
                vm.saveDraft(text: draftText, replyToMessageId: newReplyId, for: conversationId)
            }
        }
        .onDisappear {
            if editingTarget == nil {
                vm.saveDraft(text: draftText, replyToMessageId: replyTarget?.id, for: conversationId)
            }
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
        .sheet(isPresented: $showingLiveLocationSheet) {
            LiveLocationShareSheet(conversationId: conversationId, replyToId: replyTarget?.id)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingThemeStudioSheet) {
            if let conv = conversation {
                ConversationThemeStudioSheet(conversation: conv)
                    .environmentObject(vm)
            }
        }
        .sheet(item: $reminderTargetMessage) { msgToRemind in
            RemindMessagePickerSheet(message: msgToRemind)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingOtpRecoverySheet) {
            NavigationStack {
                ChatMeOtpAddonDetailView()
                    .environmentObject(vm)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fermer") { showingOtpRecoverySheet = false }
                        }
                    }
            }
        }
        .sheet(isPresented: $showingFollowParcelSheet) {
            FollowDeliveryParcelSheet()
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingVideoNoteRecorder) {
            VideoNoteRecorderSheet(conversationId: conversationId, isSilent: sendSilently)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingSendEffectPicker) {
            SendEffectPickerSheet(draftPreview: draftText) { effectId in
                submitTextOrEdit(forceImmediate: true, explicitEffect: effectId)
            }
        }
        .sheet(isPresented: $showingEventComposer) {
            EventComposerSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingMusicShareSheet) {
            ShareMusicAndWatchTogetherSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingMiniGameLauncher) {
            MiniGameLauncherSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingTopicCreator) {
            TopicCreatorSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingNicknamesSheet) {
            ConversationNicknamesSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingGroupModerationSheet) {
            GroupModerationAndInviteSheet(conversationId: conversationId)
                .environmentObject(vm)
        }
        .sheet(isPresented: $showingReportSheet) {
            ReportConversationUserSheet(
                conversationId: conversationId,
                targetUser: conversation?.peer,
                conversationTitle: conversation?.title ?? "Discussion"
            )
            .environmentObject(vm)
        }
        .sheet(isPresented: $showingAiSummarySheet) {
            AiConversationSummarySheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion"
            )
            .environmentObject(vm)
        }
        .sheet(item: $threadRootTarget) { rootMsg in
            MessageThreadSheet(rootMessage: rootMsg)
                .environmentObject(vm)
        }
        .sheet(isPresented: Binding(
            get: { quickLookTarget != nil },
            set: { if !$0 { quickLookTarget = nil } }
        )) {
            if let q = quickLookTarget {
                InAppDocumentQuickLookSheet(remoteURL: q.url, fileName: q.name)
            }
        }
        #if canImport(UIKit)
        .fullScreenCover(isPresented: Binding(
            get: { pendingEditorUIImage != nil },
            set: { if !$0 { pendingEditorUIImage = nil } }
        )) {
            if let imgToEdit = pendingEditorUIImage {
                PreSendPhotoEditorSheet(
                    originalImage: imgToEdit,
                    initialCaption: draftText
                ) { editedData, mime, editedCaption, viewOnce, hd in
                    pendingEditorUIImage = nil
                    let replyId = replyTarget?.id
                    let silentNow = sendSilently
                    draftText = ""
                    replyTarget = nil
                    sendSilently = false
                    let ext = mime == "image/png" ? "png" : "jpg"
                    Task {
                        await vm.sendPhotoOrVideo(
                            data: editedData,
                            fileName: "photo_\(Int(Date().timeIntervalSince1970)).\(ext)",
                            mimeType: mime,
                            explicitKind: "image",
                            caption: editedCaption,
                            in: conversationId,
                            replyToId: replyId,
                            isSilent: silentNow,
                            isViewOnce: viewOnce,
                            isHdMedia: hd
                        )
                    }
                }
            }
        }
        #endif
        .fullScreenCover(isPresented: Binding(
            get: { viewOnceOpenPayload != nil },
            set: { if !$0 { viewOnceOpenPayload = nil } }
        )) {
            if let vo = viewOnceOpenPayload {
                ViewOnceSecureViewer(
                    conversationId: conversationId,
                    messageId: vo.messageId,
                    mediaURL: vo.url,
                    kind: vo.kind
                )
                .environmentObject(vm)
            }
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [.item, .pdf, .archive, .audio, .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let fileURL = urls.first {
                let cap = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
                let repId = replyTarget?.id
                let silentNow = sendSilently
                draftText = ""
                replyTarget = nil
                sendSilently = false
                Task {
                    await vm.sendDocumentFile(
                        fileURL: fileURL,
                        caption: cap,
                        in: conversationId,
                        replyToId: repId,
                        isSilent: silentNow
                    )
                }
            }
        }
        .onChange(of: stickerCutoutPhotoItem) { _, item in
            guard let item else { return }
            Task {
                #if canImport(UIKit)
                if let raw = try? await item.loadTransferable(type: Data.self),
                   let uiImg = UIImage(data: raw),
                   let png = SubjectCutoutExtractor.isolateSubjectPNG(from: uiImg) {
                    await vm.createAndSaveCutoutSticker(pngData: png, label: "Sticker", sendToConversationId: conversationId)
                }
                #endif
                stickerCutoutPhotoItem = nil
            }
        }
        .alert("Bloquer \(conversation?.peer?.displayName ?? "ce contact") ?", isPresented: $showingBlockConfirmAlert) {
            Button("Annuler", role: .cancel) {}
            Button("Bloquer", role: .destructive) {
                if let peer = conversation?.peer {
                    Task { await vm.blockUser(peerUserId: peer.id) }
                }
            }
        } message: {
            Text("Cette personne ne pourra plus vous envoyer de messages ni vous appeler sur Viple ChatMe.")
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
                        replyToId: replyId,
                        isSilent: sendSilently
                    )
                }
                try? FileManager.default.removeItem(at: movie.fileURL)
                draftText = ""
                replyTarget = nil
                pendingScheduleDate = nil
                sendSilently = false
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
                        replyToId: replyId,
                        isSilent: sendSilently
                    )
                }
            } else {
                #if canImport(UIKit)
                if activeSchedDate == nil, let editableUIImg = UIImage(data: rawData) {
                    pendingEditorUIImage = editableUIImg
                    return
                }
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
                        replyToId: replyId,
                        isSilent: sendSilently
                    )
                }
            }
            draftText = ""
            replyTarget = nil
            pendingScheduleDate = nil
            sendSilently = false
        }
    }

    // MARK: - Fond (avec Photo d'Arrière-Plan Personnalisée) & Bandeau Cenelis MailRTE

    private var backgroundLayer: some View {
        let dim = conversation?.wallpaperDimming ?? 0.32
        let blurVal = conversation?.wallpaperBlur ?? 0
        let pattern = conversation?.wallpaperPattern ?? "none"

        return GeometryReader { geo in
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                if colorScheme == .dark {
                    activeTheme.tintBackgroundColor.opacity(0.46)
                } else {
                    activeTheme.primaryColor.opacity(0.05)
                }

                if let wp = conversation?.wallpaperUrl, !wp.isEmpty,
                   let wpURL = ChatMeAPIClient.shared.resolveMediaURL(wp) {
                    AsyncImage(url: wpURL) { phase in
                        if case .success(let img) = phase {
                            img.resizable()
                                .scaledToFill()
                                .frame(width: geo.size.width, height: geo.size.height)
                                .blur(radius: blurVal)
                                .clipped()
                        }
                    }
                }

                ChatMeWallpaperPatternOverlay(
                    pattern: pattern,
                    primaryColor: activeTheme.primaryColor,
                    secondaryColor: activeTheme.secondaryColor
                )

                if (conversation?.wallpaperUrl.isEmpty == false) || pattern != "none" {
                    Color.black.opacity(dim * (colorScheme == .dark ? 1.0 : 0.45))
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

    private var ephemeralModeBanner: some View {
        let mode = conversation?.ephemeralMode ?? "off"
        let text = mode == "after_read"
            ? "Mode éphémère · Effacement automatique après lecture"
            : "Mode éphémère · Effacement automatique après 24 heures"

        return HStack(spacing: 8) {
            Image(systemName: "hourglass")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(ChatMePalette.violetPulse)
            Text(text)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                .lineLimit(1)
            Spacer()
            if conversation?.isReadOnly != true {
                Menu {
                    Button("Après lecture") {
                        Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "after_read") }
                    }
                    Button("Après 24 heures") {
                        Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "24h") }
                    }
                    Divider()
                    Button("Désactiver le mode éphémère", role: .destructive) {
                        Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "off") }
                    }
                } label: {
                    Text("Modifier")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.violetPulse)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .background(ChatMePalette.violetPulse.opacity(0.14))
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

                        if conversation?.isVerified == true || conversation?.peer?.isVerified == true {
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
            if conv.isReadOnly { return false }
            return !conv.typingUsers.isEmpty || conv.isOnline
        }
        return false
    }

    private var headerSubtitle: String {
        guard let conv = conversation else { return "" }
        if conv.isOtpService {
            return "Codes OTP (.mrte) · Lecture seule"
        }
        if conv.isDeliveryService {
            return "Suivi Viple Delivery · Lecture seule"
        }
        if conv.isReadOnly {
            return "Service vérifié · Lecture seule"
        }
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

    private var activeGroupCallJoinBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: conversation?.activeGroupCallIsVideo == true ? "video.fill" : "phone.badge.waveform.fill")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
            Text(conversation?.activeGroupCallIsVideo == true ? "Appel vidéo de groupe en cours" : "Appel vocal de groupe en cours")
                .font(.system(size: 12.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
            Button {
                Task {
                    await vm.startOrJoinGroupCall(
                        conversationId: conversationId,
                        isVideo: conversation?.activeGroupCallIsVideo == true
                    )
                }
            } label: {
                Text("Rejoindre")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.white))
                    .foregroundStyle(ChatMePalette.onlineGreen)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ChatMePalette.onlineGreen)
    }

    private func topicsHorizontalBar(_ topics: [ChatMeTopic]) -> some View {
        let currentTopicId = vm.activeTopicIdByConversation[conversationId]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    Task { await vm.selectTopic(nil, in: conversationId) }
                } label: {
                    Text("# Général")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(currentTopicId == nil ? activeTheme.primaryColor : ChatMePalette.subtleFill(for: colorScheme)))
                        .foregroundStyle(currentTopicId == nil ? .white : ChatMePalette.primaryText(for: colorScheme))
                }
                .buttonStyle(.plain)

                ForEach(topics) { topic in
                    let isSel = currentTopicId == topic.id
                    Button {
                        Task { await vm.selectTopic(isSel ? nil : topic.id, in: conversationId) }
                    } label: {
                        Text("\(topic.emoji) \(topic.title)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(isSel ? Color(chatMeHex: topic.colorHex) : ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(isSel ? .white : ChatMePalette.primaryText(for: colorScheme))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    showingTopicCreator = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(activeTheme.primaryColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .background(ChatMePalette.cardBackground(for: colorScheme).opacity(0.94))
    }

    private var stickerQuickTray: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                PhotosPicker(selection: $stickerCutoutPhotoItem, matching: .images) {
                    VStack(spacing: 3) {
                        Image(systemName: "sparkles.square.filled.on.square")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(activeTheme.primaryColor)
                        Text("Détourer")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(activeTheme.primaryColor)
                    }
                    .frame(width: 54, height: 50)
                    .background(RoundedRectangle(cornerRadius: 12).fill(activeTheme.primaryColor.opacity(0.13)))
                }

                ForEach(vm.customStickers) { cst in
                    if let url = ChatMeAPIClient.shared.resolveMediaURL(cst.mediaUrl) {
                        Button {
                            let silentNow = sendSilently
                            sendSilently = false
                            showingStickerTray = false
                            Task { await vm.sendCustomSticker(mediaUrl: cst.mediaUrl, in: conversationId, isSilent: silentNow) }
                        } label: {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFit()
                                } else {
                                    ProgressView()
                                }
                            }
                            .frame(width: 48, height: 48)
                        }
                        .contextMenu {
                            Button(role: .destructive) {
                                Task { await vm.deleteCustomSticker(cst.id) }
                            } label: {
                                Label("Supprimer ce sticker", systemImage: "trash.fill")
                            }
                        }
                    }
                }

                ForEach(quickStickers, id: \.self) { st in
                    Button {
                        let silentNow = sendSilently
                        sendSilently = false
                        showingStickerTray = false
                        Task { await vm.sendSticker(st, in: conversationId, isSilent: silentNow) }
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
            if draftText.hasPrefix("/") && conversation?.isReadOnly != true {
                SlashCommandAutocompleteBar(input: draftText) { chosenCmd in
                    draftText = chosenCmd
                }
            }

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

            if sendSilently && conversation?.isReadOnly != true && editingTarget == nil {
                HStack(spacing: 9) {
                    Image(systemName: "bell.slash.fill")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(ChatMePalette.violetPulse)
                    Text("Envoi silencieux · Aucune notification chez le destinataire")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .lineLimit(1)
                    Spacer()
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            sendSilently = false
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(ChatMePalette.violetPulse.opacity(0.13))
            }

            if conversation?.isReadOnly == true {
                readOnlyServiceBar
            } else if audio.isRecording {
                voiceRecordingActiveBar
            } else {
                standardInputBar
            }
        }
        .background(ChatMePalette.cardBackground(for: colorScheme))
    }

    private var readOnlyServiceBar: some View {
        HStack(spacing: 10) {
            Image(systemName: conversation?.isDeliveryService == true ? "shippingbox.fill" : "lock.shield.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(conversation?.isDeliveryService == true ? ChatMePalette.starAmber : ChatMePalette.aquaMint)

            VStack(alignment: .leading, spacing: 2) {
                Text("Conversation de service en lecture seule")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Text(conversation?.isOtpService == true
                     ? "Les codes OTP reçus s'effacent automatiquement après 10 minutes."
                     : "Vous êtes prévenu automatiquement dès que votre colis bouge.")
                    .font(.system(size: 11))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if conversation?.isOtpService == true {
                Button {
                    showingOtpRecoverySheet = true
                } label: {
                    Text("Faux positif ?")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)
            } else if conversation?.isDeliveryService == true {
                Button {
                    showingFollowParcelSheet = true
                } label: {
                    Label("Suivre", systemImage: "plus")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.electricBlue))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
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
                    let silentNow = sendSilently
                    replyTarget = nil
                    sendSilently = false
                    Task {
                        await vm.sendVoiceMessage(
                            data: result.data,
                            duration: result.duration,
                            waveform: result.waveform,
                            in: conversationId,
                            replyToId: replyId,
                            isSilent: silentNow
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
                    withAnimation(.easeInOut(duration: 0.18)) {
                        sendSilently.toggle()
                    }
                    ChatMeHaptics.light()
                } label: {
                    Label(
                        sendSilently ? "Envoi silencieux (activé)" : "Envoyer sans notification (silencieux)",
                        systemImage: "bell.slash.fill"
                    )
                }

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
                    showingFileImporter = true
                } label: {
                    Label("Envoyer un fichier (PDF, ZIP… jusqu'à 2 Go)", systemImage: "doc.badge.plus")
                }

                Button {
                    showingVideoNoteRecorder = true
                } label: {
                    Label("Enregistrer une vidéo-bulle ronde", systemImage: "video.circle.fill")
                }

                Button {
                    showingEventComposer = true
                } label: {
                    Label("Créer un événement (RSVP)", systemImage: "calendar.badge.plus")
                }

                Button {
                    showingMusicShareSheet = true
                } label: {
                    Label("Musique & écoute synchronisée", systemImage: "music.quarternote.3")
                }

                Button {
                    showingMiniGameLauncher = true
                } label: {
                    Label("Lancer un mini-jeu dans le chat", systemImage: "gamecontroller.fill")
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
                    showingLiveLocationSheet = true
                } label: {
                    Label("Partager ma position en direct…", systemImage: "location.fill.viewfinder")
                }

                Button {
                    showingShareContactPicker = true
                } label: {
                    Label("Partager un contact", systemImage: "person.crop.rectangle.fill")
                }

                Button {
                    showingThemeStudioSheet = true
                } label: {
                    Label("Studio Thèmes & Apparence…", systemImage: "paintpalette.fill")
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
                        if editingTarget == nil {
                            vm.saveDraft(text: newValue, replyToMessageId: replyTarget?.id, for: conversationId)
                        }
                    }

                if editingTarget == nil && !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Menu {
                        Section("Aide à la rédaction IA") {
                            Button {
                                Task {
                                    if let out = await vm.rewriteDraftWithAI(text: draftText, mode: "fix") {
                                        draftText = out
                                    }
                                }
                            } label: {
                                Label("Corriger & améliorer", systemImage: "wand.and.stars")
                            }
                            Button {
                                Task {
                                    if let out = await vm.rewriteDraftWithAI(text: draftText, mode: "shorter") {
                                        draftText = out
                                    }
                                }
                            } label: {
                                Label("Raccourcir", systemImage: "arrow.down.right.and.arrow.up.left")
                            }
                            Button {
                                Task {
                                    if let out = await vm.rewriteDraftWithAI(text: draftText, mode: "professional") {
                                        draftText = out
                                    }
                                }
                            } label: {
                                Label("Rendre professionnel", systemImage: "briefcase.fill")
                            }
                            Button {
                                Task {
                                    if let out = await vm.rewriteDraftWithAI(text: draftText, mode: "friendly") {
                                        draftText = out
                                    }
                                }
                            } label: {
                                Label("Ton chaleureux", systemImage: "face.smiling.fill")
                            }
                        }
                    } label: {
                        Image(systemName: "sparkles")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(ChatMePalette.violetPulse)
                            .padding(.bottom, 7)
                    }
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
                            submitTextOrEdit(forceImmediate: true, forceSilent: true)
                        } label: {
                            Label("Envoyer en silence (sans notification)", systemImage: "bell.slash.fill")
                        }
                        Button {
                            showingSendEffectPicker = true
                        } label: {
                            Label("Envoyer avec un effet…", systemImage: "party.popper.fill")
                        }
                        Button {
                            showingSchedulePickerSheet = true
                        } label: {
                            Label("Envoyer plus tard…", systemImage: "calendar.badge.clock")
                        }
                    }
                }
            } else {
                let quickEm = conversation?.quickReactionEmoji.isEmpty == false ? (conversation?.quickReactionEmoji ?? "❤️") : "❤️"
                Button {
                    ChatMeHaptics.light()
                    let silentNow = sendSilently
                    sendSilently = false
                    Task { await vm.sendSticker(quickEm, in: conversationId, isSilent: silentNow) }
                } label: {
                    Text(quickEm)
                        .font(.system(size: 21))
                        .frame(width: 34, height: 38)
                }
                .buttonStyle(.plain)

                Button {
                    showingVideoNoteRecorder = true
                } label: {
                    Image(systemName: "video.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(activeTheme.primaryColor)
                        .frame(width: 32, height: 38)
                }
                .buttonStyle(.plain)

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

    private func submitTextOrEdit(forceImmediate: Bool = false, forceSilent: Bool = false, explicitEffect: String = "") {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let silentFlag = forceSilent || sendSilently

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
            sendSilently = false
            vm.clearDraft(for: conversationId)
            Task {
                _ = await vm.scheduleText(
                    text,
                    at: schedDate,
                    in: conversationId,
                    replyToId: replyId,
                    usePrivateRte: usePrte,
                    isSilent: silentFlag
                )
            }
        } else {
            let replyId = replyTarget?.id
            let usePrte = vm.canUsePrivateRte && (sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
            draftText = ""
            replyTarget = nil
            pendingScheduleDate = nil
            sendSilently = false
            vm.clearDraft(for: conversationId)
            Task {
                await vm.sendText(
                    text,
                    in: conversationId,
                    replyToId: replyId,
                    usePrivateRte: usePrte,
                    isSilent: silentFlag,
                    sendEffect: explicitEffect
                )
            }
        }
    }
}

// MARK: - Bulle de Message Riche (GIF Animé, Vidéo, Vocal, MailRTE `.mrte`, Réactions)

private struct MessageBubbleRow: View {
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let message: ChatMeMessage
    let myUserId: Int
    let isMine: Bool
    let isGroup: Bool
    let isReadOnlyChat: Bool
    let hasActiveReminder: Bool
    let isHighlightedReminder: Bool
    let theme: ChatMeThemePreset
    let bubbleStyle: String
    let fontScale: String
    let quickReactions: [String]
    let inlineTranslation: ChatMeInlineTranslation?
    let isTranslating: Bool
    let onReply: () -> Void
    let onOpenThread: () -> Void
    let onOpenViewOnce: () -> Void
    let onOpenDocument: (URL, String) -> Void
    let onCreateCutoutStickerFromImage: (URL) -> Void
    let onEventRsvp: (String) -> Void
    let onGameMove: (Int) -> Void
    let onToggleTask: () -> Void
    let onRemind: () -> Void
    let onRestoreOtpMail: (String) -> Void
    let onOpenDeliveryUrl: (String) -> Void
    let onReact: (String) -> Void
    let onVotePoll: (String) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onStar: () -> Void
    let onPin: () -> Void
    let onForward: () -> Void
    let onInspectMrte: () -> Void
    let onTranslate: (String) -> Void
    let onHideTranslation: () -> Void
    let onStopLiveLocation: () -> Void
    let onTapImage: (URL) -> Void
    let onTapLocation: (Double, Double) -> Void

    @State private var swipeOffset: CGFloat = 0
    @State private var showHorizontalReactionsBar: Bool = false
    @State private var isTranscriptExpanded: Bool = true
    @State private var isInvisibleInkRevealed: Bool = false

    private var resolvedCornerRadius: CGFloat {
        switch bubbleStyle {
        case "capsule": return 26
        case "minimal": return 10
        case "glass": return 20
        default: return 19
        }
    }

    private var resolvedFontSize: CGFloat {
        switch fontScale {
        case "compact": return 14
        case "large": return 17.5
        default: return 15.5
        }
    }

    private var canTranslateMessage: Bool {
        guard !message.deletedForEveryone else { return false }
        if message.kind == "voice" {
            let tr = audio.resolvedTranscript(for: message) ?? message.transcript
            return !tr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return !message.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && message.kind != "sticker"
    }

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
                                    if canTranslateMessage {
                                        Button {
                                            onTranslate("fr")
                                        } label: {
                                            Label("Traduire instantanément", systemImage: "character.bubble.fill")
                                        }

                                        Menu {
                                            ForEach([
                                                ("fr", "Français 🇫🇷"),
                                                ("en", "Anglais 🇬🇧"),
                                                ("es", "Espagnol 🇪🇸"),
                                                ("de", "Allemand 🇩🇪"),
                                                ("it", "Italien 🇮🇹"),
                                                ("pt", "Portugais 🇵🇹"),
                                                ("ar", "Arabe 🇸🇦"),
                                                ("ja", "Japonais 🇯🇵")
                                            ], id: \.0) { lang in
                                                Button(lang.1) {
                                                    onTranslate(lang.0)
                                                }
                                            }
                                        } label: {
                                            Label("Traduire vers une langue…", systemImage: "globe")
                                        }
                                    }

                                    if !message.deletedForEveryone {
                                        Button {
                                            onRemind()
                                        } label: {
                                            Label("Me rappeler ce message…", systemImage: "bell.badge.fill")
                                        }
                                    }

                                    if !isReadOnlyChat {
                                        Button {
                                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                                showHorizontalReactionsBar = true
                                            }
                                        } label: {
                                            Label("Réagir avec un emoji", systemImage: "face.smiling")
                                        }
                                        Button { onReply() } label: { Label("Répondre", systemImage: "arrowshape.turn.up.left.fill") }
                                        Button { onOpenThread() } label: { Label("Ouvrir un fil de réponses (Thread)…", systemImage: "bubble.left.and.text.bubble.right.fill") }
                                    }
                                    if message.kind == "image", !message.isViewOnce,
                                       let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                                        Button {
                                            onCreateCutoutStickerFromImage(url)
                                        } label: {
                                            Label("Créer un sticker détouré", systemImage: "sparkles.square.filled.on.square")
                                        }
                                    }
                                    if !message.otpCode.isEmpty {
                                        Button {
                                            #if canImport(UIKit)
                                            UIPasteboard.general.string = message.otpCode
                                            #endif
                                        } label: {
                                            Label("Copier le code (\(message.otpCode))", systemImage: "key.fill")
                                        }
                                    }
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

                    if message.threadRepliesCount > 0 && !message.deletedForEveryone {
                        Button {
                            onOpenThread()
                        } label: {
                            Label(
                                "\(message.threadRepliesCount) réponse\(message.threadRepliesCount > 1 ? "s" : "") dans le fil",
                                systemImage: "arrow.turn.down.right"
                            )
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.primaryColor)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(theme.primaryColor.opacity(0.13)))
                        }
                        .buttonStyle(.plain)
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
        } else if message.kind == "custom_sticker" && !message.deletedForEveryone {
            if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFit()
                    } else {
                        ProgressView()
                    }
                }
                .frame(width: 148, height: 148)
            }
        } else if message.kind == "video_note" && !message.deletedForEveryone {
            if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                VideoNoteCircularBubbleView(url: url, durationSeconds: message.durationSeconds)
            }
        } else if message.isViewOnce && !message.deletedForEveryone {
            Button {
                if !message.isViewOnceConsumed {
                    onOpenViewOnce()
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: message.isViewOnceConsumed ? "circle.dashed" : "1.circle.fill")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(message.isViewOnceConsumed ? .secondary : ChatMePalette.aquaMint)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(message.isViewOnceConsumed ? "Média à vue unique ouvert" : (message.kind == "video" ? "Vidéo à vue unique" : "Photo à vue unique"))
                            .font(.system(size: 14.5, weight: .bold))
                        Text(message.isViewOnceConsumed ? "Ce contenu s'est autodétruit." : "Toucher pour consulter une seule fois")
                            .font(.system(size: 11.5))
                            .opacity(0.8)
                    }
                }
                .foregroundStyle(isMine ? .white : ChatMePalette.primaryText(for: colorScheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 11)
                .background(
                    RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous)
                        .fill(isMine ? AnyShapeStyle(theme.bubbleGradient) : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
                )
            }
            .buttonStyle(.plain)
            .disabled(message.isViewOnceConsumed)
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
                    locationBubbleContent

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

                case "otp":
                    otpBubbleContent

                case "delivery":
                    deliveryBubbleContent

                case "file":
                    fileDocumentBubbleContent

                case "event":
                    if let ev = message.eventPayload {
                        EventBubbleCardView(event: ev, myUserId: myUserId, isMine: isMine, onRSVP: onEventRsvp)
                    } else {
                        Text(message.body).font(.system(size: resolvedFontSize))
                    }

                case "game":
                    if let gm = message.gamePayload {
                        MiniGameBubbleCardView(game: gm, myUserId: myUserId, isMine: isMine, onMove: onGameMove)
                    } else {
                        Text(message.body).font(.system(size: resolvedFontSize))
                    }

                case "music":
                    if let mus = message.musicPayload {
                        MusicTrackBubbleCardView(music: mus, isMine: isMine)
                    } else {
                        Text(message.body).font(.system(size: resolvedFontSize))
                    }

                case "task":
                    Button {
                        onToggleTask()
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: message.taskPayload?.done == true ? "checkmark.square.fill" : "square")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(message.taskPayload?.done == true ? ChatMePalette.onlineGreen : (isMine ? .white : theme.primaryColor))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(message.body)
                                    .font(.system(size: 15, weight: .bold))
                                    .strikethrough(message.taskPayload?.done == true)
                                if let by = message.taskPayload?.completedBy, !by.isEmpty {
                                    Text("Terminée par \(by)")
                                        .font(.system(size: 11))
                                        .opacity(0.82)
                                } else {
                                    Text("Toucher pour cocher")
                                        .font(.system(size: 11))
                                        .opacity(0.75)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)

                case "book":
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 10) {
                            if let b = message.bookPayload, !b.coverUrl.isEmpty, let cURL = URL(string: b.coverUrl) {
                                AsyncImage(url: cURL) { phase in
                                    if case .success(let img) = phase {
                                        img.resizable().scaledToFill()
                                    } else {
                                        Color.black.opacity(0.2)
                                    }
                                }
                                .frame(width: 42, height: 60)
                                .clipShape(RoundedRectangle(cornerRadius: 7))
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("LIVRIA STORE")
                                    .font(.system(size: 10, weight: .black, design: .rounded))
                                    .opacity(0.8)
                                Text(message.bookPayload?.title ?? message.body)
                                    .font(.system(size: 14.5, weight: .bold))
                                if let aut = message.bookPayload?.author, !aut.isEmpty {
                                    Text(aut).font(.system(size: 12)).opacity(0.85)
                                }
                            }
                        }
                        if let u = message.bookPayload?.url, !u.isEmpty {
                            Button {
                                onOpenDeliveryUrl(u)
                            } label: {
                                Label("Voir sur Livria Store", systemImage: "book.fill")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Color.black.opacity(0.18)))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                default:
                    if message.sendEffect == "invisible_ink" && !isInvisibleInkRevealed {
                        ZStack {
                            Text(message.body)
                                .font(.system(size: resolvedFontSize))
                                .blur(radius: 10)
                            Label("Encre invisible · toucher pour révéler", systemImage: "sparkles")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Color.black.opacity(0.45)))
                                .foregroundStyle(.white)
                        }
                        .onTapGesture {
                            withAnimation(.easeOut(duration: 0.35)) {
                                isInvisibleInkRevealed = true
                            }
                            ChatMeHaptics.light()
                        }
                    } else {
                        Text(message.body)
                            .font(.system(size: resolvedFontSize, weight: message.sendEffect == "slam" ? .heavy : .regular))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if isTranslating && !message.deletedForEveryone {
                    HStack(spacing: 7) {
                        ProgressView()
                            .scaleEffect(0.75)
                            .tint(isMine ? .white : theme.primaryColor)
                        Text("Traduction instantanée…")
                            .font(.system(size: 12, weight: .semibold))
                            .opacity(0.88)
                    }
                    .padding(.top, 2)
                } else if let tr = inlineTranslation, !message.deletedForEveryone {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: "globe")
                                .font(.system(size: 10.5, weight: .bold))
                            Text("Traduit (\(tr.detectedSourceLang) → \(tr.targetLang))")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                            Spacer(minLength: 6)
                            Button {
                                onHideTranslation()
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12.5))
                                    .opacity(0.8)
                            }
                            .buttonStyle(.plain)
                        }
                        .opacity(0.88)

                        Text(tr.translatedText)
                            .font(.system(size: max(13.5, resolvedFontSize - 1)))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(isMine ? Color.black.opacity(0.22) : theme.primaryColor.opacity(0.1))
                    )
                }
            }
            .foregroundStyle(isMine ? Color.white : ChatMePalette.primaryText(for: colorScheme))
            .padding(.horizontal, 13)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous)
                    .fill(
                        isMine
                            ? AnyShapeStyle(theme.bubbleGradient.opacity(bubbleStyle == "glass" ? 0.80 : 1.0))
                            : (bubbleStyle == "glass"
                                ? AnyShapeStyle(.ultraThinMaterial)
                                : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: resolvedCornerRadius, style: .continuous)
                            .stroke(
                                isHighlightedReminder
                                    ? ChatMePalette.starAmber
                                    : (bubbleStyle == "glass" ? Color.white.opacity(0.28) : Color.clear),
                                lineWidth: isHighlightedReminder ? 2.4 : 1
                            )
                    )
            )
        }
    }

    private var fileDocumentBubbleContent: some View {
        let fName = message.mediaName.isEmpty ? "Document partagé" : message.mediaName
        let sizeStr = ByteCountFormatter.string(fromByteCount: max(0, message.mediaSize), countStyle: .file)

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                    onOpenDocument(url, fName)
                }
            } label: {
                HStack(spacing: 11) {
                    Image(systemName: fName.lowercased().hasSuffix(".pdf") ? "doc.richtext.fill" : "doc.zipper")
                        .font(.system(size: 24, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 11).fill(Color.black.opacity(0.18)))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(fName)
                            .font(.system(size: 14.5, weight: .bold))
                            .lineLimit(2)
                        Text("\(sizeStr) · Toucher pour ouvrir")
                            .font(.system(size: 11.5))
                            .opacity(0.82)
                    }
                }
            }
            .buttonStyle(.plain)

            if !message.body.isEmpty {
                Text(message.body)
                    .font(.system(size: 14))
            }
        }
        .frame(minWidth: 220, alignment: .leading)
    }

    private var otpBubbleContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(ChatMePalette.aquaMint)
                Text("Code OTP chiffré (.mrte) · 10 min")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.aquaMint)
            }

            if !message.otpCode.isEmpty {
                HStack(spacing: 10) {
                    Text(message.otpCode)
                        .font(.system(size: 24, weight: .black, design: .monospaced))
                        .kerning(2)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.primary.opacity(0.08))
                        )

                    Button {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = message.otpCode
                        #endif
                        ChatMeHaptics.success()
                    } label: {
                        Label("Copier", systemImage: "doc.on.doc.fill")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(Capsule().fill(ChatMePalette.electricBlue))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }

            if !message.body.isEmpty {
                Text(message.body)
                    .font(.system(size: 13.5))
                    .opacity(0.92)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !message.otpInterceptId.isEmpty {
                Divider().opacity(0.35)
                Button {
                    onRestoreOtpMail(message.otpInterceptId)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.uturn.backward.circle.fill")
                            .font(.system(size: 12.5))
                        Text("Détecté à tort ? Restaurer ce mail dans Viple Mail")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minWidth: 235, alignment: .leading)
    }

    private var deliveryBubbleContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(ChatMePalette.starAmber)
                Text(message.locationLabel.isEmpty ? "Suivi Viple Delivery" : "Colis · \(message.locationLabel)")
                    .font(.system(size: 11.5, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.starAmber)
                    .lineLimit(1)
            }

            Text(message.body)
                .font(.system(size: resolvedFontSize))
                .fixedSize(horizontal: false, vertical: true)

            if !message.addressText.isEmpty && message.addressText.hasPrefix("http") {
                Button {
                    onOpenDeliveryUrl(message.addressText)
                } label: {
                    Label("Ouvrir le suivi Viple Delivery", systemImage: "arrow.up.right.circle.fill")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                        .foregroundStyle(ChatMePalette.electricBlue)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minWidth: 230, alignment: .leading)
    }

    @ViewBuilder
    private var locationBubbleContent: some View {
        let lat = message.latitude ?? 48.8566
        let lon = message.longitude ?? 2.3522
        let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
        let region = MKCoordinateRegion(
            center: coord,
            span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
        )

        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topLeading) {
                Map(initialPosition: .region(region)) {
                    Annotation(message.senderName, coordinate: coord) {
                        ChatMeAvatarView(
                            name: message.senderName,
                            avatarUrl: message.senderAvatarUrl,
                            colorHex: message.senderAvatarColor,
                            size: 34,
                            isOnline: message.isLiveLocationActive
                        )
                        .padding(2)
                        .background(Circle().fill(Color.white))
                        .shadow(radius: 4)
                    }
                }
                .allowsHitTesting(false)
                .frame(width: 232, height: 132)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                if message.isLiveLocationActive {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(ChatMePalette.onlineGreen)
                            .frame(width: 7, height: 7)
                        Text("EN DIRECT")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.black.opacity(0.72)))
                    .padding(8)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(message.locationLabel.isEmpty ? "Position partagée" : message.locationLabel)
                    .font(.system(size: 14.5, weight: .bold))
                if !message.addressText.isEmpty {
                    Text(message.addressText)
                        .font(.system(size: 12))
                        .opacity(0.88)
                        .lineLimit(2)
                }
                if message.isLiveLocationActive {
                    let untilLabel = ChatMeDateFormatter.messageClockTime(from: message.liveUntilUtc)
                    let speedSuffix = message.speedMps > 1.0 ? " · \(Int((message.speedMps * 3.6).rounded())) km/h" : ""
                    Text("Jusqu'à \(untilLabel)\(speedSuffix)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .opacity(0.88)
                }
            }

            HStack(spacing: 8) {
                Button {
                    onTapLocation(lat, lon)
                } label: {
                    Label("Itinéraire Plans", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isMine ? Color.white.opacity(0.22) : theme.primaryColor.opacity(0.14)))
                }
                .buttonStyle(.plain)

                if isMine && message.isLiveLocationActive {
                    Button {
                        onStopLiveLocation()
                    } label: {
                        Text("Arrêter")
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(ChatMePalette.dangerRed.opacity(0.88)))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: 232, alignment: .leading)
    }

    private var voiceNoteContent: some View {
        let isThisPlaying = audio.playingMessageId == message.id && audio.isPlayingAudio
        let prog = audio.playingMessageId == message.id ? audio.playbackProgress : 0.0
        let transcriptText = audio.resolvedTranscript(for: message)
        let isTranscribing = audio.transcribingMessageIds.contains(message.id)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    Task { await audio.togglePlayback(for: message) }
                } label: {
                    Image(systemName: isThisPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(isMine ? theme.primaryColor : .white)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(isMine ? Color.white : theme.primaryColor))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    ChatMeWaveformBarsView(
                        samples: message.waveform,
                        progress: prog,
                        activeColor: isMine ? .white : theme.primaryColor,
                        inactiveColor: isMine ? .white.opacity(0.38) : theme.primaryColor.opacity(0.32)
                    )

                    HStack(spacing: 8) {
                        Text(ChatMeDateFormatter.durationLabel(seconds: message.durationSeconds))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .opacity(0.84)

                        Spacer(minLength: 4)

                        // Sélecteur direct de vitesse x1 / x1,5 / x2
                        HStack(spacing: 3) {
                            ForEach(ChatMeAudioEngine.supportedRates, id: \.self) { rate in
                                let selected = abs(audio.playbackRate - rate) < 0.08
                                Button {
                                    audio.setPlaybackRate(rate)
                                } label: {
                                    Text(ChatMeAudioEngine.formatRateLabel(rate))
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule().fill(
                                                selected
                                                    ? (isMine ? Color.white : theme.primaryColor)
                                                    : Color.black.opacity(0.18)
                                            )
                                        )
                                        .foregroundStyle(
                                            selected
                                                ? (isMine ? theme.primaryColor : Color.white)
                                                : (isMine ? Color.white.opacity(0.9) : ChatMePalette.primaryText(for: colorScheme))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            // Bloc de transcription automatique
            if isTranscribing {
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.72)
                        .tint(isMine ? .white : theme.primaryColor)
                    Text("Transcription automatique…")
                        .font(.system(size: 11.5, weight: .medium))
                        .opacity(0.85)
                }
                .padding(.top, 1)
            } else if let tr = transcriptText, !tr.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            isTranscriptExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "waveform.and.mic")
                                .font(.system(size: 10, weight: .bold))
                            Text("Transcription")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            Spacer(minLength: 4)
                            Image(systemName: isTranscriptExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .opacity(0.84)
                    }
                    .buttonStyle(.plain)

                    if isTranscriptExpanded {
                        Text("« \(tr) »")
                            .font(.system(size: 13.5))
                            .fixedSize(horizontal: false, vertical: true)
                            .opacity(0.95)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isMine ? Color.black.opacity(0.18) : Color.primary.opacity(0.06))
                )
            } else {
                Button {
                    Task { await audio.ensureTranscript(for: message, forceRetry: true) }
                } label: {
                    Label("Transcrire ce message vocal", systemImage: "text.quote")
                        .font(.system(size: 11.5, weight: .semibold))
                        .opacity(0.85)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minWidth: 215)
        .task(id: message.id) {
            await audio.ensureTranscript(for: message)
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
            if hasActiveReminder {
                Image(systemName: "bell.badge.fill")
                    .font(.system(size: 9.5))
                    .foregroundStyle(ChatMePalette.starAmber)
            }
            if message.isSilent {
                HStack(spacing: 2) {
                    Image(systemName: "bell.slash.fill")
                        .font(.system(size: 9))
                    Text("Silencieux")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .foregroundStyle(ChatMePalette.violetPulse)
            }
            if !message.ephemeralPolicy.isEmpty {
                Image(systemName: "hourglass")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(ChatMePalette.violetPulse)
            }
            if message.isHdMedia {
                Text("HD")
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.2)))
                    .foregroundStyle(ChatMePalette.electricBlue)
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
