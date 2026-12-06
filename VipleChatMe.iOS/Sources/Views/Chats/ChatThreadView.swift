import SwiftUI
import PhotosUI
import MapKit
import CoreLocation
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Routes Modales Unifiées (1 seul `.sheet(item:)` & 1 seul `.fullScreenCover(item:)` • Stack-Safe)

internal enum ChatThreadModalSheet: Identifiable {
    case info
    case gifPicker
    case search
    case pollComposer
    case shareContact
    case forward(ChatMeMessage)
    case mrteInspector(ChatMeMessage)
    case schedulePicker
    case scheduledQueue
    case editScheduled(ChatMeScheduledMessage)
    case liveLocation
    case themeStudio
    case remind(ChatMeMessage)
    case otpRecovery
    case followParcel
    case videoNoteRecorder
    case sendEffectPicker
    case eventComposer
    case musicShare
    case miniGameLauncher
    case topicCreator
    case nicknames
    case groupModeration
    case report
    case aiSummary
    case thread(ChatMeMessage)
    case quickLook(url: URL, name: String)

    var id: String {
        switch self {
        case .info: return "info"
        case .gifPicker: return "gifPicker"
        case .search: return "search"
        case .pollComposer: return "pollComposer"
        case .shareContact: return "shareContact"
        case .forward(let m): return "forward_\(m.id)"
        case .mrteInspector(let m): return "mrte_\(m.id)"
        case .schedulePicker: return "schedulePicker"
        case .scheduledQueue: return "scheduledQueue"
        case .editScheduled(let s): return "editSched_\(s.id)"
        case .liveLocation: return "liveLocation"
        case .themeStudio: return "themeStudio"
        case .remind(let m): return "remind_\(m.id)"
        case .otpRecovery: return "otpRecovery"
        case .followParcel: return "followParcel"
        case .videoNoteRecorder: return "videoNoteRecorder"
        case .sendEffectPicker: return "sendEffectPicker"
        case .eventComposer: return "eventComposer"
        case .musicShare: return "musicShare"
        case .miniGameLauncher: return "miniGameLauncher"
        case .topicCreator: return "topicCreator"
        case .nicknames: return "nicknames"
        case .groupModeration: return "groupModeration"
        case .report: return "report"
        case .aiSummary: return "aiSummary"
        case .thread(let m): return "thread_\(m.id)"
        case .quickLook(let url, _): return "ql_\(url.absoluteString)"
        }
    }
}

internal enum ChatThreadFullScreenCover: Identifiable {
    case photoViewer(URL)
    case viewOnce(messageId: Int, url: URL, kind: String)
    #if canImport(UIKit)
    case photoEditor(id: UUID, image: UIImage)
    #endif

    var id: String {
        switch self {
        case .photoViewer(let u): return "pv_\(u.absoluteString)"
        case .viewOnce(let mid, _, _): return "vo_\(mid)"
        #if canImport(UIKit)
        case .photoEditor(let uid, _): return "ed_\(uid.uuidString)"
        #endif
        }
    }
}

// MARK: - Coordinateur d'État sur le Tas (réduit `MemoryLayout<ChatThreadView>.size` de ~1 400 B à ~32 B)

@MainActor
internal final class ChatThreadCoordinator: ObservableObject {
    @Published var draftText: String = ""
    @Published var replyTarget: ChatMeMessage? = nil
    @Published var editingTarget: ChatMeMessage? = nil
    @Published var selectedPhotoItem: PhotosPickerItem? = nil
    @Published var stickerCutoutPhotoItem: PhotosPickerItem? = nil
    @Published var showingStickerTray: Bool = false
    @Published var sendNextAsPrivateRte: Bool = false
    @Published var pendingScheduleDate: Date? = nil
    @Published var sendSilently: Bool = false
    @Published var showingFileImporter: Bool = false
    @Published var showingBlockConfirmAlert: Bool = false
    @Published var isComposerFocused: Bool = false
    @Published var composerMeasuredHeight: CGFloat = 38

    @Published var activeSheet: ChatThreadModalSheet? = nil
    @Published var activeFullScreen: ChatThreadFullScreenCover? = nil

