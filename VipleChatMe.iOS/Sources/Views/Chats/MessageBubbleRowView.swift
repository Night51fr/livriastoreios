import SwiftUI
import MapKit
import CoreLocation
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Actions Groupées sur Référence Légère (évite 24 fermetures de 16 octets sur la pile de chaque ligne)

@MainActor
internal final class MessageBubbleActionDispatcher {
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

    init(
        onReply: @escaping () -> Void,
        onOpenThread: @escaping () -> Void,
        onOpenViewOnce: @escaping () -> Void,
        onOpenDocument: @escaping (URL, String) -> Void,
        onCreateCutoutStickerFromImage: @escaping (URL) -> Void,
        onEventRsvp: @escaping (String) -> Void,
        onGameMove: @escaping (Int) -> Void,
        onToggleTask: @escaping () -> Void,
        onRemind: @escaping () -> Void,
        onRestoreOtpMail: @escaping (String) -> Void,
        onOpenDeliveryUrl: @escaping (String) -> Void,
        onReact: @escaping (String) -> Void,
        onVotePoll: @escaping (String) -> Void,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onStar: @escaping () -> Void,
        onPin: @escaping () -> Void,
        onForward: @escaping () -> Void,
        onInspectMrte: @escaping () -> Void,
        onTranslate: @escaping (String) -> Void,
        onHideTranslation: @escaping () -> Void,
        onStopLiveLocation: @escaping () -> Void,
        onTapImage: @escaping (URL) -> Void,
        onTapLocation: @escaping (Double, Double) -> Void
    ) {
        self.onReply = onReply
        self.onOpenThread = onOpenThread
        self.onOpenViewOnce = onOpenViewOnce
        self.onOpenDocument = onOpenDocument
        self.onCreateCutoutStickerFromImage = onCreateCutoutStickerFromImage
        self.onEventRsvp = onEventRsvp
        self.onGameMove = onGameMove
        self.onToggleTask = onToggleTask
        self.onRemind = onRemind
        self.onRestoreOtpMail = onRestoreOtpMail
        self.onOpenDeliveryUrl = onOpenDeliveryUrl
        self.onReact = onReact
        self.onVotePoll = onVotePoll
        self.onEdit = onEdit
        self.onDelete = onDelete
        self.onStar = onStar
        self.onPin = onPin
        self.onForward = onForward
        self.onInspectMrte = onInspectMrte
        self.onTranslate = onTranslate
        self.onHideTranslation = onHideTranslation
        self.onStopLiveLocation = onStopLiveLocation
        self.onTapImage = onTapImage
        self.onTapLocation = onTapLocation
    }
}

// MARK: - Ligne de Bulle Plate (Types Génériques Nominaux Séparés • Stack-Safe iOS 18 / 27)

internal struct MessageBubbleRow: View {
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
    let actions: MessageBubbleActionDispatcher

    @State private var swipeOffset: CGFloat = 0
    @State private var showHorizontalReactionsBar: Bool = false

    var body: some View {
        if message.kind == "system" || message.kind == "call" {
            MessageCenteredSystemPillView(text: message.body)
        } else {
            MessageStandardRowContentView(
                message: message,
                myUserId: myUserId,
                isMine: isMine,
                isGroup: isGroup,
                isReadOnlyChat: isReadOnlyChat,
                hasActiveReminder: hasActiveReminder,
                isHighlightedReminder: isHighlightedReminder,
                theme: theme,
                bubbleStyle: bubbleStyle,
                fontScale: fontScale,
                quickReactions: quickReactions,
                inlineTranslation: inlineTranslation,
                isTranslating: isTranslating,
                actions: actions,
                swipeOffset: $swipeOffset,
                showHorizontalReactionsBar: $showHorizontalReactionsBar
            )
        }
    }
}

private struct MessageCenteredSystemPillView: View {
    @Environment(\.colorScheme) private var colorScheme
    let text: String

