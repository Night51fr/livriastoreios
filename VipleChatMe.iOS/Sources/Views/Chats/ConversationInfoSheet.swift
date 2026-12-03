import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Fiche Infos Discussion, Studio Thèmes Complet & Cenelis MailRTE (`ConversationInfoSheet.swift` • Swift 6)

public struct ConversationInfoSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public let conversation: ChatMeConversation
    @State private var ephemeralMode: String = "off"
    @State private var mailRteEnabled: Bool = false
    @State private var privateRteEnabled: Bool = false
    @State private var showingThemeStudio: Bool = false
    @State private var showingOtpRecoverySheet: Bool = false
    @State private var showingFollowParcelSheet: Bool = false
    @State private var showingNicknamesSheet: Bool = false
    @State private var showingGroupModerationSheet: Bool = false

    public init(conversation: ChatMeConversation) {
        self.conversation = conversation
    }

    private var currentConv: ChatMeConversation {
        vm.conversations.first(where: { $0.id == conversation.id }) ?? conversation
    }

    private var resolvedTheme: ChatMeThemePreset {
        ChatMeThemePreset.resolve(
            currentConv.themeId,
            customPrimaryHex: currentConv.customPrimaryHex,
            customSecondaryHex: currentConv.customSecondaryHex
        )
    }

    private var sharedPhotos: [ChatMeMessage] {
        (vm.messagesByConversation[conversation.id] ?? []).filter {
            (["image", "gif", "video"].contains($0.kind)) && !$0.deletedForEveryone && !$0.mediaUrl.isEmpty
        }
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        ChatMeAvatarView(
                            name: currentConv.title,
                            avatarUrl: currentConv.avatarUrl,
                            colorHex: currentConv.avatarColor,
                            size: 86,
                            isOnline: currentConv.isOnline,
                            isGroup: currentConv.isGroup
                        )

                        HStack(spacing: 6) {
                            Text(currentConv.title)
                                .font(.system(size: 22, weight: .black, design: .rounded))
                            if currentConv.isVerified || currentConv.peer?.isVerified == true {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 17))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }

                        if currentConv.isReadOnly {
                            Text(currentConv.isOtpService
                                 ? "Conversation officielle de codes OTP (.mrte · lecture seule)"
                                 : (currentConv.isDeliveryService
                                     ? "Canal officiel de suivi de colis Viple Delivery (lecture seule)"
                                     : "Conversation de service en lecture seule"))
                                .font(.system(size: 13))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                        } else if let peer = currentConv.peer {
                            Text("@\(peer.handle) · \(peer.vipleMail)")
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                            if !peer.aboutBio.isEmpty {
                                Text(peer.aboutBio)
                                    .font(.system(size: 13.5))
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 12)
                            }
                        } else if !currentConv.description.isEmpty {
                            Text(currentConv.description)
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        }

                        if let peer = currentConv.peer, !currentConv.isReadOnly {
                            HStack(spacing: 22) {
                                quickHeaderCircle(icon: "phone.fill", label: "Audio") {
                                    dismiss()
                                    Task { await vm.startCall(with: peer, isVideo: false) }
                                }
                                quickHeaderCircle(icon: "video.fill", label: "Vidéo") {
                                    dismiss()
                                    Task { await vm.startCall(with: peer, isVideo: true) }
                                }
                                NavigationLink {
                                    UserProfileDetailView(initialUser: peer)
                                        .environmentObject(vm)
                                } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: "person.crop.circle.fill")
                                            .font(.system(size: 17, weight: .bold))
                                            .foregroundStyle(resolvedTheme.primaryColor)
                                            .frame(width: 44, height: 44)
                                            .background(Circle().fill(resolvedTheme.primaryColor.opacity(0.14)))
                                        Text("Profil")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)

                                quickHeaderCircle(
                                    icon: "paintpalette.fill",
                                    label: "Thème"
                                ) {
                                    showingThemeStudio = true
                                }

                                quickHeaderCircle(
                                    icon: currentConv.isMuted ? "bell.fill" : "bell.slash.fill",
                                    label: currentConv.isMuted ? "Son actif" : "Sourdine"
                                ) {
                                    Task { await vm.setConversationPreference(currentConv, isMuted: !currentConv.isMuted) }
                                }
                            }
                            .padding(.top, 6)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }

                // Studio Thèmes & Apparence avancé
                Section("Thème & Personnalisation") {
                    Button {
                        showingThemeStudio = true
                    } label: {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(resolvedTheme.bubbleGradient)
                                    .frame(width: 52, height: 52)
                                Image(systemName: "sparkles.rectangle.stack.fill")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(.white)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text("Studio Thèmes & Apparence")
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(.primary)
                                Text("\(resolvedTheme.name) · Bulles \(bubbleStyleDisplayName(currentConv.bubbleStyle)) · Réaction \(currentConv.quickReactionEmoji)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(ChatMeThemePreset.defaults) { theme in
                                let isSelected = currentConv.customPrimaryHex.isEmpty && currentConv.themeId == theme.id
                                Button {
                                    ChatMeHaptics.light()
                                    Task {
                                        await vm.updateConversationSettings(
                                            conversationId: currentConv.id,
                                            themeId: theme.id,
                                            customPrimaryHex: "",
                                            customSecondaryHex: ""
                                        )
                                    }
                                } label: {
                                    VStack(spacing: 5) {
                                        Circle()
                                            .fill(theme.bubbleGradient)
                                            .frame(width: 40, height: 40)
                                            .overlay(
                                                Image(systemName: theme.icon)
                                                    .foregroundStyle(.white)
                                                    .font(.system(size: 15, weight: .bold))
                                            )
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.primary, lineWidth: isSelected ? 2.5 : 0)
                                            )
                                        Text(theme.name)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .frame(width: 72)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                if currentConv.isReadOnly {
                    Section("Service en lecture seule") {
                        if currentConv.isOtpService {
                            Label("Chaque code OTP reçu par mail est chiffré en .mrte et s'efface automatiquement après 10 minutes.", systemImage: "lock.shield.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)

                            NavigationLink {
                                ChatMeOtpAddonDetailView()
                                    .environmentObject(vm)
                            } label: {
                                Label("Un mail détecté à tort ? Restaurer dans Viple Mail", systemImage: "arrow.uturn.backward.circle.fill")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        } else if currentConv.isDeliveryService {
                            Label("Ce canal officiel vous prévient automatiquement dès qu'un colis Viple Delivery franchit une étape.", systemImage: "shippingbox.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)

                            Button {
                                showingFollowParcelSheet = true
                            } label: {
                                Label("Suivre un nouveau colis", systemImage: "plus.circle.fill")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                        }
                    }
                } else {
                    Section {
                        Toggle(isOn: $mailRteEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Label("Chiffrer avec Cenelis MailRTE 1.2", systemImage: "lock.shield.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                Text("Protège les messages en temps réel avec Double Ratchet dans des conteneurs .mrte signés.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .tint(ChatMePalette.aquaMint)
                        .onChange(of: mailRteEnabled) { _, val in
                            guard val != currentConv.mailRteEnabled else { return }
                            Task {
                                await vm.updateConversationSettings(
                                    conversationId: currentConv.id,
                                    mailRteEnabled: val
                                )
                            }
                        }

                        if vm.canUsePrivateRte {
                            Toggle(isOn: $privateRteEnabled) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Label("Envoyer en Cenelis PrivateRTE", systemImage: "key.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                    Text("Chiffrement intégral sur votre appareil : même Cenelis SA ne possède aucune clé pour lire vos messages.")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .tint(Color(chatMeHex: "#10B981"))
                            .onChange(of: privateRteEnabled) { _, val in
                                guard val != currentConv.privateRteEnabled else { return }
                                Task {
                                    await vm.updateConversationSettings(
                                        conversationId: currentConv.id,
                                        privateRteEnabled: val
                                    )
                                }
                            }
                        }
                    } header: {
                        Text("Protection des échanges")
                    }

                    Section {
                        Picker("Mode éphémère", selection: $ephemeralMode) {
                            Text("Désactivé").tag("off")
                            Text("Après lecture").tag("after_read")
                            Text("Après 24 heures").tag("24h")
                        }
                        .onChange(of: ephemeralMode) { _, val in
                            guard val != currentConv.ephemeralMode else { return }
                            Task {
                                await vm.updateConversationSettings(
                                    conversationId: currentConv.id,
                                    ephemeralMode: val
                                )
                            }
                        }

                        Button {
                            showingNicknamesSheet = true
                        } label: {
                            Label("Surnoms dans la discussion", systemImage: "tag.fill")
                        }

                        Button {
                            Task { await vm.toggleConversationVaultLock(currentConv) }
                        } label: {
                            Label(
                                currentConv.isLocked ? "Retirer du coffre verrouillé Face ID" : "Verrouiller cette discussion par Face ID",
                                systemImage: "faceid"
                            )
                        }

                        if currentConv.isGroup {
                            Button {
                                showingGroupModerationSheet = true
                            } label: {
                                Label("Rôles, mode lent & lien d'invitation", systemImage: "shield.lefthalf.filled.badge.checkmark")
                            }
                        }
                    } header: {
                        Text("Mode éphémère & Outils")
                    } footer: {
                        Text("En mode éphémère, les nouveaux messages s'effacent automatiquement après lecture par le destinataire ou au bout de 24 heures.")
                    }
                }

                if !sharedPhotos.isEmpty {
                    Section("Médias récents (\(sharedPhotos.count))") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(sharedPhotos) { item in
                                    if let url = ChatMeAPIClient.shared.resolveMediaURL(item.mediaUrl) {
                                        AsyncImage(url: url) { phase in
                                            if case .success(let img) = phase {
                                                img.resizable().scaledToFill()
                                            } else {
                                                Color.gray.opacity(0.2)
                                            }
                                        }
                                        .frame(width: 78, height: 78)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                if currentConv.isGroup {
                    Section("Participants (\(currentConv.members.count))") {
                        ForEach(currentConv.members) { member in
                            NavigationLink {
                                UserProfileDetailView(initialUser: member)
                                    .environmentObject(vm)
                            } label: {
                                HStack(spacing: 12) {
                                    ChatMeAvatarView(
                                        name: member.displayName,
                                        avatarUrl: member.avatarUrl,
                                        colorHex: member.avatarColor,
                                        size: 40,
                                        isOnline: member.isOnline
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(member.displayName)
                                            .font(.system(size: 15, weight: .semibold))
                                        Text("@\(member.handle)")
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if member.id == currentConv.createdById {
                                        Text("Créateur")
                                            .font(.system(size: 11, weight: .bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                    }
                                }
                            }
                        }

                        Button(role: .destructive) {
                            Task {
                                await vm.leaveGroup(conversationId: currentConv.id)
                                dismiss()
                            }
                        } label: {
                            Label(currentConv.isChannel ? "Quitter ce canal" : "Quitter ce groupe", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
            }
            .navigationTitle("Infos")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                ephemeralMode = currentConv.ephemeralMode.isEmpty ? "off" : currentConv.ephemeralMode
                mailRteEnabled = currentConv.mailRteEnabled
                privateRteEnabled = currentConv.privateRteEnabled
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .sheet(isPresented: $showingThemeStudio) {
                ConversationThemeStudioSheet(conversation: currentConv)
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingFollowParcelSheet) {
                FollowDeliveryParcelSheet()
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingNicknamesSheet) {
                ConversationNicknamesSheet(conversationId: currentConv.id)
                    .environmentObject(vm)
            }
            .sheet(isPresented: $showingGroupModerationSheet) {
                GroupModerationAndInviteSheet(conversationId: currentConv.id)
                    .environmentObject(vm)
            }
        }
    }

    private func bubbleStyleDisplayName(_ raw: String) -> String {
        switch raw {
        case "capsule": return "Capsule"
        case "glass": return "Cristal"
        case "minimal": return "Minimal"
        default: return "Modernes"
        }
    }

    private func quickHeaderCircle(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(resolvedTheme.primaryColor)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(resolvedTheme.primaryColor.opacity(0.14)))
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Studio Complet de Thèmes & Apparence de Discussion (`ConversationThemeStudioSheet`)

public struct ConversationThemeStudioSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public let conversation: ChatMeConversation

    @State private var selectedThemeId: String
    @State private var useCustomColors: Bool
    @State private var customPrimaryColor: Color
    @State private var customSecondaryColor: Color
    @State private var bubbleStyle: String
    @State private var wallpaperPattern: String
    @State private var wallpaperDimming: Double
    @State private var wallpaperBlur: Double
    @State private var fontScale: String
    @State private var quickReactionEmoji: String
    @State private var pickedWallpaperItem: PhotosPickerItem? = nil
    @State private var isUploadingWallpaper: Bool = false
    @State private var isSaving: Bool = false

    private let quickEmojiChoices = ["❤️", "🔥", "😂", "🫶", "⚡", "🎉", "💎", "👍", "🤩", "🚀"]

    public init(conversation: ChatMeConversation) {
        self.conversation = conversation
        _selectedThemeId = State(initialValue: conversation.themeId)
        let hasCustom = conversation.customPrimaryHex.count >= 6
        _useCustomColors = State(initialValue: hasCustom)
        let basePreset = ChatMeThemePreset.resolve(conversation.themeId)
        _customPrimaryColor = State(initialValue: Color(chatMeHex: hasCustom ? conversation.customPrimaryHex : basePreset.primaryHex))
        _customSecondaryColor = State(initialValue: Color(chatMeHex: conversation.customSecondaryHex.count >= 6 ? conversation.customSecondaryHex : basePreset.secondaryHex))
        _bubbleStyle = State(initialValue: conversation.bubbleStyle.isEmpty ? "modern" : conversation.bubbleStyle)
        _wallpaperPattern = State(initialValue: conversation.wallpaperPattern.isEmpty ? "none" : conversation.wallpaperPattern)
        _wallpaperDimming = State(initialValue: conversation.wallpaperDimming)
        _wallpaperBlur = State(initialValue: conversation.wallpaperBlur)
        _fontScale = State(initialValue: conversation.fontScale.isEmpty ? "normal" : conversation.fontScale)
        _quickReactionEmoji = State(initialValue: conversation.quickReactionEmoji.isEmpty ? "❤️" : conversation.quickReactionEmoji)
    }

    private var currentConv: ChatMeConversation {
        vm.conversations.first(where: { $0.id == conversation.id }) ?? conversation
    }

    private var previewPreset: ChatMeThemePreset {
        if useCustomColors {
            return ChatMeThemePreset.resolve(
                selectedThemeId,
                customPrimaryHex: customPrimaryColor.toChatMeHexString(),
                customSecondaryHex: customSecondaryColor.toChatMeHexString()
            )
        }
        return ChatMeThemePreset.resolve(selectedThemeId)
    }

    private var previewCornerRadius: CGFloat {
        switch bubbleStyle {
        case "capsule": return 26
        case "minimal": return 10
        case "glass": return 20
        default: return 19
        }
    }

    private var previewFontSize: CGFloat {
        switch fontScale {
        case "compact": return 14
        case "large": return 17.5
        default: return 15.5
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // 1. Aperçu en direct de la discussion
                    livePreviewCard

                    // 2. Palette des 12 Thèmes Designer
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Palettes & Ambiances Designer (12 thèmes)", systemImage: "swatchpalette.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                            ForEach(ChatMeThemePreset.defaults) { preset in
                                let active = !useCustomColors && selectedThemeId == preset.id
                                Button {
                                    ChatMeHaptics.light()
                                    useCustomColors = false
                                    selectedThemeId = preset.id
                                    customPrimaryColor = preset.primaryColor
                                    customSecondaryColor = preset.secondaryColor
                                } label: {
                                    VStack(spacing: 6) {
                                        Circle()
                                            .fill(preset.bubbleGradient)
                                            .frame(width: 42, height: 42)
                                            .overlay(
                                                Image(systemName: preset.icon)
                                                    .foregroundStyle(.white)
                                                    .font(.system(size: 16, weight: .bold))
                                            )
                                            .overlay(
                                                Circle().stroke(Color.primary, lineWidth: active ? 2.5 : 0)
                                            )
                                        Text(preset.name)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(ChatMePalette.cardBackground(for: colorScheme))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(active ? preset.primaryColor : Color.primary.opacity(0.08), lineWidth: 1.5)
                                            )
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // 3. Dégradé bicolore sur-mesure
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle(isOn: $useCustomColors) {
                            Label("Créer mon dégradé sur-mesure", systemImage: "eyedropper.halffull")
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        }
                        .tint(previewPreset.primaryColor)

                        if useCustomColors {
                            HStack(spacing: 16) {
                                ColorPicker("Couleur 1", selection: $customPrimaryColor, supportsOpacity: false)
                                    .font(.system(size: 13.5, weight: .semibold))
                                ColorPicker("Couleur 2", selection: $customSecondaryColor, supportsOpacity: false)
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    // 4. Style géométrique des bulles & Taille du texte
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Forme des bulles & Typographie", systemImage: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            ForEach([
                                ("modern", "Moderne", "bubble.right.fill"),
                                ("capsule", "Capsule", "capsule.fill"),
                                ("glass", "Cristal", "sparkles"),
                                ("minimal", "Minimal", "rectangle.fill")
                            ], id: \.0) { item in
                                let sel = bubbleStyle == item.0
                                Button {
                                    ChatMeHaptics.light()
                                    bubbleStyle = item.0
                                } label: {
                                    VStack(spacing: 5) {
                                        Image(systemName: item.2)
                                            .font(.system(size: 15, weight: .bold))
                                        Text(item.1)
                                            .font(.system(size: 11.5, weight: .bold))
                                    }
                                    .foregroundStyle(sel ? .white : ChatMePalette.primaryText(for: colorScheme))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(sel ? AnyShapeStyle(previewPreset.bubbleGradient) : AnyShapeStyle(ChatMePalette.subtleFill(for: colorScheme)))
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        Picker("Taille du texte", selection: $fontScale) {
                            Text("Compacte").tag("compact")
                            Text("Normale").tag("normal")
                            Text("Grande").tag("large")
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    // 5. Motifs d'ambiance vectoriels + Photo Galerie + Flou & Contraste
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Motif d'ambiance & Fond d'écran", systemImage: "sparkles.tv.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach([
                                    ("none", "Aucun", "circle.slash"),
                                    ("aurora", "Aurore", "aqi.medium"),
                                    ("constellation", "Étoiles", "sparkles"),
                                    ("cybergrid", "Grille Néon", "squareshape.split.3x3"),
                                    ("bubbles", "Bulles", "bubbles.and.sparkles.fill"),
                                    ("hearts", "Cœurs", "heart.fill")
                                ], id: \.0) { pat in
                                    let sel = wallpaperPattern == pat.0
                                    Button {
                                        ChatMeHaptics.light()
                                        wallpaperPattern = pat.0
                                    } label: {
                                        Label(pat.1, systemImage: pat.2)
                                            .font(.system(size: 12.5, weight: .bold))
                                            .foregroundStyle(sel ? .white : ChatMePalette.primaryText(for: colorScheme))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(
                                                Capsule().fill(sel ? AnyShapeStyle(previewPreset.bubbleGradient) : AnyShapeStyle(ChatMePalette.subtleFill(for: colorScheme)))
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        Divider()

                        HStack(spacing: 12) {
                            PhotosPicker(selection: $pickedWallpaperItem, matching: .images) {
                                Label(
                                    currentConv.wallpaperUrl.isEmpty ? "Importer une photo" : "Changer la photo",
                                    systemImage: "photo.on.rectangle.angled"
                                )
                                .font(.system(size: 13.5, weight: .bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(previewPreset.primaryColor.opacity(0.14)))
                                .foregroundStyle(previewPreset.primaryColor)
                            }
                            .disabled(isUploadingWallpaper)

                            if isUploadingWallpaper {
                                ProgressView()
                            }

                            if !currentConv.wallpaperUrl.isEmpty {
                                Button(role: .destructive) {
                                    Task { await vm.clearConversationWallpaper(for: currentConv) }
                                } label: {
                                    Label("Retirer", systemImage: "trash")
                                        .font(.system(size: 13, weight: .bold))
                                }
                            }
                        }
                        .onChange(of: pickedWallpaperItem) { _, newItem in
                            guard let newItem else { return }
                            Task {
                                isUploadingWallpaper = true
                                if let raw = try? await newItem.loadTransferable(type: Data.self), !raw.isEmpty {
                                    #if canImport(UIKit)
                                    let jpeg = UIImage(data: raw)?.jpegData(compressionQuality: 0.86) ?? raw
                                    #else
                                    let jpeg = raw
                                    #endif
                                    await vm.uploadConversationWallpaper(imageData: jpeg, for: currentConv)
                                }
                                pickedWallpaperItem = nil
                                isUploadingWallpaper = false
                            }
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Assombrissement du fond")
                                    .font(.system(size: 12.5, weight: .semibold))
                                Spacer()
                                Text("\(Int((wallpaperDimming * 100).rounded())) %")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Slider(value: $wallpaperDimming, in: 0.0...0.75, step: 0.05)
                                .tint(previewPreset.primaryColor)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("Flou artistique du fond")
                                    .font(.system(size: 12.5, weight: .semibold))
                                Spacer()
                                Text("\(Int(wallpaperBlur.rounded())) pt")
                                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                            Slider(value: $wallpaperBlur, in: 0.0...18.0, step: 1.0)
                                .tint(previewPreset.primaryColor)
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    // 6. Emoji de réaction rapide par défaut
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Emoji coup de cœur rapide de la discussion", systemImage: "hand.thumbsup.fill")
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(quickEmojiChoices, id: \.self) { emoji in
                                    let sel = quickReactionEmoji == emoji
                                    Button {
                                        ChatMeHaptics.light()
                                        quickReactionEmoji = emoji
                                    } label: {
                                        Text(emoji)
                                            .font(.system(size: 26))
                                            .frame(width: 46, height: 46)
                                            .background(
                                                Circle()
                                                    .fill(sel ? previewPreset.primaryColor.opacity(0.22) : ChatMePalette.subtleFill(for: colorScheme))
                                                    .overlay(
                                                        Circle().stroke(sel ? previewPreset.primaryColor : Color.clear, lineWidth: 2)
                                                    )
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ChatMePalette.cardBackground(for: colorScheme)))

                    Button {
                        saveAllThemeSettings()
                    } label: {
                        HStack(spacing: 8) {
                            if isSaving {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 16, weight: .bold))
                            }
                            Text("Appliquer ce thème à la discussion")
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(previewPreset.bubbleGradient)
                        )
                    }
                    .disabled(isSaving)
                }
                .padding(16)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Studio Thèmes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Appliquer") {
                        saveAllThemeSettings()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private var livePreviewCard: some View {
        ZStack {
            ChatMePalette.screenBackground(for: colorScheme)
            if colorScheme == .dark {
                previewPreset.tintBackgroundColor.opacity(0.55)
            } else {
                previewPreset.primaryColor.opacity(0.08)
            }

            if !currentConv.wallpaperUrl.isEmpty,
               let wpURL = ChatMeAPIClient.shared.resolveMediaURL(currentConv.wallpaperUrl) {
                AsyncImage(url: wpURL) { phase in
                    if case .success(let img) = phase {
                        img.resizable()
                            .scaledToFill()
                            .blur(radius: wallpaperBlur)
                    }
                }
            }

            ChatMeWallpaperPatternOverlay(
                pattern: wallpaperPattern,
                primaryColor: previewPreset.primaryColor,
                secondaryColor: previewPreset.secondaryColor
            )

            Color.black.opacity(wallpaperDimming * (colorScheme == .dark ? 1.0 : 0.45))

            VStack(spacing: 10) {
                HStack {
                    Text("Salut ! Tu aimes ce nouveau thème ? ✨")
                        .font(.system(size: previewFontSize))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                        .padding(.horizontal, 13)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: previewCornerRadius, style: .continuous)
                                .fill(bubbleStyle == "glass"
                                      ? AnyShapeStyle(.ultraThinMaterial)
                                      : AnyShapeStyle(ChatMePalette.incomingBubble(for: colorScheme)))
                        )
                    Spacer()
                }

                HStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Text("Adoré ! C'est super fluide \(quickReactionEmoji)")
                            .font(.system(size: previewFontSize))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 9)
                            .background(
                                RoundedRectangle(cornerRadius: previewCornerRadius, style: .continuous)
                                    .fill(previewPreset.bubbleGradient.opacity(bubbleStyle == "glass" ? 0.78 : 1.0))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: previewCornerRadius, style: .continuous)
                                            .stroke(Color.white.opacity(bubbleStyle == "glass" ? 0.35 : 0.0), lineWidth: 1)
                                    )
                            )
                    }
                }
            }
            .padding(16)
        }
        .frame(height: 168)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    private func saveAllThemeSettings() {
        guard !isSaving else { return }
        isSaving = true
        let cph = useCustomColors ? customPrimaryColor.toChatMeHexString() : ""
        let csh = useCustomColors ? customSecondaryColor.toChatMeHexString() : ""

        Task {
            await vm.setConversationPreference(
                currentConv,
                wallpaperDimming: wallpaperDimming,
                wallpaperBlur: wallpaperBlur,
                fontScale: fontScale
            )
            await vm.updateConversationSettings(
                conversationId: currentConv.id,
                themeId: selectedThemeId,
                bubbleStyle: bubbleStyle,
                wallpaperPattern: wallpaperPattern,
                customPrimaryHex: cph,
                customSecondaryHex: csh,
                quickReactionEmoji: quickReactionEmoji
            )
            isSaving = false
            ChatMeHaptics.success()
            vm.showToast("Thème de la discussion mis à jour")
            dismiss()
        }
    }
}