    func submitTextOrEdit(
        vm: ChatMeViewModel,
        conversationId: Int,
        conversation: ChatMeConversation?,
        forceImmediate: Bool = false,
        forceSilent: Bool = false,
        explicitEffect: String = ""
    ) {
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
                activeSheet = .schedulePicker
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

    func handlePickedPhotoOrVideoItem(
        _ item: PhotosPickerItem,
        vm: ChatMeViewModel,
        conversationId: Int
    ) async {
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
                    activeFullScreen = .photoEditor(id: UUID(), image: editableUIImg)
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
}

// MARK: - Fil de Discussion Temps Réel « Viple ChatMe » (`ChatThreadView` • Arbre Générique Ultra-Plat)

public struct ChatThreadView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine

    public let conversationId: Int
    @StateObject private var coord = ChatThreadCoordinator()

    public init(conversationId: Int) {
        self.conversationId = conversationId
    }

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    public var body: some View {
        ZStack {
            ChatThreadWallpaperBackgroundView(conversationId: conversationId)
                .ignoresSafeArea()

            ChatThreadMainColumnView(conversationId: conversationId, coord: coord)

            if let screenEff = vm.activeScreenEffect {
                FullScreenMessageEffectOverlay(effect: screenEff)
                    .zIndex(90)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ChatThreadPrincipalTitleButton(conversationId: conversationId, coord: coord)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                ChatThreadTrailingToolbarItems(conversationId: conversationId, coord: coord)
            }
        }
        .modifier(ChatThreadLifecycleModifier(conversationId: conversationId, coord: coord))
        .sheet(item: $coord.activeSheet) { route in
            ChatThreadSheetHostView(route: route, conversationId: conversationId, coord: coord)
                .environmentObject(vm)
                .environmentObject(audio)
        }
        .fullScreenCover(item: $coord.activeFullScreen) { route in
            ChatThreadFullScreenHostView(route: route, conversationId: conversationId, coord: coord)
                .environmentObject(vm)
        }
        .fileImporter(
            isPresented: $coord.showingFileImporter,
            allowedContentTypes: [.item, .pdf, .archive, .audio, .data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let fileURL = urls.first {
                let cap = coord.draftText.trimmingCharacters(in: .whitespacesAndNewlines)
                let repId = coord.replyTarget?.id
                let silentNow = coord.sendSilently
                coord.draftText = ""
                coord.replyTarget = nil
                coord.sendSilently = false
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
        .alert("Bloquer \(conversation?.peer?.displayName ?? "ce contact") ?", isPresented: $coord.showingBlockConfirmAlert) {
            Button("Annuler", role: .cancel) {}
            Button("Bloquer", role: .destructive) {
                if let peer = conversation?.peer {
                    Task { await vm.blockUser(peerUserId: peer.id) }
                }
            }
        } message: {
            Text("Cette personne ne pourra plus vous envoyer de messages ni vous appeler sur Viple ChatMe.")
        }
    }
}

// MARK: - Cycle de Vie Isolé dans un ViewModifier Dédié

private struct ChatThreadLifecycleModifier: ViewModifier {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.scenePhase) private var scenePhase

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    func body(content: Content) -> some View {
        content
            .onAppear {
                vm.activeOpenConversationId = conversationId
                if coord.editingTarget == nil && coord.draftText.isEmpty {
                    let saved = vm.draftText(for: conversationId)
                    if !saved.isEmpty {
                        coord.draftText = saved
                    }
                    let msgs = vm.messagesByConversation[conversationId] ?? []
                    if let savedReplyId = vm.draftReplyMessageId(for: conversationId),
                       let found = msgs.first(where: { $0.id == savedReplyId }) {
                        coord.replyTarget = found
                    }
                }
            }
            .task(id: conversationId) {
                vm.activeOpenConversationId = conversationId
                if coord.editingTarget == nil {
                    coord.draftText = vm.draftText(for: conversationId)
                }
                ChatMeAPIClient.shared.ensureWebSocketConnected()
                await vm.loadMessages(for: conversationId)
                if coord.editingTarget == nil, coord.replyTarget == nil,
                   let savedReplyId = vm.draftReplyMessageId(for: conversationId),
                   let found = (vm.messagesByConversation[conversationId] ?? []).first(where: { $0.id == savedReplyId }) {
                    coord.replyTarget = found
                }

                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    guard !Task.isCancelled else { break }
                    guard scenePhase == .active, vm.activeOpenConversationId == conversationId else { continue }
                    ChatMeAPIClient.shared.ensureWebSocketConnected()
                    await vm.pollOpenConversationMessages(for: conversationId)
                }
            }
            .onDisappear {
                if coord.editingTarget == nil {
                    vm.saveDraft(text: coord.draftText, replyToMessageId: coord.replyTarget?.id, for: conversationId)
                }
                if vm.activeOpenConversationId == conversationId {
                    vm.activeOpenConversationId = nil
                }
                vm.notifyTyping(in: conversationId, active: false)
            }
            .modifier(ChatThreadValueObserversModifier(conversationId: conversationId, coord: coord))
    }
}

private struct ChatThreadValueObserversModifier: ViewModifier {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.scenePhase) private var scenePhase

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    func body(content: Content) -> some View {
        content
            .onChange(of: vm.conversationRefreshNonce) { _, _ in
                guard vm.activeOpenConversationId == conversationId else { return }
                ChatMeAPIClient.shared.ensureWebSocketConnected()
                Task { await vm.pollOpenConversationMessages(for: conversationId) }
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase != .active && coord.editingTarget == nil {
                    vm.saveDraft(text: coord.draftText, replyToMessageId: coord.replyTarget?.id, for: conversationId)
                }
                if newPhase == .active && vm.activeOpenConversationId == conversationId {
                    ChatMeAPIClient.shared.ensureWebSocketConnected()
                    Task { await vm.pollOpenConversationMessages(for: conversationId) }
                }
            }
            .onChange(of: coord.replyTarget?.id) { _, newReplyId in
                if coord.editingTarget == nil {
                    vm.saveDraft(text: coord.draftText, replyToMessageId: newReplyId, for: conversationId)
                }
            }
            .onChange(of: coord.selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    await coord.handlePickedPhotoOrVideoItem(newItem, vm: vm, conversationId: conversationId)
                    coord.selectedPhotoItem = nil
                }
            }
            .onChange(of: coord.stickerCutoutPhotoItem) { _, item in
                guard let item else { return }
                Task {
                    #if canImport(UIKit)
                    if let raw = try? await item.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: raw),
                       let png = SubjectCutoutExtractor.isolateSubjectPNG(from: uiImg) {
                        await vm.createAndSaveCutoutSticker(pngData: png, label: "Sticker", sendToConversationId: conversationId)
                    }
                    #endif
                    coord.stickerCutoutPhotoItem = nil
                }
            }
    }
}

// MARK: - Colonne Centrale & Arrière-Plan Nominaux

private struct ChatThreadMainColumnView: View {
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        VStack(spacing: 0) {
            if !coord.isComposerFocused {
                ChatThreadTopBannersView(conversationId: conversationId, coord: coord)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }

            ChatThreadMessagesScrollView(conversationId: conversationId, coord: coord)

            if coord.showingStickerTray && !coord.isComposerFocused {
                ChatThreadStickerTrayView(conversationId: conversationId, coord: coord)
            }

            ChatThreadComposerSectionView(conversationId: conversationId, coord: coord)
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: coord.isComposerFocused)
    }
}

private struct ChatThreadWallpaperBackgroundView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int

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

    var body: some View {
        let dim = conversation?.wallpaperDimming ?? 0.32
        let blurVal = conversation?.wallpaperBlur ?? 0
        let pattern = conversation?.wallpaperPattern ?? "none"

        GeometryReader { geo in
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
}

// MARK: - Barre de Navigation (Titre + Bouton Appel Audio & Menu Complet)

private struct ChatThreadPrincipalTitleButton: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    private var subtitleIsActive: Bool {
        guard let conv = conversation, !conv.isReadOnly else { return false }
        return !conv.typingUsers.isEmpty || conv.isOnline
    }

    private var subtitleText: String {
        guard let conv = conversation else { return "" }
        if conv.isOtpService { return "Codes OTP (.mrte) · Lecture seule" }
        if conv.isDeliveryService { return "Suivi Viple Delivery · Lecture seule" }
        if conv.isNewswireService { return "Actualités officielles Cenelis · Lecture seule" }
        if conv.isReadOnly { return "Service vérifié · Lecture seule" }
        if let t = conv.typingUsers.first {
            return t.kind == "voice" ? "Enregistre un vocal…" : "En train d'écrire…"
        }
        if conv.isChannel { return "Canal · \(conv.members.count) membre(s)" }
        if conv.isGroup { return "\(conv.members.count) participants · toucher pour infos" }
        if conv.peer?.handle == "chatme" { return "Compte officiel @chatme" }
        if conv.isOnline { return "En ligne" }
        if conv.peer?.usesChatMe == true,
           let seen = conv.peer?.lastSeenUtc,
           let realSeen = ChatMeDateFormatter.realSyncedLastSeenText(from: seen) {
            return realSeen
        }
        return ""
    }

    var body: some View {
        Button {
            coord.activeSheet = .info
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

                    Text(subtitleText)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(subtitleIsActive ? ChatMePalette.aquaMint : ChatMePalette.secondaryText(for: colorScheme))
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ChatThreadTrailingToolbarItems: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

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

    var body: some View {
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
            ChatThreadTrailingMenuPrimaryItems(conversationId: conversationId, coord: coord)
            ChatThreadTrailingMenuToolsItems(conversationId: conversationId, coord: coord)
            ChatThreadTrailingMenuModerationItems(conversationId: conversationId, coord: coord)
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(activeTheme.primaryColor)
        }
    }
}

private struct ChatThreadTrailingMenuPrimaryItems: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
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
            coord.activeSheet = .search
        } label: {
            Label("Recherche", systemImage: "magnifyingglass")
        }

        if conversation?.isReadOnly != true {
            Menu {
                Button {
                    Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "off") }
                } label: {
                    Label("Désactivé", systemImage: (conversation?.hasActiveEphemeralMode != true) ? "checkmark.circle.fill" : "circle")
                }
                Button {
                    Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "after_read") }
                } label: {
                    Label("Après lecture", systemImage: (conversation?.ephemeralMode == "after_read") ? "checkmark.circle.fill" : "eye.trianglebadge.exclamationmark")
                }
                Button {
                    Task { await vm.updateConversationSettings(conversationId: conversationId, ephemeralMode: "24h") }
                } label: {
                    Label("Après 24 heures", systemImage: (conversation?.ephemeralMode == "24h") ? "checkmark.circle.fill" : "clock.arrow.circlepath")
                }
            } label: {
                Label(
                    conversation?.hasActiveEphemeralMode == true ? "Mode éphémère (actif)" : "Mode éphémère",
                    systemImage: "hourglass"
                )
            }
        }
    }
}