    var body: some View {
        HStack {
            Spacer()
            Text(text)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

private struct MessageStandardRowContentView: View {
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
    let actions: MessageBubbleActionDispatcher
    @Binding var swipeOffset: CGFloat
    @Binding var showHorizontalReactionsBar: Bool

    var body: some View {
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
                    MessageHorizontalReactionBarView(
                        message: message,
                        isMine: isMine,
                        theme: theme,
                        quickReactions: quickReactions,
                        onSelect: { em in
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.78)) {
                                showHorizontalReactionsBar = false
                            }
                            actions.onReact(em)
                        },
                        onClose: {
                            withAnimation(.easeOut(duration: 0.18)) {
                                showHorizontalReactionsBar = false
                            }
                        }
                    )
                }

                HStack(alignment: .bottom, spacing: 6) {
                    if isMine && !message.deletedForEveryone {
                        MessageQuickSmileTriggerButton {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                showHorizontalReactionsBar.toggle()
                            }
                        }
                    }

                    MessageBubbleSurfaceContainerView(
                        message: message,
                        myUserId: myUserId,
                        isMine: isMine,
                        isHighlightedReminder: isHighlightedReminder,
                        theme: theme,
                        bubbleStyle: bubbleStyle,
                        fontScale: fontScale,
                        inlineTranslation: inlineTranslation,
                        isTranslating: isTranslating,
                        actions: actions
                    )
                    .onTapGesture(count: 2) {
                        guard !message.deletedForEveryone else { return }
                        ChatMeHaptics.light()
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                            showHorizontalReactionsBar.toggle()
                        }
                    }
                    .contextMenu {
                        MessageBubbleContextMenuContent(
                            message: message,
                            isMine: isMine,
                            isReadOnlyChat: isReadOnlyChat,
                            quickReactions: quickReactions,
                            actions: actions,
                            onShowReactionPicker: {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                    showHorizontalReactionsBar = true
                                }
                            }
                        )
                    }

                    if !isMine && !message.deletedForEveryone {
                        MessageQuickSmileTriggerButton {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                                showHorizontalReactionsBar.toggle()
                            }
                        }
                    }
                }

                if !message.reactions.isEmpty {
                    MessageReactionsCapsulesRowView(
                        reactions: message.reactions,
                        theme: theme,
                        onReact: actions.onReact
                    )
                }

                if message.threadRepliesCount > 0 && !message.deletedForEveryone {
                    Button(action: actions.onOpenThread) {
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

                MessageMetadataFooterRowView(
                    message: message,
                    isMine: isMine,
                    hasActiveReminder: hasActiveReminder,
                    onInspectMrte: actions.onInspectMrte
                )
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
                            actions.onReply()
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

private struct MessageQuickSmileTriggerButton: View {
    let action: () -> Void

    var body: some View {
        Button {
            ChatMeHaptics.light()
            action()
        } label: {
            Image(systemName: "face.smiling")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary.opacity(0.75))
                .padding(4)
        }
        .buttonStyle(.plain)
    }
}

private struct MessageHorizontalReactionBarView: View {
    let message: ChatMeMessage
    let isMine: Bool
    let theme: ChatMeThemePreset
    let quickReactions: [String]
    let onSelect: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ForEach(quickReactions, id: \.self) { em in
                let isSelected = message.reactions.contains(where: { $0.emoji == em && $0.reactedByMe })
                Button {
                    ChatMeHaptics.light()
                    onSelect(em)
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

            Button(action: onClose) {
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
}

// MARK: - Menu Contextuel Nominal Plat (`MenuItems` = 1 seul type nominal au lieu d'un arbre imbriqué)

private struct MessageBubbleContextMenuContent: View {
    @EnvironmentObject private var audio: ChatMeAudioEngine

    let message: ChatMeMessage
    let isMine: Bool
    let isReadOnlyChat: Bool
    let quickReactions: [String]
    let actions: MessageBubbleActionDispatcher
    let onShowReactionPicker: () -> Void

    private var canTranslateMessage: Bool {
        guard !message.deletedForEveryone else { return false }
        if message.kind == "voice" {
            let tr = audio.resolvedTranscript(for: message) ?? message.transcript
            return !tr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return !message.body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && message.kind != "sticker"
    }

    var body: some View {
        Group {
            MessageContextQuickReactionsSection(
                quickReactions: quickReactions,
                onReact: actions.onReact,
                onShowReactionPicker: onShowReactionPicker
            )

            Section("Actions") {
                if canTranslateMessage {
                    MessageContextTranslationMenuItems(onTranslate: actions.onTranslate)
                }

                if !message.deletedForEveryone {
                    Button(action: actions.onRemind) {
                        Label("Me rappeler ce message…", systemImage: "bell.badge.fill")
                    }
                }

                if !isReadOnlyChat {
                    Button(action: onShowReactionPicker) {
                        Label("Réagir avec un emoji", systemImage: "face.smiling")
                    }
                    Button(action: actions.onReply) {
                        Label("Répondre", systemImage: "arrowshape.turn.up.left.fill")
                    }
                    Button(action: actions.onOpenThread) {
                        Label("Ouvrir un fil de réponses (Thread)…", systemImage: "bubble.left.and.text.bubble.right.fill")
                    }
                }

                MessageContextSecondaryMenuItems(
                    message: message,
                    isMine: isMine,
                    actions: actions
                )
            }
        }
    }
}

private struct MessageContextQuickReactionsSection: View {
    let quickReactions: [String]
    let onReact: (String) -> Void
    let onShowReactionPicker: () -> Void

    var body: some View {
        ControlGroup {
            ForEach(Array(quickReactions.prefix(4)), id: \.self) { em in
                Button {
                    onReact(em)
                } label: {
                    Text(em)
                }
            }
            Button(action: onShowReactionPicker) {
                Image(systemName: "face.smiling")
            }
        }
        .controlGroupStyle(.compactMenu)
    }
}

private struct MessageContextTranslationMenuItems: View {
    let onTranslate: (String) -> Void
    private static let languages: [(code: String, label: String)] = [
        ("fr", "Français 🇫🇷"),
        ("en", "Anglais 🇬🇧"),
        ("es", "Espagnol 🇪🇸"),
        ("de", "Allemand 🇩🇪"),
        ("it", "Italien 🇮🇹"),
        ("pt", "Portugais 🇵🇹"),
        ("ar", "Arabe 🇸🇦"),
        ("ja", "Japonais 🇯🇵")
    ]

    var body: some View {
        Button {
            onTranslate("fr")
        } label: {
            Label("Traduire instantanément", systemImage: "character.bubble.fill")
        }

        Menu {
            ForEach(Self.languages, id: \.code) { lang in
                Button(lang.label) {
                    onTranslate(lang.code)
                }
            }
        } label: {
            Label("Traduire vers une langue…", systemImage: "globe")
        }
    }
}

private struct MessageContextSecondaryMenuItems: View {
    let message: ChatMeMessage
    let isMine: Bool
    let actions: MessageBubbleActionDispatcher

    var body: some View {
        if message.kind == "image", !message.isViewOnce,
           let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
            Button {
                actions.onCreateCutoutStickerFromImage(url)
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
            Button(action: actions.onInspectMrte) {
                Label("Conteneur sécurisé (.mrte)", systemImage: "lock.shield.fill")
            }
        }

        Button(action: actions.onStar) {
            Label(
                message.isStarred ? "Retirer des importants" : "Marquer important",
                systemImage: message.isStarred ? "star.slash.fill" : "star.fill"
            )
        }
        Button(action: actions.onPin) {
            Label("Épingler dans la discussion", systemImage: "pin.fill")
        }
        Button(action: actions.onForward) {
            Label("Transférer", systemImage: "arrowshape.turn.up.right.fill")
        }
        if isMine && message.kind == "text" && !message.deletedForEveryone {
            Button(action: actions.onEdit) {
                Label("Modifier", systemImage: "pencil")
            }
        }
        if isMine && !message.deletedForEveryone {
            Button(role: .destructive, action: actions.onDelete) {
                Label("Retirer pour tout le monde", systemImage: "trash.fill")
            }
        }
    }
}

// MARK: - Surface Principale de la Bulle (Découpée en Petites Structures Nominales)

private struct MessageBubbleSurfaceContainerView: View {
    @Environment(\.colorScheme) private var colorScheme

    let message: ChatMeMessage
    let myUserId: Int
    let isMine: Bool
    let isHighlightedReminder: Bool
    let theme: ChatMeThemePreset
    let bubbleStyle: String
    let fontScale: String
    let inlineTranslation: ChatMeInlineTranslation?
    let isTranslating: Bool
    let actions: MessageBubbleActionDispatcher

    private var resolvedCornerRadius: CGFloat {
        switch bubbleStyle {
        case "capsule": return 26
        case "minimal": return 10
        case "glass": return 20
        default: return 19
        }
    }

    var body: some View {
        if !message.deletedForEveryone && (message.kind == "sticker" || message.kind == "custom_sticker" || message.kind == "video_note") {
            MessageStandaloneMediaBubbleView(message: message)
        } else if message.isViewOnce && !message.deletedForEveryone {
            MessageViewOnceBubbleButton(
                message: message,
                isMine: isMine,
                cornerRadius: resolvedCornerRadius,
                theme: theme,
                onOpen: actions.onOpenViewOnce
            )
        } else {
            MessageFramedBubbleCardView(
                message: message,
                myUserId: myUserId,
                isMine: isMine,
                isHighlightedReminder: isHighlightedReminder,
                theme: theme,
                bubbleStyle: bubbleStyle,
                fontScale: fontScale,
                cornerRadius: resolvedCornerRadius,
                inlineTranslation: inlineTranslation,
                isTranslating: isTranslating,
                actions: actions
            )
        }
    }
}

private struct MessageStandaloneMediaBubbleView: View {
    let message: ChatMeMessage

    var body: some View {
        switch message.kind {
        case "sticker":
            Text(message.body)
                .font(.system(size: 56))
                .padding(4)
        case "custom_sticker":
            if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                AsyncImage(url: url) { phase in
                    if case .success(let img) = phase {
                        img.resizable().scaledToFit()
                    } else {
                        ProgressView()
                    }
                }
                .frame(width: 148, height: 148)
            } else {
                EmptyView()
            }
        default:
            if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                VideoNoteCircularBubbleView(url: url, durationSeconds: message.durationSeconds)
            } else {
                EmptyView()
            }
        }
    }
}

private struct MessageDirectionalBubbleShape: Shape {
    let isMine: Bool
    let cornerRadius: CGFloat
    let isCapsule: Bool

    func path(in rect: CGRect) -> Path {
        let tailRadius: CGFloat = isCapsule ? cornerRadius : 5
        return UnevenRoundedRectangle(
            topLeadingRadius: cornerRadius,
            bottomLeadingRadius: isMine ? cornerRadius : tailRadius,
            bottomTrailingRadius: isMine ? tailRadius : cornerRadius,
            topTrailingRadius: cornerRadius,
            style: .continuous
        ).path(in: rect)
    }
}

private struct MessageViewOnceBubbleButton: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: ChatMeMessage
    let isMine: Bool
    let cornerRadius: CGFloat
    let theme: ChatMeThemePreset
    let onOpen: () -> Void

    var body: some View {
        let bubbleShape = MessageDirectionalBubbleShape(isMine: isMine, cornerRadius: cornerRadius, isCapsule: false)
        Button {
            if !message.isViewOnceConsumed {
                onOpen()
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
                bubbleShape
                    .fill(isMine ? AnyShapeStyle(theme.bubbleGradient) : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
                    .overlay(
                        bubbleShape
                            .stroke(isMine ? Color.clear : ChatMePalette.incomingBubbleStroke(for: colorScheme), lineWidth: 1.15)
                    )
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.06), radius: 3, x: 0, y: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(message.isViewOnceConsumed)
    }
}

private struct MessageFramedBubbleCardView: View {
    @Environment(\.colorScheme) private var colorScheme

    let message: ChatMeMessage
    let myUserId: Int
    let isMine: Bool
    let isHighlightedReminder: Bool
    let theme: ChatMeThemePreset
    let bubbleStyle: String
    let fontScale: String
    let cornerRadius: CGFloat
    let inlineTranslation: ChatMeInlineTranslation?
    let isTranslating: Bool
    let actions: MessageBubbleActionDispatcher

    private var resolvedFontSize: CGFloat {
        switch fontScale {
        case "compact": return 14
        case "large": return 17.5
        default: return 15.5
        }
    }

    var body: some View {
        let bubbleShape = MessageDirectionalBubbleShape(
            isMine: isMine,
            cornerRadius: cornerRadius,
            isCapsule: bubbleStyle == "capsule"
        )
        let strokeColor: Color = {
            if isHighlightedReminder {
                return ChatMePalette.starAmber
            }
            if bubbleStyle == "glass" {
                return Color.white.opacity(0.28)
            }
            return isMine ? Color.clear : ChatMePalette.incomingBubbleStroke(for: colorScheme)
        }()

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
                MessageReplyQuoteHeaderView(reply: reply, isMine: isMine)
            }

            MessagePayloadRouterView(
                message: message,
                myUserId: myUserId,
                isMine: isMine,
                theme: theme,
                fontSize: resolvedFontSize,
                actions: actions
            )

            if !message.deletedForEveryone && (isTranslating || inlineTranslation != nil) {
                MessageInlineTranslationBoxView(
                    isMine: isMine,
                    theme: theme,
                    fontSize: resolvedFontSize,
                    isTranslating: isTranslating,
                    translation: inlineTranslation,
                    onHide: actions.onHideTranslation
                )
            }
        }
        .foregroundStyle(isMine ? Color.white : ChatMePalette.primaryText(for: colorScheme))
        .padding(.horizontal, 13)
        .padding(.vertical, 9)
        .background(
            bubbleShape
                .fill(
                    isMine
                        ? AnyShapeStyle(theme.bubbleGradient.opacity(bubbleStyle == "glass" ? 0.80 : 1.0))
                        : (bubbleStyle == "glass"
                            ? AnyShapeStyle(.ultraThinMaterial)
                            : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
                )
                .overlay(
                    bubbleShape
                        .stroke(
                            strokeColor,
                            lineWidth: isHighlightedReminder ? 2.4 : 1.15
                        )
                )
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.06), radius: 3, x: 0, y: 1)
        )
    }
}

private struct MessageReplyQuoteHeaderView: View {
    let reply: ChatMeReplyQuote
    let isMine: Bool

    var body: some View {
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
}

private struct MessageInlineTranslationBoxView: View {
    let isMine: Bool
    let theme: ChatMeThemePreset
    let fontSize: CGFloat
    let isTranslating: Bool
    let translation: ChatMeInlineTranslation?
    let onHide: () -> Void

    var body: some View {
        if isTranslating {
            HStack(spacing: 7) {
                ProgressView()
                    .scaleEffect(0.75)
                    .tint(isMine ? .white : theme.primaryColor)
                Text("Traduction instantanée…")
                    .font(.system(size: 12, weight: .semibold))
                    .opacity(0.88)
            }
            .padding(.top, 2)
        } else if let tr = translation {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: "globe")
                        .font(.system(size: 10.5, weight: .bold))
                    Text("Traduit (\(tr.detectedSourceLang) → \(tr.targetLang))")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                    Spacer(minLength: 6)
                    Button(action: onHide) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12.5))
                            .opacity(0.8)
                    }
                    .buttonStyle(.plain)
                }
                .opacity(0.88)

                Text(tr.translatedText)
                    .font(.system(size: max(13.5, fontSize - 1)))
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
}

