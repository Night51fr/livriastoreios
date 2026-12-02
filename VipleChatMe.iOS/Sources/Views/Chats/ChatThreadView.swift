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
        let types = item.supportedContentTypes
        let isMovie = types.contains(where: { $0.conforms(to: .movie) || $0.conforms(to: .video) })
        let isGif = types.contains(where: { $0.conforms(to: .gif) })

        if isMovie {
            if let movie = try? await item.loadTransferable(type: ChatMeMovieFileTransferable.self),
               let data = try? Data(contentsOf: movie.fileURL),
               !data.isEmpty {
                let ext = movie.fileURL.pathExtension.lowercased()
                let mime = ext == "mov" ? "video/quicktime" : "video/mp4"
                await vm.sendPhotoOrVideo(
                    data: data,
                    fileName: "video_\(Int(Date().timeIntervalSince1970)).\(ext.isEmpty ? "mp4" : ext)",
                    mimeType: mime,
                    explicitKind: "video",
                    caption: caption,
                    in: conversationId,
                    replyToId: replyId
                )
                try? FileManager.default.removeItem(at: movie.fileURL)
                draftText = ""
                replyTarget = nil
                return
            }
        }

        if let rawData = try? await item.loadTransferable(type: Data.self), !rawData.isEmpty {
            let hasGifHeader = rawData.count >= 4 && String(data: rawData.prefix(3), encoding: .ascii) == "GIF"
            if isGif || hasGifHeader {
                await vm.sendPhotoOrVideo(
                    data: rawData,
                    fileName: "gif_\(Int(Date().timeIntervalSince1970)).gif",
                    mimeType: "image/gif",
                    explicitKind: "gif",
                    caption: caption,
                    in: conversationId,
                    replyToId: replyId
                )
            } else {
                #if canImport(UIKit)
                let normalizedData = UIImage(data: rawData)?.jpegData(compressionQuality: 0.88) ?? rawData
                #else
                let normalizedData = rawData
                #endif
                await vm.sendPhotoOrVideo(
                    data: normalizedData,
                    fileName: "photo_\(Int(Date().timeIntervalSince1970)).jpg",
                    mimeType: "image/jpeg",
                    explicitKind: "image",
                    caption: caption,
                    in: conversationId,
                    replyToId: replyId
                )
            }
            draftText = ""
            replyTarget = nil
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
                    Image(systemName: editingTarget != nil ? "checkmark" : "paperplane.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(activeTheme.bubbleGradient))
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

    private func submitTextOrEdit() {
        let text = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        draftText = ""

        if let editMsg = editingTarget {
            editingTarget = nil
            Task { await vm.editMessage(messageId: editMsg.id, newBody: text, in: conversationId) }
        } else {
            let replyId = replyTarget?.id
            let usePrte = vm.canUsePrivateRte && (sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
            replyTarget = nil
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