private struct ChatThreadTrailingMenuToolsItems: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    private var scheduledCount: Int {
        (vm.scheduledMessagesByConversation[conversationId] ?? []).count
    }

    var body: some View {
        Divider()

        Button {
            coord.activeSheet = .aiSummary
        } label: {
            Label("Résumer les messages (IA)", systemImage: "sparkles")
        }

        if conversation?.isReadOnly != true {
            Button {
                coord.activeSheet = .musicShare
            } label: {
                Label("Écouter ensemble", systemImage: "music.quarternote.3")
            }

            Button {
                coord.activeSheet = .nicknames
            } label: {
                Label("Surnoms dans la discussion", systemImage: "tag.fill")
            }

            if conversation?.isGroup == true {
                Button {
                    coord.activeSheet = .topicCreator
                } label: {
                    Label("Nouveau sujet (Topic)", systemImage: "bubble.left.and.text.bubble.right.fill")
                }

                Button {
                    coord.activeSheet = .groupModeration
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

        if scheduledCount > 0 {
            Button {
                coord.activeSheet = .scheduledQueue
            } label: {
                Label("Messages programmés (\(scheduledCount))", systemImage: "clock.badge.checkmark")
            }
        }
    }
}

private struct ChatThreadTrailingMenuModerationItems: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        if conversation?.isReadOnly != true {
            Divider()

            Button {
                coord.activeSheet = .report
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
                        coord.showingBlockConfirmAlert = true
                    } label: {
                        Label("Bloquer", systemImage: "hand.raised.fill")
                    }
                }
            }
        }
    }
}

// MARK: - Bandeaux Supérieurs Nominaux

private struct ChatThreadTopBannersView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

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

    private var scheduledMessages: [ChatMeScheduledMessage] {
        vm.scheduledMessagesByConversation[conversationId] ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            ChatThreadSecurityAndModeBannersView(conversationId: conversationId, coord: coord)

            if conversation?.hasActiveGroupCall == true {
                ChatThreadActiveGroupCallBannerView(conversationId: conversationId)
            }

            if let ws = conversation?.watchSession {
                WatchTogetherBannerView(session: ws)
                    .environmentObject(vm)
            }

            if let topics = conversation?.topics, !topics.isEmpty {
                ChatThreadTopicsBarView(conversationId: conversationId, topics: topics, theme: activeTheme, coord: coord)
            }

            if let pinned = conversation?.pinnedMessage {
                ChatThreadPinnedBannerView(conversationId: conversationId, pinned: pinned, theme: activeTheme)
            }

            if !scheduledMessages.isEmpty {
                ChatThreadScheduledSummaryBannerView(scheduledMessages: scheduledMessages) {
                    coord.activeSheet = .scheduledQueue
                }
            }
        }
    }
}

private struct ChatThreadSecurityAndModeBannersView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        if conversation?.privateRteEnabled == true || (vm.canUsePrivateRte && coord.sendNextAsPrivateRte) {
            HStack(spacing: 8) {
                Image(systemName: "key.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(chatMeHex: "#10B981"))
                Text("Cenelis PrivateRTE actif · Aucune clé détenue par Cenelis")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Spacer()
                if coord.sendNextAsPrivateRte && conversation?.privateRteEnabled != true {
                    Button {
                        coord.sendNextAsPrivateRte = false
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
        } else if conversation?.mailRteEnabled == true {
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

        if conversation?.hasActiveEphemeralMode == true {
            let mode = conversation?.ephemeralMode ?? "off"
            let text = mode == "after_read"
                ? "Mode éphémère · Effacement automatique après lecture"
                : "Mode éphémère · Effacement automatique après 24 heures"

            HStack(spacing: 8) {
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
    }
}

private struct ChatThreadActiveGroupCallBannerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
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
}

private struct ChatThreadTopicsBarView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let topics: [ChatMeTopic]
    let theme: ChatMeThemePreset
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        let currentTopicId = vm.activeTopicIdByConversation[conversationId]
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    Task { await vm.selectTopic(nil, in: conversationId) }
                } label: {
                    Text("# Général")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(currentTopicId == nil ? theme.primaryColor : ChatMePalette.subtleFill(for: colorScheme)))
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
                    coord.activeSheet = .topicCreator
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(theme.primaryColor)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        .background(ChatMePalette.cardBackground(for: colorScheme).opacity(0.94))
    }
}

private struct ChatThreadPinnedBannerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let pinned: ChatMePinnedMessageSummary
    let theme: ChatMeThemePreset

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pin.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(theme.primaryColor)

            VStack(alignment: .leading, spacing: 1) {
                Text("Message épinglé")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(theme.primaryColor)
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
}

private struct ChatThreadScheduledSummaryBannerView: View {
    @Environment(\.colorScheme) private var colorScheme
    let scheduledMessages: [ChatMeScheduledMessage]
    let onOpenQueue: () -> Void

    var body: some View {
        Button(action: onOpenQueue) {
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
}

// MARK: - Liste Défilante des Messages & Envois Programmés

private struct ChatThreadMessagesScrollView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.openURL) private var openURL

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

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

    private var quickReactions: [String] {
        let fav = conversation?.quickReactionEmoji.trimmingCharacters(in: .whitespacesAndNewlines) ?? "❤️"
        let base = ["❤️", "😂", "😮", "😢", "😡", "👍"]
        if fav.isEmpty || base.first == fav { return base }
        return [fav] + base.filter { $0 != fav }
    }

    private var messages: [ChatMeMessage] {
        vm.messagesByConversation[conversationId] ?? []
    }