// MARK: - Routeur Plat de Contenu par Famille (max 4 branches par vue nominale)

private struct MessagePayloadRouterView: View {
    let message: ChatMeMessage
    let myUserId: Int
    let isMine: Bool
    let theme: ChatMeThemePreset
    let fontSize: CGFloat
    let actions: MessageBubbleActionDispatcher

    var body: some View {
        if message.deletedForEveryone || message.kind == "deleted" {
            HStack(spacing: 6) {
                Image(systemName: "nosign").font(.system(size: 13))
                Text("Ce message a été retiré").italic().font(.system(size: 14))
            }
            .opacity(0.75)
        } else if message.kind == "gif" || message.kind == "video" || message.kind == "image" || message.kind == "file" {
            MessageVisualAndFilePayloadView(message: message, actions: actions)
        } else if message.kind == "voice" || message.kind == "poll" || message.kind == "location" || message.kind == "contact" {
            MessageRichInteractivePayloadView(message: message, isMine: isMine, theme: theme, actions: actions)
        } else if message.kind == "otp" || message.kind == "delivery" || message.kind == "newswire" || message.kind == "event" || message.kind == "game" || message.kind == "music" || message.kind == "task" || message.kind == "book" {
            MessageMegaAndServicePayloadView(
                message: message,
                myUserId: myUserId,
                isMine: isMine,
                theme: theme,
                fontSize: fontSize,
                actions: actions
            )
        } else {
            MessagePlainOrEffectTextView(message: message, fontSize: fontSize)
        }
    }
}