    private var scheduledMessages: [ChatMeScheduledMessage] {
        vm.scheduledMessagesByConversation[conversationId] ?? []
    }

    private func buildDispatcher(for msg: ChatMeMessage) -> MessageBubbleActionDispatcher {
        MessageBubbleActionDispatcher(
            onReply: { coord.replyTarget = msg },
            onOpenThread: { coord.activeSheet = .thread(msg) },
            onOpenViewOnce: {
                Task {
                    if let res = await vm.openViewOnceMedia(message: msg),
                       let rawUrl = res.mediaUrl,
                       let resolved = ChatMeAPIClient.shared.resolveMediaURL(rawUrl) {
                        coord.activeFullScreen = .viewOnce(messageId: msg.id, url: resolved, kind: res.kind ?? msg.kind)
                    }
                }
            },
            onOpenDocument: { url, name in
                coord.activeSheet = .quickLook(url: url, name: name)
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
            onRemind: { coord.activeSheet = .remind(msg) },
            onRestoreOtpMail: { interceptId in
                Task { _ = await vm.restoreInterceptedOtpMail(interceptId: interceptId) }
            },
            onOpenDeliveryUrl: { rawUrl in
                if let u = URL(string: rawUrl) { openURL(u) }
            },
            onReact: { emoji in
                Task { await vm.toggleReaction(messageId: msg.id, emoji: emoji, in: conversationId) }
            },
            onVotePoll: { optId in
                Task { await vm.votePoll(messageId: msg.id, optionId: optId, in: conversationId) }
            },
            onEdit: {
                coord.editingTarget = msg
                coord.draftText = msg.body
            },
            onDelete: {
                Task { await vm.deleteMessageForEveryone(messageId: msg.id, in: conversationId) }
            },
            onStar: {
                Task { await vm.toggleStarMessage(messageId: msg.id, in: conversationId) }
            },
            onPin: {
                Task { await vm.updateConversationSettings(conversationId: conversationId, pinnedMessageId: msg.id) }
            },
            onForward: { coord.activeSheet = .forward(msg) },
            onInspectMrte: { coord.activeSheet = .mrteInspector(msg) },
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
                coord.activeFullScreen = .photoViewer(url)
            },
            onTapLocation: { lat, lon in
                if let mapURL = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lon)&dirflg=d&q=Position") {
                    openURL(mapURL)
                }
            }
        )
    }

    var body: some View {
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
                            actions: buildDispatcher(for: msg)
                        )
                        .id(msg.id)
                    }

                    if !scheduledMessages.isEmpty {
                        ChatThreadScheduledInlineSectionView(
                            conversationId: conversationId,
                            scheduledMessages: scheduledMessages,
                            theme: activeTheme,
                            coord: coord
                        )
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
    }
}

private struct ChatThreadScheduledInlineSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int
    let scheduledMessages: [ChatMeScheduledMessage]
    let theme: ChatMeThemePreset
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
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
                theme: theme,
                onSendNow: {
                    Task { await vm.sendScheduledMessageNow(scheduledId: sched.id, in: conversationId) }
                },
                onEdit: {
                    coord.activeSheet = .editScheduled(sched)
                },
                onCancel: {
                    Task { await vm.cancelScheduledMessage(scheduledId: sched.id, in: conversationId) }
                },
                onTapImage: { url in
                    coord.activeFullScreen = .photoViewer(url)
                }
            )
            .id("sched_\(sched.id)")
        }
    }
}

// MARK: - Tiroir à Stickers Plat (sans `Optional<Qo_>` imbriqué dans `ForEach`)

private struct ChatThreadStickerTrayView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private static let quickStickers = ["🔥", "🚀", "🎉", "💎", "⚡", "🥳", "🤝", "💯", "🫶", "🌟", "🙌", "😎"]

    private var activeTheme: ChatMeThemePreset {
        let conv = vm.conversations.first(where: { $0.id == conversationId })
        return ChatMeThemePreset.resolve(
            conv?.themeId ?? "viple_cobalt",
            customPrimaryHex: conv?.customPrimaryHex ?? "",
            customSecondaryHex: conv?.customSecondaryHex ?? ""
        )
    }

    var body: some View {
        let accent = activeTheme.primaryColor
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                PhotosPicker(selection: $coord.stickerCutoutPhotoItem, matching: .images) {
                    VStack(spacing: 3) {
                        Image(systemName: "sparkles.square.filled.on.square")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(accent)
                        Text("Détourer")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(accent)
                    }
                    .frame(width: 54, height: 50)
                    .background(RoundedRectangle(cornerRadius: 12).fill(accent.opacity(0.13)))
                }

                ForEach(vm.customStickers) { cst in
                    CustomStickerTrayCellView(
                        sticker: cst,
                        onSend: {
                            let silentNow = coord.sendSilently
                            coord.sendSilently = false
                            coord.showingStickerTray = false
                            Task { await vm.sendCustomSticker(mediaUrl: cst.mediaUrl, in: conversationId, isSilent: silentNow) }
                        },
                        onDelete: {
                            Task { await vm.deleteCustomSticker(cst.id) }
                        }
                    )
                }

                ForEach(Self.quickStickers, id: \.self) { st in
                    Button {
                        let silentNow = coord.sendSilently
                        coord.sendSilently = false
                        coord.showingStickerTray = false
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
}

private struct CustomStickerTrayCellView: View {
    let sticker: ChatMeCustomSticker
    let onSend: () -> Void
    let onDelete: () -> Void

    var body: some View {
        if let url = ChatMeAPIClient.shared.resolveMediaURL(sticker.mediaUrl) {
            ZStack(alignment: .topTrailing) {
                Button(action: onSend) {
                    AsyncImage(url: url) { phase in
                        if case .success(let img) = phase {
                            img.resizable().scaledToFit()
                        } else {
                            ProgressView()
                        }
                    }
                    .frame(width: 48, height: 48)
                }
                .buttonStyle(.plain)

                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white, Color.black.opacity(0.62))
                }
                .buttonStyle(.plain)
                .offset(x: 4, y: -4)
            }
        }
    }
}

// MARK: - Barre de Rédaction Nominale Plate

private struct ChatThreadComposerSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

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

    var body: some View {
        VStack(spacing: 0) {
            ChatThreadComposerContextBannersView(
                conversationId: conversationId,
                theme: activeTheme,
                isReadOnly: conversation?.isReadOnly == true,
                coord: coord
            )

            if conversation?.isReadOnly == true {
                ChatThreadReadOnlyServiceBarView(conversation: conversation, coord: coord)
            } else if audio.isRecording {
                ChatThreadVoiceRecordingBarView(conversationId: conversationId, theme: activeTheme, coord: coord)
            } else {
                ChatThreadStandardInputBarView(conversationId: conversationId, theme: activeTheme, coord: coord)
            }
        }
        .background(ChatMePalette.cardBackground(for: colorScheme))
    }
}

private struct ChatThreadComposerContextBannersView: View {
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let theme: ChatMeThemePreset
    let isReadOnly: Bool
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        if coord.draftText.hasPrefix("/") && !isReadOnly && !coord.isComposerFocused {
            SlashCommandAutocompleteBar(input: coord.draftText) { chosenCmd in
                coord.draftText = chosenCmd
            }
        }

        if !coord.isComposerFocused, let rep = coord.replyTarget {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(theme.primaryColor)
                    .frame(width: 3.5, height: 34)
                    .clipShape(Capsule())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Répondre à \(rep.senderName)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.primaryColor)
                    Text(rep.body.isEmpty ? "Média" : rep.body)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button { coord.replyTarget = nil } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(ChatMePalette.cardBackground(for: colorScheme))
        }

        if !coord.isComposerFocused, let editMsg = coord.editingTarget {
            HStack(spacing: 10) {
                Image(systemName: "pencil.circle.fill").foregroundStyle(.orange)
                Text("Modification : \(editMsg.body)")
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Button {
                    coord.editingTarget = nil
                    coord.draftText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(ChatMePalette.cardBackground(for: colorScheme))
        }

        if !coord.isComposerFocused, let schedDate = coord.pendingScheduleDate, coord.editingTarget == nil {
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
                    coord.activeSheet = .schedulePicker
                } label: {
                    Text("Modifier")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(theme.primaryColor)
                }
                Button {
                    withAnimation(.easeOut(duration: 0.18)) {
                        coord.pendingScheduleDate = nil
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(ChatMePalette.starAmber.opacity(0.12))
        }

        if !coord.isComposerFocused && coord.sendSilently && !isReadOnly && coord.editingTarget == nil {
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
                        coord.sendSilently = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(ChatMePalette.violetPulse.opacity(0.13))
        }
    }
}

private struct ChatThreadReadOnlyServiceBarView: View {
    @Environment(\.colorScheme) private var colorScheme
    let conversation: ChatMeConversation?
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: conversation?.isDeliveryService == true ? "shippingbox.fill" : (conversation?.isNewswireService == true ? "newspaper.fill" : "lock.shield.fill"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(conversation?.isDeliveryService == true ? ChatMePalette.starAmber : ChatMePalette.aquaMint)

            VStack(alignment: .leading, spacing: 2) {
                Text(conversation?.isNewswireService == true ? "Canal officiel Cenelis Newswire" : "Conversation de service en lecture seule")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                Text(conversation?.isOtpService == true
                     ? "Les codes OTP reçus s'effacent automatiquement après 10 minutes."
                     : (conversation?.isNewswireService == true
                        ? "Toutes les actualités et lettres reçues par mail sont réunies ici."
                        : "Vous êtes prévenu automatiquement dès que votre colis bouge."))
                    .font(.system(size: 11))
                    .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if conversation?.isOtpService == true {
                Button {
                    coord.activeSheet = .otpRecovery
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
                    coord.activeSheet = .followParcel
                } label: {
                    Label("Suivre", systemImage: "plus")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.electricBlue))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            } else if conversation?.isNewswireService == true {
                Button {
                    Task { _ = await ChatMeViewModel.shared.openCenelisNewswireServiceConversation() }
                } label: {
                    Label("Actualiser", systemImage: "arrow.clockwise")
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
}

private struct ChatThreadVoiceRecordingBarView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let theme: ChatMeThemePreset
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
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
                activeColor: theme.primaryColor,
                inactiveColor: theme.primaryColor.opacity(0.35)
            )
            .frame(maxWidth: .infinity, maxHeight: 28)

            Button {
                vm.notifyTyping(in: conversationId, kind: "voice", active: false)
                if let result = audio.finishRecording() {
                    let replyId = coord.replyTarget?.id
                    let silentNow = coord.sendSilently
                    coord.replyTarget = nil
                    coord.sendSilently = false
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
                    .background(Circle().fill(theme.bubbleGradient))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}

private struct ChatThreadStandardInputBarView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let theme: ChatMeThemePreset
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        let accent = theme.primaryColor
        HStack(alignment: .bottom, spacing: 8) {
            if !coord.isComposerFocused {
                ChatThreadPlusAttachmentMenuButton(conversationId: conversationId, accentColor: accent, coord: coord)
                    .transition(.scale.combined(with: .opacity))

                PhotosPicker(selection: $coord.selectedPhotoItem, matching: .any(of: [.images, .videos])) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.bottom, 6)
                }
                .transition(.scale.combined(with: .opacity))

                Button {
                    coord.activeSheet = .gifPicker
                } label: {
                    Text("GIF")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(accent, lineWidth: 1.5)
                        )
                        .padding(.bottom, 5)
                }
                .transition(.scale.combined(with: .opacity))
            } else {
                Button {
                    #if canImport(UIKit)
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    #endif
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        coord.isComposerFocused = false
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 36)
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }

            ChatThreadTextFieldCapsuleView(
                conversationId: conversationId,
                conversation: conversation,
                theme: theme,
                accentColor: accent,
                coord: coord
            )

            if !coord.isComposerFocused {
                ChatThreadTrailingSendOrQuickButtonsView(
                    conversationId: conversationId,
                    conversation: conversation,
                    theme: theme,
                    coord: coord
                )
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .animation(.spring(response: 0.28, dampingFraction: 0.84), value: coord.isComposerFocused)
    }
}

private struct ChatThreadPlusAttachmentMenuButton: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    let conversationId: Int
    let accentColor: Color
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    private var scheduledCount: Int {
        (vm.scheduledMessagesByConversation[conversationId] ?? []).count
    }

    var body: some View {
        Menu {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    coord.sendSilently.toggle()
                }
                ChatMeHaptics.light()
            } label: {
                Label(
                    coord.sendSilently ? "Envoi silencieux (activé)" : "Envoyer sans notification (silencieux)",
                    systemImage: "bell.slash.fill"
                )
            }

            Button {
                coord.activeSheet = .schedulePicker
            } label: {
                Label("Envoyer plus tard…", systemImage: "calendar.badge.clock")
            }

            if scheduledCount > 0 {
                Button {
                    coord.activeSheet = .scheduledQueue
                } label: {
                    Label("Messages programmés (\(scheduledCount))", systemImage: "clock.badge.checkmark")
                }
            }

            Divider()

            Button {
                coord.showingFileImporter = true
            } label: {
                Label("Envoyer un fichier (PDF, ZIP… jusqu'à 2 Go)", systemImage: "doc.badge.plus")
            }

            Button {
                coord.activeSheet = .videoNoteRecorder
            } label: {
                Label("Enregistrer une vidéo-bulle ronde", systemImage: "video.circle.fill")
            }

            Button {
                coord.activeSheet = .eventComposer
            } label: {
                Label("Créer un événement (RSVP)", systemImage: "calendar.badge.plus")
            }

            Button {
                coord.activeSheet = .musicShare
            } label: {
                Label("Musique & écoute synchronisée", systemImage: "music.quarternote.3")
            }

            Button {
                coord.activeSheet = .miniGameLauncher
            } label: {
                Label("Lancer un mini-jeu dans le chat", systemImage: "gamecontroller.fill")
            }

            Divider()

            Button {
                coord.activeSheet = .gifPicker
            } label: {
                Label("Envoyer un GIF animé", systemImage: "sparkles.tv.fill")
            }

            Button {
                coord.activeSheet = .pollComposer
            } label: {
                Label("Créer un sondage", systemImage: "chart.bar.doc.horizontal.fill")
            }

            Button {
                coord.activeSheet = .liveLocation
            } label: {
                Label("Partager ma position en direct…", systemImage: "location.fill.viewfinder")
            }

            Button {
                coord.activeSheet = .shareContact
            } label: {
                Label("Partager un contact", systemImage: "person.crop.rectangle.fill")
            }

            Button {
                coord.activeSheet = .themeStudio
            } label: {
                Label("Studio Thèmes & Apparence…", systemImage: "paintpalette.fill")
            }

            if vm.canUsePrivateRte {
                Divider()
                Button {
                    coord.sendNextAsPrivateRte.toggle()
                    ChatMeHaptics.light()
                } label: {
                    Label(
                        (coord.sendNextAsPrivateRte || conversation?.privateRteEnabled == true)
                            ? "Envoyer en PrivateRTE (actif)"
                            : "Envoyer en PrivateRTE",
                        systemImage: "key.fill"
                    )
                }
            }
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(accentColor)
                .padding(.bottom, 3)
        }
    }
}