private struct MessagePlainOrEffectTextView: View {
    let message: ChatMeMessage
    let fontSize: CGFloat
    @State private var isInvisibleInkRevealed: Bool = false

    var body: some View {
        if message.sendEffect == "invisible_ink" && !isInvisibleInkRevealed {
            ZStack {
                Text(message.body)
                    .font(.system(size: fontSize))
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
                .font(.system(size: fontSize, weight: message.sendEffect == "slam" ? .heavy : .regular))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct MessageVisualAndFilePayloadView: View {
    let message: ChatMeMessage
    let actions: MessageBubbleActionDispatcher

    var body: some View {
        switch message.kind {
        case "gif":
            VStack(alignment: .leading, spacing: 6) {
                if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                    #if canImport(UIKit)
                    AnimatedGIFView(url: url)
                        .frame(width: 224, height: 168)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    #else
                    AsyncImage(url: url).frame(width: 224, height: 168)
                    #endif
                }
                if !message.body.isEmpty {
                    Text(message.body).font(.system(size: 15))
                }
            }
        case "video":
            VStack(alignment: .leading, spacing: 6) {
                if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                    ChatVideoBubbleView(url: url)
                }
                if !message.body.isEmpty {
                    Text(message.body).font(.system(size: 15))
                }
            }
        case "image":
            VStack(alignment: .leading, spacing: 6) {
                if let url = ChatMeAPIClient.shared.resolveMediaURL(message.mediaUrl) {
                    Button {
                        actions.onTapImage(url)
                    } label: {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let img):
                                img.resizable()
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
                    Text(message.body).font(.system(size: 15))
                }
            }
        default:
            MessageFileDocumentCardView(message: message, onOpenDocument: actions.onOpenDocument)
        }
    }
}

private struct MessageFileDocumentCardView: View {
    let message: ChatMeMessage
    let onOpenDocument: (URL, String) -> Void

    var body: some View {
        let fName = message.mediaName.isEmpty ? "Document partagé" : message.mediaName
        let sizeStr = ByteCountFormatter.string(fromByteCount: max(0, message.mediaSize), countStyle: .file)

        VStack(alignment: .leading, spacing: 8) {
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
                Text(message.body).font(.system(size: 14))
            }
        }
        .frame(minWidth: 220, alignment: .leading)
    }
}

private struct MessageRichInteractivePayloadView: View {
    let message: ChatMeMessage
    let isMine: Bool
    let theme: ChatMeThemePreset
    let actions: MessageBubbleActionDispatcher

    var body: some View {
        switch message.kind {
        case "voice":
            MessageVoiceNoteBubbleContentView(message: message, isMine: isMine, theme: theme)
        case "poll":
            if let poll = message.poll {
                MessagePollBubbleContentView(poll: poll, isMine: isMine, theme: theme, onVote: actions.onVotePoll)
            }
        case "location":
            MessageLocationBubbleContentView(
                message: message,
                isMine: isMine,
                theme: theme,
                onTapLocation: actions.onTapLocation,
                onStopLiveLocation: actions.onStopLiveLocation
            )
        default:
            if let c = message.sharedContact {
                HStack(spacing: 10) {
                    ChatMeAvatarView(name: c.displayName, avatarUrl: c.avatarUrl, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(c.displayName).font(.system(size: 14.5, weight: .bold))
                        Text("@\(c.handle) · \(c.vipleMail)").font(.system(size: 12)).opacity(0.85)
                    }
                }
            }
        }
    }
}

private struct MessageMegaAndServicePayloadView: View {
    let message: ChatMeMessage
    let myUserId: Int
    let isMine: Bool
    let theme: ChatMeThemePreset
    let fontSize: CGFloat
    let actions: MessageBubbleActionDispatcher

    var body: some View {
        if message.kind == "otp" || message.kind == "delivery" || message.kind == "newswire" {
            MessageOtpOrDeliveryCardView(
                message: message,
                fontSize: fontSize,
                onRestoreOtpMail: actions.onRestoreOtpMail,
                onOpenDeliveryUrl: actions.onOpenDeliveryUrl
            )
        } else if message.kind == "event" {
            if let ev = message.eventPayload {
                EventBubbleCardView(event: ev, myUserId: myUserId, isMine: isMine, onRSVP: actions.onEventRsvp)
            } else {
                Text(message.body).font(.system(size: fontSize))
            }
        } else if message.kind == "game" {
            if let gm = message.gamePayload {
                MiniGameBubbleCardView(game: gm, myUserId: myUserId, isMine: isMine, onMove: actions.onGameMove)
            } else {
                Text(message.body).font(.system(size: fontSize))
            }
        } else {
            MessageMusicTaskOrBookCardView(
                message: message,
                isMine: isMine,
                theme: theme,
                fontSize: fontSize,
                onToggleTask: actions.onToggleTask,
                onOpenUrl: actions.onOpenDeliveryUrl
            )
        }
    }
}

private struct MessageMusicTaskOrBookCardView: View {
    let message: ChatMeMessage
    let isMine: Bool
    let theme: ChatMeThemePreset
    let fontSize: CGFloat
    let onToggleTask: () -> Void
    let onOpenUrl: (String) -> Void