#if canImport(UIKit)
private struct ChatMeIMessageExpandingTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    @Binding var measuredHeight: CGFloat
    let minHeight: CGFloat
    let maxHeight: CGFloat
    let textColor: UIColor
    let placeholderColor: UIColor

    final class ContainerView: UIView, UITextViewDelegate {
        let textView = UITextView()
        let placeholderLabel = UILabel()
        var onTextChanged: ((String) -> Void)?
        var onFocusChanged: ((Bool) -> Void)?
        var onHeightChanged: ((CGFloat) -> Void)?
        var minHeight: CGFloat = 36
        var maxHeight: CGFloat = 138
        private var lastReportedWidth: CGFloat = 0

        override init(frame: CGRect) {
            super.init(frame: frame)
            backgroundColor = .clear

            textView.backgroundColor = .clear
            textView.font = .systemFont(ofSize: 16)
            textView.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
            textView.textContainer.lineFragmentPadding = 0
            textView.isScrollEnabled = false
            textView.showsVerticalScrollIndicator = true
            textView.alwaysBounceVertical = false
            textView.keyboardDismissMode = .interactive
            textView.delegate = self
            textView.translatesAutoresizingMaskIntoConstraints = false

            placeholderLabel.text = "Message…"
            placeholderLabel.font = .systemFont(ofSize: 16)
            placeholderLabel.isUserInteractionEnabled = false
            placeholderLabel.translatesAutoresizingMaskIntoConstraints = false

            addSubview(textView)
            addSubview(placeholderLabel)

            NSLayoutConstraint.activate([
                textView.leadingAnchor.constraint(equalTo: leadingAnchor),
                textView.trailingAnchor.constraint(equalTo: trailingAnchor),
                textView.topAnchor.constraint(equalTo: topAnchor),
                textView.bottomAnchor.constraint(equalTo: bottomAnchor),
                placeholderLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
                placeholderLabel.topAnchor.constraint(equalTo: topAnchor, constant: 8)
            ])
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if abs(bounds.width - lastReportedWidth) > 1 {
                lastReportedWidth = bounds.width
                recalculateHeight()
            }
        }

        func recalculateHeight() {
            let targetWidth = bounds.width > 20 ? bounds.width : (UIScreen.main.bounds.width - 86)
            let fitted = textView.sizeThatFits(CGSize(width: targetWidth, height: .greatestFiniteMagnitude))
            let clamped = min(max(minHeight, ceil(fitted.height)), maxHeight)
            let needsInternalScroll = fitted.height > (maxHeight + 1)
            if textView.isScrollEnabled != needsInternalScroll {
                textView.isScrollEnabled = needsInternalScroll
                textView.alwaysBounceVertical = needsInternalScroll
            }
            if needsInternalScroll {
                textView.scrollRangeToVisible(textView.selectedRange)
            }
            placeholderLabel.isHidden = !textView.text.isEmpty
            onHeightChanged?(clamped)
        }

        func textViewDidChange(_ textView: UITextView) {
            placeholderLabel.isHidden = !textView.text.isEmpty
            onTextChanged?(textView.text)
            recalculateHeight()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            onFocusChanged?(true)
            recalculateHeight()
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            onFocusChanged?(false)
            recalculateHeight()
        }
    }

    func makeUIView(context: Context) -> ContainerView {
        let view = ContainerView()
        view.minHeight = minHeight
        view.maxHeight = maxHeight
        view.textView.text = text
        view.textView.textColor = textColor
        view.placeholderLabel.textColor = placeholderColor
        view.placeholderLabel.isHidden = !text.isEmpty
        view.onTextChanged = { updated in
            if text != updated {
                text = updated
            }
        }
        view.onFocusChanged = { focused in
            if isFocused != focused {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                    isFocused = focused
                }
            }
        }
        view.onHeightChanged = { newH in
            if abs(measuredHeight - newH) > 0.5 {
                DispatchQueue.main.async {
                    measuredHeight = newH
                }
            }
        }
        return view
    }

    func updateUIView(_ uiView: ContainerView, context: Context) {
        uiView.minHeight = minHeight
        uiView.maxHeight = maxHeight
        uiView.textView.textColor = textColor
        uiView.placeholderLabel.textColor = placeholderColor
        if uiView.textView.text != text {
            uiView.textView.text = text
            uiView.recalculateHeight()
        }
    }
}
#endif