    var body: some View {
        switch message.kind {
        case "music":
            if let mus = message.musicPayload {
                MusicTrackBubbleCardView(music: mus, isMine: isMine)
            } else {
                Text(message.body).font(.system(size: fontSize))
            }
        case "task":
            Button(action: onToggleTask) {
                HStack(spacing: 10) {
                    Image(systemName: message.taskPayload?.done == true ? "checkmark.square.fill" : "square")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(message.taskPayload?.done == true ? ChatMePalette.onlineGreen : (isMine ? .white : theme.primaryColor))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(message.body)
                            .font(.system(size: 15, weight: .bold))
                            .strikethrough(message.taskPayload?.done == true)
                        if let by = message.taskPayload?.completedBy, !by.isEmpty {
                            Text("Terminée par \(by)").font(.system(size: 11)).opacity(0.82)
                        } else {
                            Text("Toucher pour cocher").font(.system(size: 11)).opacity(0.75)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
        default:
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
                        onOpenUrl(u)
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
        }
    }
}

private struct MessageOtpOrDeliveryCardView: View {
    let message: ChatMeMessage
    let fontSize: CGFloat
    let onRestoreOtpMail: (String) -> Void
    let onOpenDeliveryUrl: (String) -> Void

    var body: some View {
        if message.kind == "otp" {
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
        } else if message.kind == "newswire" {
            MessageNewswireEditorialCardView(
                message: message,
                fontSize: fontSize,
                onOpenUrl: onOpenDeliveryUrl
            )
        } else {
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
                    .font(.system(size: fontSize))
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
    }
}

private struct MessageNewswireEditorialCardView: View {
    let message: ChatMeMessage
    let fontSize: CGFloat
    let onOpenUrl: (String) -> Void

    var body: some View {
        let payload = message.newswirePayload
        let category = payload?.category.isEmpty == false ? payload!.category : (message.locationLabel.isEmpty ? "Cenelis Newswire" : message.locationLabel)
        let title = payload?.title.isEmpty == false ? payload!.title : message.body.components(separatedBy: "\n").first ?? "Actualité Cenelis"
        let subtitle = payload?.subtitle ?? ""
        let summary = payload?.summary.isEmpty == false ? payload!.summary : message.body
        let cover = payload?.coverImageUrl.isEmpty == false ? payload!.coverImageUrl : message.mediaUrl
        let targetUrl = payload?.url.isEmpty == false ? payload!.url : message.addressText
        let cta = payload?.ctaLabel.isEmpty == false ? payload!.ctaLabel : "Lire l'actualité complète"

        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: payload?.isMailEdition == true ? "envelope.badge.shield.half.filled.fill" : "newspaper.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(ChatMePalette.aquaMint)
                Text(category.uppercased())
                    .font(.system(size: 10.5, weight: .black, design: .rounded))
                    .foregroundStyle(ChatMePalette.aquaMint)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let mins = payload?.readMinutes, mins > 0 {
                    Text("\(mins) min")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .opacity(0.75)
                }
            }

            if !cover.isEmpty, !cover.hasSuffix("favicon.png"), let imgUrl = URL(string: cover) {
                AsyncImage(url: imgUrl) { phase in
                    if case .success(let img) = phase {
                        img.resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 142)
                            .clipped()
                    } else {
                        Color.primary.opacity(0.06).frame(height: 90)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            Text(title)
                .font(.system(size: fontSize + 0.5, weight: .heavy, design: .rounded))
                .fixedSize(horizontal: false, vertical: true)

            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: max(13, fontSize - 1.5), weight: .semibold))
                    .opacity(0.88)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(summary)
                .font(.system(size: max(13.5, fontSize - 1)))
                .opacity(0.92)
                .fixedSize(horizontal: false, vertical: true)

            if !targetUrl.isEmpty && targetUrl.hasPrefix("http") {
                Button {
                    onOpenUrl(targetUrl)
                } label: {
                    HStack(spacing: 6) {
                        Text(cta)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(ChatMePalette.electricBlue))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .frame(minWidth: 245, maxWidth: 310, alignment: .leading)
    }
}

private struct MessageLocationBubbleContentView: View {
    let message: ChatMeMessage
    let isMine: Bool
    let theme: ChatMeThemePreset
    let onTapLocation: (Double, Double) -> Void
    let onStopLiveLocation: () -> Void

    var body: some View {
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
                    Button(action: onStopLiveLocation) {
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
}

private struct MessageVoiceNoteBubbleContentView: View {
    @EnvironmentObject private var audio: ChatMeAudioEngine
    @Environment(\.colorScheme) private var colorScheme

    let message: ChatMeMessage
    let isMine: Bool
    let theme: ChatMeThemePreset
    @State private var isTranscriptExpanded: Bool = true

    var body: some View {
        let isThisPlaying = audio.playingMessageId == message.id && audio.isPlayingAudio
        let prog = audio.playingMessageId == message.id ? audio.playbackProgress : 0.0
        let transcriptText = audio.resolvedTranscript(for: message)
        let isTranscribing = audio.transcribingMessageIds.contains(message.id)

        VStack(alignment: .leading, spacing: 8) {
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
                            Image(systemName: "waveform.and.mic").font(.system(size: 10, weight: .bold))
                            Text("Transcription").font(.system(size: 10.5, weight: .bold, design: .rounded))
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
}

private struct MessagePollBubbleContentView: View {
    let poll: ChatMePollData
    let isMine: Bool
    let theme: ChatMeThemePreset
    let onVote: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "chart.bar.fill")
                Text(poll.question).font(.system(size: 15, weight: .bold))
            }

            ForEach(poll.options) { opt in
                let pct = poll.totalVotes > 0 ? Double(opt.votes) / Double(poll.totalVotes) : 0
                Button {
                    onVote(opt.id)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Image(systemName: opt.votedByMe ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 14, weight: .bold))
                            Text(opt.text).font(.system(size: 13.5, weight: .semibold))
                            Spacer()
                            Text("\(opt.votes)").font(.system(size: 12, weight: .bold))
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
}

private struct MessageReactionsCapsulesRowView: View {
    @Environment(\.colorScheme) private var colorScheme
    let reactions: [ChatMeReactionSummary]
    let theme: ChatMeThemePreset
    let onReact: (String) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(reactions, id: \.emoji) { rx in
                Button {
                    onReact(rx.emoji)
                } label: {
                    HStack(spacing: 3) {
                        Text(rx.emoji).font(.system(size: 12.5))
                        if rx.count > 1 {
                            Text("\(rx.count)").font(.system(size: 11, weight: .bold))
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
}

private struct MessageMetadataFooterRowView: View {
    let message: ChatMeMessage
    let isMine: Bool
    let hasActiveReminder: Bool
    let onInspectMrte: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            if message.isMailRteEncrypted {
                Button(action: onInspectMrte) {
                    HStack(spacing: 2) {
                        Image(systemName: "lock.shield.fill").font(.system(size: 9.5))
                        Text(".mrte").font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(ChatMePalette.aquaMint)
                }
                .buttonStyle(.plain)
            }
            if message.isStarred {
                Image(systemName: "star.fill").font(.system(size: 9.5)).foregroundStyle(ChatMePalette.starAmber)
            }
            if hasActiveReminder {
                Image(systemName: "bell.badge.fill").font(.system(size: 9.5)).foregroundStyle(ChatMePalette.starAmber)
            }
            if message.isSilent {
                HStack(spacing: 2) {
                    Image(systemName: "bell.slash.fill").font(.system(size: 9))
                    Text("Silencieux").font(.system(size: 9.5, weight: .semibold))
                }
                .foregroundStyle(ChatMePalette.violetPulse)
            }
            if !message.ephemeralPolicy.isEmpty {
                Image(systemName: "hourglass").font(.system(size: 9.5, weight: .bold)).foregroundStyle(ChatMePalette.violetPulse)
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
                Text("Modifié ·").font(.system(size: 10.5)).foregroundStyle(.secondary)
            }
            Text(ChatMeDateFormatter.messageClockTime(from: message.createdAtUtc))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)

            if isMine {
                HStack(spacing: -3) {
                    Image(systemName: "checkmark").font(.system(size: 9.5, weight: .bold))
                    if message.receiptState == "delivered" || message.receiptState == "read" {
                        Image(systemName: "checkmark").font(.system(size: 9.5, weight: .bold))
                    }
                }
                .foregroundStyle(message.receiptState == "read" ? ChatMePalette.aquaMint : .secondary)
            }
        }
        .padding(.horizontal, 4)
    }
}