private struct ChatThreadTextFieldCapsuleView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    let conversationId: Int
    let conversation: ChatMeConversation?
    let theme: ChatMeThemePreset
    let accentColor: Color
    @ObservedObject var coord: ChatThreadCoordinator

    private var hasNonEmptyDraft: Bool {
        !coord.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 6) {
            #if canImport(UIKit)
            ChatMeIMessageExpandingTextView(
                text: $coord.draftText,
                isFocused: $coord.isComposerFocused,
                measuredHeight: $coord.composerMeasuredHeight,
                minHeight: 36,
                maxHeight: 138,
                textColor: colorScheme == .dark ? UIColor(white: 0.97, alpha: 1.0) : UIColor(red: 0.04, green: 0.08, blue: 0.16, alpha: 1.0),
                placeholderColor: UIColor.secondaryLabel
            )
            .frame(height: coord.composerMeasuredHeight)
            .padding(.leading, 4)
            .onChange(of: coord.draftText) { _, newValue in
                let hasText = !newValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                vm.notifyTyping(in: conversationId, kind: "typing", active: hasText)
                if coord.editingTarget == nil {
                    vm.saveDraft(text: newValue, replyToMessageId: coord.replyTarget?.id, for: conversationId)
                }
            }
            .onChange(of: coord.isComposerFocused) { _, focused in
                if focused {
                    coord.showingStickerTray = false
                }
            }
            #else
            TextField("Message…", text: $coord.draftText, axis: .vertical)
                .lineLimit(1...6)
                .font(.system(size: 16))
                .padding(.vertical, 8)
                .padding(.leading, 12)
            #endif

            if coord.isComposerFocused {
                if hasNonEmptyDraft {
                    Button {
                        coord.submitTextOrEdit(vm: vm, conversationId: conversationId, conversation: conversation)
                        coord.composerMeasuredHeight = 36
                    } label: {
                        Image(systemName: coord.editingTarget != nil
                              ? "checkmark"
                              : (coord.pendingScheduleDate != nil ? "clock.arrow.circlepath" : "arrow.up"))
                            .font(.system(size: 15.5, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 31, height: 31)
                            .background(
                                Circle().fill(
                                    coord.pendingScheduleDate != nil && coord.editingTarget == nil
                                        ? AnyShapeStyle(LinearGradient(colors: [ChatMePalette.starAmber, Color(chatMeHex: "#F97316")], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        : AnyShapeStyle(theme.bubbleGradient)
                                )
                            )
                    }
                    .padding(.trailing, 5)
                    .padding(.bottom, 3)
                    .contextMenu {
                        ChatThreadSendButtonContextMenuItems(
                            conversationId: conversationId,
                            conversation: conversation,
                            coord: coord
                        )
                    }
                    .transition(.scale.combined(with: .opacity))
                }
            } else {
                if coord.editingTarget == nil && hasNonEmptyDraft {
                    ChatThreadAiWritingMenuButton(coord: coord)
                }

                if coord.editingTarget == nil {
                    Button {
                        ChatMeHaptics.light()
                        coord.activeSheet = .schedulePicker
                    } label: {
                        Image(systemName: coord.pendingScheduleDate != nil ? "clock.badge.checkmark.fill" : "calendar.badge.clock")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(coord.pendingScheduleDate != nil ? ChatMePalette.starAmber : accentColor.opacity(0.88))
                            .padding(.bottom, 7)
                    }
                }

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        coord.showingStickerTray.toggle()
                    }
                } label: {
                    Image(systemName: coord.showingStickerTray ? "face.smiling.inverse" : "face.smiling")
                        .font(.system(size: 19))
                        .foregroundStyle(accentColor)
                        .padding(.trailing, 9)
                        .padding(.bottom, 7)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(ChatMePalette.subtleFill(for: colorScheme))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(coord.isComposerFocused ? accentColor.opacity(0.42) : Color.clear, lineWidth: 1.2)
                )
        )
    }
}

private struct ChatThreadAiWritingMenuButton: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        Menu {
            Section("Aide à la rédaction IA") {
                Button {
                    Task {
                        if let out = await vm.rewriteDraftWithAI(text: coord.draftText, mode: "fix") {
                            coord.draftText = out
                        }
                    }
                } label: {
                    Label("Corriger & améliorer", systemImage: "wand.and.stars")
                }
                Button {
                    Task {
                        if let out = await vm.rewriteDraftWithAI(text: coord.draftText, mode: "shorter") {
                            coord.draftText = out
                        }
                    }
                } label: {
                    Label("Raccourcir", systemImage: "arrow.down.right.and.arrow.up.left")
                }
                Button {
                    Task {
                        if let out = await vm.rewriteDraftWithAI(text: coord.draftText, mode: "professional") {
                            coord.draftText = out
                        }
                    }
                } label: {
                    Label("Rendre professionnel", systemImage: "briefcase.fill")
                }
                Button {
                    Task {
                        if let out = await vm.rewriteDraftWithAI(text: coord.draftText, mode: "friendly") {
                            coord.draftText = out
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
}

private struct ChatThreadTrailingSendOrQuickButtonsView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var audio: ChatMeAudioEngine

    let conversationId: Int
    let conversation: ChatMeConversation?
    let theme: ChatMeThemePreset
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        if !coord.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Button {
                coord.submitTextOrEdit(vm: vm, conversationId: conversationId, conversation: conversation)
            } label: {
                Image(systemName: coord.editingTarget != nil
                      ? "checkmark"
                      : (coord.pendingScheduleDate != nil ? "clock.arrow.circlepath" : "paperplane.fill"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(
                        Circle().fill(
                            coord.pendingScheduleDate != nil && coord.editingTarget == nil
                                ? AnyShapeStyle(LinearGradient(colors: [ChatMePalette.starAmber, Color(chatMeHex: "#F97316")], startPoint: .topLeading, endPoint: .bottomTrailing))
                                : AnyShapeStyle(theme.bubbleGradient)
                        )
                    )
            }
            .contextMenu {
                ChatThreadSendButtonContextMenuItems(
                    conversationId: conversationId,
                    conversation: conversation,
                    coord: coord
                )
            }
        } else {
            let quickEm = conversation?.quickReactionEmoji.isEmpty == false ? (conversation?.quickReactionEmoji ?? "❤️") : "❤️"
            Button {
                ChatMeHaptics.light()
                let silentNow = coord.sendSilently
                coord.sendSilently = false
                Task { await vm.sendSticker(quickEm, in: conversationId, isSilent: silentNow) }
            } label: {
                Text(quickEm)
                    .font(.system(size: 21))
                    .frame(width: 34, height: 38)
            }
            .buttonStyle(.plain)

            Button {
                coord.activeSheet = .videoNoteRecorder
            } label: {
                Image(systemName: "video.circle.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(theme.primaryColor)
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
                    .background(Circle().fill(theme.bubbleGradient))
            }
        }
    }
}

private struct ChatThreadSendButtonContextMenuItems: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let conversationId: Int
    let conversation: ChatMeConversation?
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        if coord.editingTarget == nil {
            Button {
                coord.submitTextOrEdit(vm: vm, conversationId: conversationId, conversation: conversation, forceImmediate: true)
            } label: {
                Label("Envoyer maintenant", systemImage: "paperplane.fill")
            }
            Button {
                coord.submitTextOrEdit(vm: vm, conversationId: conversationId, conversation: conversation, forceImmediate: true, forceSilent: true)
            } label: {
                Label("Envoyer en silence (sans notification)", systemImage: "bell.slash.fill")
            }
            Button {
                coord.activeSheet = .sendEffectPicker
            } label: {
                Label("Envoyer avec un effet…", systemImage: "party.popper.fill")
            }
            Button {
                coord.activeSheet = .schedulePicker
            } label: {
                Label("Envoyer plus tard…", systemImage: "calendar.badge.clock")
            }
        }
    }
}

// MARK: - Hôtes Modaux Découpés en Petites Vues Nominales (Profondeur Générique Maximale <= 4)

private struct ChatThreadSheetHostView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    let route: ChatThreadModalSheet
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        switch route {
        case .info, .gifPicker, .search, .pollComposer, .shareContact, .forward, .mrteInspector:
            ChatThreadCoreSheetsGroupView(route: route, conversationId: conversationId, coord: coord)
        case .schedulePicker, .scheduledQueue, .editScheduled, .liveLocation, .themeStudio, .remind, .otpRecovery, .followParcel:
            ChatThreadScheduleAndServiceSheetsGroupView(route: route, conversationId: conversationId, coord: coord)
        case .videoNoteRecorder, .sendEffectPicker, .eventComposer, .musicShare, .miniGameLauncher, .quickLook:
            ChatThreadMegaMediaSheetsGroupView(route: route, conversationId: conversationId, coord: coord)
        case .topicCreator, .nicknames, .groupModeration, .report, .aiSummary, .thread:
            ChatThreadMegaSocialSheetsGroupView(route: route, conversationId: conversationId, coord: coord)
        }
    }
}

private struct ChatThreadCoreSheetsGroupView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatThreadModalSheet
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        switch route {
        case .info:
            if let conv = conversation {
                ConversationInfoSheet(conversation: conv)
            }
        case .gifPicker:
            GifPickerSheet(conversationId: conversationId, replyToId: coord.replyTarget?.id)
        case .search:
            ConversationSearchSheet(conversationId: conversationId) { selectedURL in
                coord.activeSheet = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    coord.activeFullScreen = .photoViewer(selectedURL)
                }
            }
        case .pollComposer:
            PollComposerSheet(conversationId: conversationId)
        case .shareContact:
            ShareContactPickerSheet(conversationId: conversationId)
        case .forward(let msg):
            ForwardMessageTargetSheet(message: msg)
        case .mrteInspector(let mrteMsg):
            MrteContainerInspectorSheet(message: mrteMsg)
        default:
            EmptyView()
        }
    }
}

private struct ChatThreadScheduleAndServiceSheetsGroupView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatThreadModalSheet
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        switch route {
        case .schedulePicker:
            ScheduleMessageComposerSheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion",
                initialText: coord.draftText,
                initialDate: coord.pendingScheduleDate,
                replyTarget: coord.replyTarget,
                usePrivateRte: vm.canUsePrivateRte && (coord.sendNextAsPrivateRte || conversation?.privateRteEnabled == true),
                onScheduledImmediately: {
                    coord.draftText = ""
                    coord.replyTarget = nil
                    coord.pendingScheduleDate = nil
                },
                onSelectDateForComposer: { chosenDate, updatedDraft in
                    coord.pendingScheduleDate = chosenDate
                    if !updatedDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        coord.draftText = updatedDraft
                    }
                }
            )
        case .scheduledQueue:
            ScheduledMessagesQueueSheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion",
                onRequestNewScheduled: {
                    coord.activeSheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        coord.activeSheet = .schedulePicker
                    }
                },
                onEditScheduled: { item in
                    coord.activeSheet = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        coord.activeSheet = .editScheduled(item)
                    }
                }
            )
        case .editScheduled(let schedItem):
            EditScheduledMessageSheet(item: schedItem)
        case .liveLocation:
            LiveLocationShareSheet(conversationId: conversationId, replyToId: coord.replyTarget?.id)
        case .themeStudio:
            if let conv = conversation {
                ConversationThemeStudioSheet(conversation: conv)
            }
        case .remind(let msgToRemind):
            RemindMessagePickerSheet(message: msgToRemind)
        case .otpRecovery:
            NavigationStack {
                ChatMeOtpAddonDetailView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Fermer") { coord.activeSheet = nil }
                        }
                    }
            }
        case .followParcel:
            FollowDeliveryParcelSheet()
        default:
            EmptyView()
        }
    }
}

private struct ChatThreadMegaMediaSheetsGroupView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatThreadModalSheet
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        switch route {
        case .videoNoteRecorder:
            VideoNoteRecorderSheet(conversationId: conversationId, isSilent: coord.sendSilently)
        case .sendEffectPicker:
            SendEffectPickerSheet(draftPreview: coord.draftText) { effectId in
                coord.submitTextOrEdit(
                    vm: vm,
                    conversationId: conversationId,
                    conversation: conversation,
                    forceImmediate: true,
                    explicitEffect: effectId
                )
            }
        case .eventComposer:
            EventComposerSheet(conversationId: conversationId)
        case .musicShare:
            ShareMusicAndWatchTogetherSheet(conversationId: conversationId)
        case .miniGameLauncher:
            MiniGameLauncherSheet(conversationId: conversationId)
        case .quickLook(let url, let name):
            InAppDocumentQuickLookSheet(remoteURL: url, fileName: name)
        default:
            EmptyView()
        }
    }
}

private struct ChatThreadMegaSocialSheetsGroupView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatThreadModalSheet
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    private var conversation: ChatMeConversation? {
        vm.conversations.first(where: { $0.id == conversationId })
    }

    var body: some View {
        switch route {
        case .topicCreator:
            TopicCreatorSheet(conversationId: conversationId)
        case .nicknames:
            ConversationNicknamesSheet(conversationId: conversationId)
        case .groupModeration:
            GroupModerationAndInviteSheet(conversationId: conversationId)
        case .report:
            ReportConversationUserSheet(
                conversationId: conversationId,
                targetUser: conversation?.peer,
                conversationTitle: conversation?.title ?? "Discussion"
            )
        case .aiSummary:
            AiConversationSummarySheet(
                conversationId: conversationId,
                conversationTitle: conversation?.title ?? "Discussion"
            )
        case .thread(let rootMsg):
            MessageThreadSheet(rootMessage: rootMsg)
        default:
            EmptyView()
        }
    }
}

private struct ChatThreadFullScreenHostView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    let route: ChatThreadFullScreenCover
    let conversationId: Int
    @ObservedObject var coord: ChatThreadCoordinator

    var body: some View {
        switch route {
        case .photoViewer(let imgURL):
            FullScreenPhotoViewer(url: imgURL) {
                coord.activeFullScreen = nil
            }
        case .viewOnce(let messageId, let url, let kind):
            ViewOnceSecureViewer(
                conversationId: conversationId,
                messageId: messageId,
                mediaURL: url,
                kind: kind
            )
        #if canImport(UIKit)
        case .photoEditor(_, let imgToEdit):
            PreSendPhotoEditorSheet(
                originalImage: imgToEdit,
                initialCaption: coord.draftText
            ) { editedData, mime, editedCaption, viewOnce, hd in
                coord.activeFullScreen = nil
                let replyId = coord.replyTarget?.id
                let silentNow = coord.sendSilently
                coord.draftText = ""
                coord.replyTarget = nil
                coord.sendSilently = false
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
        #endif
        }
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

internal struct ScheduledMessageBubbleCard: View {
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
