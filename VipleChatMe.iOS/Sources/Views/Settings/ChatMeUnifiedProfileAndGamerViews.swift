import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - IntuitivUpdate 2026.12.5 : « Personnaliser mon profil » Unifié, Recadrage Natif & Assistant Cenelis Games Hub

private enum UnifiedProfileTab: String, CaseIterable, Identifiable {
    case identity = "Identité"
    case showcase = "Vitrine"
    case gamer = "Gamer Hub"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .identity: return "person.text.rectangle.fill"
        case .showcase: return "sparkles.rectangle.stack.fill"
        case .gamer: return "gamecontroller.fill"
        }
    }
}

private enum UnifiedProfileModalRoute: Identifiable {
    case note24h
    case avatar3d
    case livriaPicker
    case gamerWizardOrEditor
    #if canImport(UIKit)
    case cropBanner(id: UUID, image: UIImage)
    case cropAvatar(id: UUID, image: UIImage)
    #endif

    var id: String {
        switch self {
        case .note24h: return "note24h"
        case .avatar3d: return "avatar3d"
        case .livriaPicker: return "livria"
        case .gamerWizardOrEditor: return "gamer"
        #if canImport(UIKit)
        case .cropBanner(let u, _): return "crop_banner_\(u.uuidString)"
        case .cropAvatar(let u, _): return "crop_avatar_\(u.uuidString)"
        #endif
        }
    }
}

// MARK: - 1. Vue Unifiée, Animée & Native « Personnaliser mon profil »

public struct ChatMeUnifiedProfileCustomizerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Namespace private var tabNamespace

    @State private var selectedTab: UnifiedProfileTab = .identity
    @State private var modalRoute: UnifiedProfileModalRoute? = nil

    // Sélecteurs Photos natifs pilotés depuis les menus « Crayon »
    @State private var showBannerPhotoPicker: Bool = false
    @State private var bannerPhotoItem: PhotosPickerItem? = nil
    @State private var showAvatarPhotoPicker: Bool = false
    @State private var avatarPhotoItem: PhotosPickerItem? = nil
    @State private var showInlineBannerGradients: Bool = false
    @State private var showInlineAvatarFrames: Bool = false
    @State private var isDownloadingCurrentBanner: Bool = false

    // Champs Identité & Vitrine
    @State private var displayName: String = ""
    @State private var handle: String = ""
    @State private var aboutBio: String = ""
    @State private var moodEmoji: String = "⚡"
    @State private var moodText: String = ""
    @State private var avatarColor: String = "#1A66FF"
    @State private var bannerTheme: String = "cobalt_aurora"
    @State private var avatarFrame: String = "none"
    @State private var websiteUrl: String = ""
    @State private var favoriteMusic: String = ""
    @State private var favoriteBook: ChatMeLivriaBook? = nil
    @State private var removedFavoriteBook: Bool = false
    @State private var hobbies: String = ""
    @State private var availability: String = ""
    @State private var joinReason: String = ""
    @State private var showMoreAboutFields: Bool = false
    @State private var isSaving: Bool = false

    public init() {}

    public var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                ProfileInteractiveHeroEditorCard(
                    user: livePreviewUser,
                    isDownloadingBanner: isDownloadingCurrentBanner,
                    showInlineBannerGradients: $showInlineBannerGradients,
                    showInlineAvatarFrames: $showInlineAvatarFrames,
                    bannerTheme: $bannerTheme,
                    avatarFrame: $avatarFrame,
                    onImportBanner: { showBannerPhotoPicker = true },
                    onCropExistingBanner: { Task { await openCropForCurrentBanner() } },
                    onRemoveBanner: {
                        Task {
                            await vm.updateBentoProfile(bannerUrl: "")
                            ChatMeHaptics.light()
                        }
                    },
                    onImportAvatar: { showAvatarPhotoPicker = true },
                    onOpenAvatar3D: { modalRoute = .avatar3d },
                    onOpenNote24h: { modalRoute = .note24h }
                )

                segmentedTabsBar

                Group {
                    switch selectedTab {
                    case .identity:
                        ProfileIdentityFormCard(
                            displayName: $displayName,
                            handle: $handle,
                            aboutBio: $aboutBio,
                            moodEmoji: $moodEmoji,
                            moodText: $moodText,
                            avatarColor: $avatarColor
                        )
                    case .showcase:
                        ProfileShowcaseFormCard(
                            favoriteBook: $favoriteBook,
                            removedFavoriteBook: $removedFavoriteBook,
                            favoriteMusic: $favoriteMusic,
                            websiteUrl: $websiteUrl,
                            hobbies: $hobbies,
                            availability: $availability,
                            joinReason: $joinReason,
                            showMoreAboutFields: $showMoreAboutFields,
                            onPickLivriaBook: { modalRoute = .livriaPicker }
                        )
                    case .gamer:
                        ProfileGamerHubSummaryTabCard(
                            gamer: vm.me.gamerHub,
                            fallbackAvatarUrl: vm.me.avatarUrl,
                            fallbackName: vm.me.displayName,
                            onOpenWizardOrEditor: { modalRoute = .gamerWizardOrEditor }
                        )
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
        .navigationTitle("Personnaliser mon profil")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task { await saveAllChanges() }
                } label: {
                    if isSaving {
                        ProgressView()
                    } else {
                        Text("Enregistrer")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                }
                .disabled(isSaving)
            }
        }
        .onAppear(perform: hydrateFieldsFromMe)
        .photosPicker(isPresented: $showBannerPhotoPicker, selection: $bannerPhotoItem, matching: .images)
        .photosPicker(isPresented: $showAvatarPhotoPicker, selection: $avatarPhotoItem, matching: .images)
        .onChange(of: bannerPhotoItem) { _, item in
            guard let item else { return }
            Task {
                #if canImport(UIKit)
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    modalRoute = .cropBanner(id: UUID(), image: img)
                }
                #endif
                bannerPhotoItem = nil
            }
        }
        .onChange(of: avatarPhotoItem) { _, item in
            guard let item else { return }
            Task {
                #if canImport(UIKit)
                if let data = try? await item.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    modalRoute = .cropAvatar(id: UUID(), image: img)
                }
                #endif
                avatarPhotoItem = nil
            }
        }
        .sheet(item: $modalRoute) { route in
            switch route {
            case .note24h:
                ChatMeNote24hComposerSheet()
                    .environmentObject(vm)
            case .avatar3d:
                ChatMeAvatar3DStudioSheet()
                    .environmentObject(vm)
            case .livriaPicker:
                ChatMePublicLivriaBookPickerSheet { chosen in
                    favoriteBook = chosen
                    removedFavoriteBook = false
                }
                .environmentObject(vm)
            case .gamerWizardOrEditor:
                ChatMeGamerCustomizationStudioView()
                    .environmentObject(vm)
                    .environmentObject(ChatMeAppThemeManager.shared)
            #if canImport(UIKit)
            case .cropBanner(_, let image):
                ChatMeNativeImageCropperSheet(
                    title: "Recadrer la bannière",
                    sourceImage: image,
                    aspectRatio: 3.0,
                    isCircularMask: false
                ) { croppedJPEG in
                    Task {
                        await vm.uploadProfileBanner(imageData: croppedJPEG)
                    }
                }
            case .cropAvatar(_, let image):
                ChatMeNativeImageCropperSheet(
                    title: "Recadrer la photo de profil",
                    sourceImage: image,
                    aspectRatio: 1.0,
                    isCircularMask: true
                ) { croppedJPEG in
                    Task {
                        await vm.uploadNewAvatar(imageData: croppedJPEG)
                    }
                }
            #endif
            }
        }
    }

    private var livePreviewUser: ChatMeUser {
        var copy = vm.me
        if !displayName.trimmingCharacters(in: .whitespaces).isEmpty {
            copy.displayName = displayName
        }
        if !handle.trimmingCharacters(in: .whitespaces).isEmpty {
            copy.handle = handle
        }
        copy.aboutBio = aboutBio
        copy.moodEmoji = moodEmoji
        copy.moodText = moodText
        copy.avatarColor = avatarColor
        copy.bannerTheme = bannerTheme
        copy.avatarFrame = avatarFrame
        return copy
    }

    private var segmentedTabsBar: some View {
        HStack(spacing: 6) {
            ForEach(UnifiedProfileTab.allCases) { tab in
                let isSelected = (selectedTab == tab)
                Button {
                    ChatMeHaptics.light()
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 12.5, weight: .bold))
                        Text(tab.rawValue)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(isSelected ? Color.white : ChatMePalette.primaryText(for: colorScheme))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(ChatMePalette.brandGradient)
                                .matchedGeometryEffect(id: "profileTabPill", in: tabNamespace)
                                .shadow(color: ChatMePalette.electricBlue.opacity(0.28), radius: 8, y: 3)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(
            Capsule()
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }

    private func hydrateFieldsFromMe() {
        displayName = vm.me.displayName
        handle = vm.me.handle
        aboutBio = vm.me.aboutBio
        moodEmoji = vm.me.moodEmoji.isEmpty ? "⚡" : vm.me.moodEmoji
        moodText = vm.me.moodText
        avatarColor = vm.me.avatarColor
        bannerTheme = vm.me.bannerTheme.isEmpty ? "cobalt_aurora" : vm.me.bannerTheme
        avatarFrame = vm.me.avatarFrame.isEmpty ? "none" : vm.me.avatarFrame
        websiteUrl = vm.me.websiteUrl
        favoriteMusic = vm.me.favoriteMusic
        favoriteBook = vm.me.favoriteBook
        hobbies = vm.me.hobbies
        availability = vm.me.availability
        joinReason = vm.me.joinReason
        removedFavoriteBook = false
        showMoreAboutFields = !(hobbies.isEmpty && availability.isEmpty && joinReason.isEmpty)
    }

    private func openCropForCurrentBanner() async {
        #if canImport(UIKit)
        guard !vm.me.bannerUrl.isEmpty,
              let url = ChatMeSocialMediaURL.resolve(vm.me.bannerUrl) else { return }
        isDownloadingCurrentBanner = true
        defer { isDownloadingCurrentBanner = false }
        if let data = try? await ChatMeAPIClient.shared.downloadRawData(from: url),
           let uiImg = UIImage(data: data) {
            modalRoute = .cropBanner(id: UUID(), image: uiImg)
        }
        #endif
    }

    private func saveAllChanges() async {
        isSaving = true
        let okProfile = await vm.updateProfile(
            displayName: displayName,
            handle: handle,
            aboutBio: aboutBio,
            moodEmoji: moodEmoji,
            moodText: moodText,
            avatarColor: avatarColor,
            hobbies: hobbies,
            availability: availability,
            joinReason: joinReason,
            favoriteMusic: favoriteMusic,
            favoriteBook: favoriteBook,
            clearFavoriteBook: removedFavoriteBook && favoriteBook == nil
        )
        await vm.updateBentoProfile(
            bannerTheme: bannerTheme,
            websiteUrl: websiteUrl,
            avatarFrame: avatarFrame
        )
        isSaving = false
        if okProfile {
            ChatMeHaptics.success()
            vm.showToast("Profil enregistré avec succès")
            dismiss()
        }
    }
}

// MARK: - En-tête Interactif en Direct (Icône Crayon sur Bannière & sur Avatar)

private struct ProfileInteractiveHeroEditorCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let user: ChatMeUser
    let isDownloadingBanner: Bool
    @Binding var showInlineBannerGradients: Bool
    @Binding var showInlineAvatarFrames: Bool
    @Binding var bannerTheme: String
    @Binding var avatarFrame: String

    let onImportBanner: () -> Void
    let onCropExistingBanner: () -> Void
    let onRemoveBanner: () -> Void
    let onImportAvatar: () -> Void
    let onOpenAvatar3D: () -> Void
    let onOpenNote24h: () -> Void

    private var bannerGradientColors: [Color] {
        switch bannerTheme {
        case "cyber_violet": return [Color(chatMeHex: "#7C4DFF"), Color(chatMeHex: "#EC4899")]
        case "solar_gold": return [Color(chatMeHex: "#F59E0B"), Color(chatMeHex: "#EF4444")]
        case "emerald_mist": return [Color(chatMeHex: "#059669"), Color(chatMeHex: "#00C9B1")]
        default: return [Color(chatMeHex: "#1A66FF"), Color(chatMeHex: "#00C9B1")]
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            ZStack(alignment: .bottomLeading) {
                // Bannière interactive + bouton Crayon en haut à droite
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let bUrl = ChatMeSocialMediaURL.resolve(user.bannerUrl), !user.bannerUrl.isEmpty {
                            AsyncImage(url: bUrl) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    LinearGradient(colors: bannerGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                }
                            }
                        } else {
                            LinearGradient(colors: bannerGradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                        }
                    }
                    .frame(height: 136)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                    Menu {
                        Button(action: onImportBanner) {
                            Label("Choisir une photo…", systemImage: "photo.on.rectangle.angled")
                        }
                        if !user.bannerUrl.isEmpty {
                            Button(action: onCropExistingBanner) {
                                Label("Recadrer la bannière", systemImage: "crop")
                            }
                        }
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                showInlineBannerGradients.toggle()
                                showInlineAvatarFrames = false
                            }
                        } label: {
                            Label("Dégradé de couleur", systemImage: "paintpalette.fill")
                        }
                        if !user.bannerUrl.isEmpty {
                            Divider()
                            Button(role: .destructive, action: onRemoveBanner) {
                                Label("Supprimer la photo de bannière", systemImage: "trash.fill")
                            }
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .fill(.ultraThinMaterial)
                                .frame(width: 36, height: 36)
                                .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
                                .shadow(color: .black.opacity(0.25), radius: 6, y: 3)

                            if isDownloadingBanner {
                                ProgressView().tint(.white).scaleEffect(0.75)
                            } else {
                                Image(systemName: "pencil")
                                    .font(.system(size: 14.5, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(12)
                    }
                }
                .padding(.bottom, 38)

                // Avatar encadré + icône Crayon dédiée + Bulle Note 24h
                HStack(alignment: .bottom, spacing: 12) {
                    ZStack(alignment: .bottomTrailing) {
                        ChatMeFramedAvatarView(user: user, size: 84)
                            .padding(4)
                            .background(Circle().fill(ChatMePalette.cardBackground(for: colorScheme)))

                        Menu {
                            Button(action: onImportAvatar) {
                                Label("Changer et recadrer ma photo…", systemImage: "camera.fill")
                            }
                            Button {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                    showInlineAvatarFrames.toggle()
                                    showInlineBannerGradients = false
                                }
                            } label: {
                                Label("Cadre lumineux autour de l'avatar", systemImage: "sparkles")
                            }
                            Button(action: onOpenAvatar3D) {
                                Label("Studio Avatar 3D", systemImage: "face.smiling.inverse")
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(ChatMePalette.electricBlue)
                                    .frame(width: 30, height: 30)
                                    .overlay(Circle().stroke(ChatMePalette.cardBackground(for: colorScheme), lineWidth: 2.5))
                                Image(systemName: "pencil")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(user.displayName.isEmpty ? "Votre nom" : user.displayName)
                            .font(.system(size: 18.5, weight: .black, design: .rounded))
                            .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            .lineLimit(1)

                        Text("@\(user.handle)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .padding(.bottom, 4)

                    Spacer(minLength: 4)

                    Button(action: onOpenNote24h) {
                        HStack(spacing: 5) {
                            Image(systemName: user.noteMusicTitle.isEmpty ? "thought.bubble.fill" : "music.note")
                                .font(.system(size: 11.5, weight: .bold))
                            Text(user.noteText.isEmpty ? "Note 24h" : user.noteText)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .foregroundStyle(ChatMePalette.aquaMint)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(Capsule().fill(ChatMePalette.aquaMint.opacity(0.15)))
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 6)
                }
                .padding(.horizontal, 14)
            }

            if showInlineBannerGradients {
                BannerGradientQuickPickerRow(selectedTheme: $bannerTheme) {
                    withAnimation(.easeOut(duration: 0.2)) { showInlineBannerGradients = false }
                }
            }

            if showInlineAvatarFrames {
                AvatarFrameQuickPickerRow(selectedFrame: $avatarFrame) {
                    withAnimation(.easeOut(duration: 0.2)) { showInlineAvatarFrames = false }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(ChatMePalette.cardBackground(for: colorScheme))
        )
    }
}

private struct BannerGradientQuickPickerRow: View {
    @Binding var selectedTheme: String
    let onDone: () -> Void

    private let presets: [(id: String, label: String, c1: String, c2: String)] = [
        ("cobalt_aurora", "Cobalt", "#1A66FF", "#00C9B1"),
        ("cyber_violet", "Cyber", "#7C4DFF", "#EC4899"),
        ("solar_gold", "Solaire", "#F59E0B", "#EF4444"),
        ("emerald_mist", "Émeraude", "#059669", "#00C9B1")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Dégradé de bannière")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("OK", action: onDone)
                    .font(.system(size: 12.5, weight: .bold))
            }
            HStack(spacing: 10) {
                ForEach(presets, id: \.id) { p in
                    Button {
                        ChatMeHaptics.light()
                        selectedTheme = p.id
                    } label: {
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(LinearGradient(colors: [Color(chatMeHex: p.c1), Color(chatMeHex: p.c2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(height: 32)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(Color.primary, lineWidth: selectedTheme == p.id ? 2.2 : 0)
                                )
                            Text(p.label)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.04)))
    }
}

private struct AvatarFrameQuickPickerRow: View {
    @Binding var selectedFrame: String
    let onDone: () -> Void

    private let frames: [(id: String, label: String, hex: String)] = [
        ("none", "Classique", "#64748B"),
        ("neon_pulse", "Néon", "#00C9B1"),
        ("solar_crown", "Or", "#F59E0B"),
        ("cyber_violet", "Cosmique", "#7C4DFF"),
        ("emerald_flame", "Émeraude", "#10B981")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Cadre autour de l'avatar")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("OK", action: onDone)
                    .font(.system(size: 12.5, weight: .bold))
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(frames, id: \.id) { f in
                        Button {
                            ChatMeHaptics.light()
                            selectedFrame = f.id
                        } label: {
                            HStack(spacing: 5) {
                                Circle()
                                    .strokeBorder(Color(chatMeHex: f.hex), lineWidth: 2.5)
                                    .frame(width: 14, height: 14)
                                Text(f.label)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(selectedFrame == f.id ? Color(chatMeHex: f.hex).opacity(0.18) : Color.primary.opacity(0.06))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.04)))
    }
}

// MARK: - Onglet 1 : Identité Claire & Intuitive

private struct ProfileIdentityFormCard: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var displayName: String
    @Binding var handle: String
    @Binding var aboutBio: String
    @Binding var moodEmoji: String
    @Binding var moodText: String
    @Binding var avatarColor: String

    private let palette = ["#1A66FF", "#00C4A7", "#7C4DFF", "#FF4D8D", "#FF8A00", "#0EA5E9", "#10B981"]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                fieldLabel("NOM AFFICHÉ")
                TextField("Votre nom ou surnom", text: $displayName)
                    .font(.system(size: 15.5, weight: .semibold))
                    .padding(12)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                fieldLabel("IDENTIFIANT UNIQUE")
                HStack(spacing: 4) {
                    Text("@")
                        .font(.system(size: 15.5, weight: .bold))
                        .foregroundStyle(ChatMePalette.electricBlue)
                    TextField("pseudo", text: $handle)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.system(size: 15.5, weight: .semibold))
                }
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                fieldLabel("BIO")
                TextField("Quelques mots sur vous…", text: $aboutBio, axis: .vertical)
                    .lineLimit(2...4)
                    .font(.system(size: 15))
                    .padding(12)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                fieldLabel("STATUT RAPIDE")
                HStack(spacing: 8) {
                    TextField("⚡", text: $moodEmoji)
                        .multilineTextAlignment(.center)
                        .frame(width: 46)
                        .padding(.vertical, 11)
                        .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                    TextField("En week-end, Dispo, En cours…", text: $moodText)
                        .font(.system(size: 15))
                        .padding(12)
                        .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }

                fieldLabel("COULEUR D'ACCENT PAR DÉFAUT")
                HStack(spacing: 12) {
                    ForEach(palette, id: \.self) { hex in
                        Button {
                            ChatMeHaptics.light()
                            avatarColor = hex
                        } label: {
                            Circle()
                                .fill(Color(chatMeHex: hex))
                                .frame(width: 32, height: 32)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary, lineWidth: avatarColor == hex ? 2.5 : 0)
                                        .padding(-2)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .heavy, design: .rounded))
            .foregroundStyle(.secondary)
    }
}

// MARK: - Onglet 2 : Vitrine Bento Épurée (Livria, Musique, Lien & Passions)

private struct ProfileShowcaseFormCard: View {
    @Environment(\.colorScheme) private var colorScheme

    @Binding var favoriteBook: ChatMeLivriaBook?
    @Binding var removedFavoriteBook: Bool
    @Binding var favoriteMusic: String
    @Binding var websiteUrl: String
    @Binding var hobbies: String
    @Binding var availability: String
    @Binding var joinReason: String
    @Binding var showMoreAboutFields: Bool
    let onPickLivriaBook: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            // Coup de cœur Livria
            VStack(alignment: .leading, spacing: 10) {
                Label("Coup de cœur lecture (Livria)", systemImage: "book.closed.fill")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.violetPulse)

                if let book = favoriteBook, !book.title.isEmpty {
                    HStack(spacing: 12) {
                        if let url = URL(string: book.coverUrl), !book.coverUrl.isEmpty {
                            AsyncImage(url: url) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Color.secondary.opacity(0.15)
                                }
                            }
                            .frame(width: 44, height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title)
                                .font(.system(size: 14.5, weight: .bold))
                            Text(book.author)
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            favoriteBook = nil
                            removedFavoriteBook = true
                        } label: {
                            Image(systemName: "trash.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }

                Button(action: onPickLivriaBook) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                        Text(favoriteBook == nil ? "Choisir un livre dans le catalogue Livria" : "Changer de livre")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .padding(12)
                    .background(ChatMePalette.electricBlue.opacity(0.11), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            // Musique & Lien
            VStack(alignment: .leading, spacing: 12) {
                Label("Musique & Lien de votre Vitrine", systemImage: "square.grid.2x2.fill")
                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    .foregroundStyle(ChatMePalette.aquaMint)

                TextField("🎵 Titre ou artiste du moment", text: $favoriteMusic)
                    .font(.system(size: 15))
                    .padding(12)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                TextField("🔗 Site web, portfolio ou lien (https://…)", text: $websiteUrl)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .font(.system(size: 15))
                    .padding(12)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                DisclosureGroup("Passions & disponibilités (optionnel)", isExpanded: $showMoreAboutFields) {
                    VStack(spacing: 10) {
                        TextField("Passions (sport, photo, musique, voyages…)", text: $hobbies, axis: .vertical)
                            .lineLimit(1...3)
                            .padding(11)
                            .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))

                        TextField("Disponibilités (ex: Soirées & week-ends)", text: $availability)
                            .padding(11)
                            .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))

                        TextField("Ce que vous cherchez sur ChatMe", text: $joinReason, axis: .vertical)
                            .lineLimit(1...2)
                            .padding(11)
                            .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(.top, 8)
                }
                .font(.system(size: 13.5, weight: .semibold))
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }
}

// MARK: - Onglet 3 : Résumé ou Invitation Assistant Cenelis Games Hub

private struct ProfileGamerHubSummaryTabCard: View {
    @Environment(\.colorScheme) private var colorScheme

    let gamer: ChatMeGamerHubProfile?
    let fallbackAvatarUrl: String
    let fallbackName: String
    let onOpenWizardOrEditor: () -> Void

    var body: some View {
        if let g = gamer, g.hasProfile {
            VStack(spacing: 14) {
                AnimatedHolographicGamerCardView(
                    avatarUrl: g.avatarUrl.isEmpty ? fallbackAvatarUrl : g.avatarUrl,
                    displayName: g.displayName.isEmpty ? fallbackName : g.displayName,
                    gamerHandle: g.gamerHandle,
                    titleBadge: g.gamerTitleBadge,
                    motto: g.gamerMotto,
                    playstyle: g.playstyleTag,
                    statusText: g.statusText,
                    auraId: g.auraTheme,
                    cardStyle: g.cardStyle,
                    level: g.level,
                    xp: g.xp,
                    platforms: g.platforms,
                    favoriteGames: g.favoriteGamesDetailed
                )

                Button(action: onOpenWizardOrEditor) {
                    Label("Ouvrir l'Assistant de Personnalisation Gamer", systemImage: "sparkles")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(ChatMePalette.brandGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        } else {
            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color(chatMeHex: "#00F0FF").opacity(0.16))
                        .frame(width: 72, height: 72)
                    Image(systemName: "gamecontroller.fill")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(Color(chatMeHex: "#00F0FF"))
                }
                .padding(.top, 6)

                Text("Créez votre profil Cenelis Games Hub")
                    .font(.system(size: 19, weight: .black, design: .rounded))
                    .multilineTextAlignment(.center)

                Text("Réservez votre pseudo Gamer unique, choisissez vos plateformes et votre style de jeu, et débloquez gratuitement l'accès à LisLife RP (+150 XP).")
                    .font(.system(size: 13.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)

                Button(action: onOpenWizardOrEditor) {
                    Label("Lancer l'assistant de création", systemImage: "sparkles")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            LinearGradient(
                                colors: [Color(chatMeHex: "#00F0FF"), Color(chatMeHex: "#34D399")],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(20)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }
}

// MARK: - 2. Carte Aperçu Temps Réel « Cenelis Games Hub »

public struct CenelisGamerLivePreviewCard: View {
    public let profile: ChatMeGamerHubProfile
    public let fallbackAvatarUrl: String
    public let fallbackName: String

    public init(profile: ChatMeGamerHubProfile, fallbackAvatarUrl: String, fallbackName: String) {
        self.profile = profile
        self.fallbackAvatarUrl = fallbackAvatarUrl
        self.fallbackName = fallbackName
    }

    public var body: some View {
        let accent = Color(chatMeHex: profile.bannerColor.isEmpty ? "#00F0FF" : profile.bannerColor)
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ChatMeAvatarView(
                    name: profile.displayName.isEmpty ? fallbackName : profile.displayName,
                    avatarUrl: profile.avatarUrl.isEmpty ? fallbackAvatarUrl : profile.avatarUrl,
                    colorHex: profile.bannerColor,
                    size: 56,
                    isOnline: profile.isOnlineInGame
                )
                .overlay(Circle().stroke(accent, lineWidth: 2.2))

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile.displayName.isEmpty ? fallbackName : profile.displayName)
                            .font(.system(size: 17, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Niv. \(max(1, profile.level))")
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(accent, in: Capsule())
                    }

                    Text("@\(profile.gamerHandle.isEmpty ? "gamer" : profile.gamerHandle) · \(profile.xp) XP")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(accent)

                    if !profile.gamerMotto.isEmpty {
                        Text("« \(profile.gamerMotto) »")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                Spacer()
            }

            if !profile.bio.isEmpty {
                Text(profile.bio)
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.9))
            }

            HStack(spacing: 6) {
                Label(profile.playstyleTag.isEmpty ? "Polyvalent" : profile.playstyleTag, systemImage: "flame.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(accent.opacity(0.16), in: Capsule())

                if profile.ownsLisLife {
                    Label("LisLife RP", systemImage: "checkmark.seal.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(chatMeHex: "#34D399"))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color(chatMeHex: "#34D399").opacity(0.16), in: Capsule())
                }

                Spacer()

                Text(profile.statusText.isEmpty ? "Prêt à jouer" : profile.statusText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
            }

            if !profile.platforms.isEmpty || !profile.favoriteGames.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(profile.platforms, id: \.self) { plat in
                            Text("🎮 \(plat)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.12), in: Capsule())
                        }
                        ForEach(profile.favoriteGames, id: \.self) { game in
                            Text("⭐ \(game)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.08), in: Capsule())
                        }
                    }
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(chatMeHex: "#081124"), Color(chatMeHex: "#101E3D")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(accent.opacity(0.55), lineWidth: 1.4)
                )
        )
    }
}

// MARK: - 3. Assistant de Création (3 Étapes) & Éditeur Complet « Cenelis Games Hub »

public struct CenelisGamerHubWizardAndEditorSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State private var isWizardMode: Bool = true
    @State private var wizardStep: Int = 0

    @State private var gamerHandle: String = ""
    @State private var displayName: String = ""
    @State private var gamerMotto: String = ""
    @State private var bio: String = ""
    @State private var statusText: String = "Prêt à rejoindre la ville"
    @State private var bannerColor: String = "#00F0FF"
    @State private var playstyleTag: String = "RP & Immersion"
    @State private var selectedPlatforms: Set<String> = ["PC", "iOS"]
    @State private var selectedGenres: Set<String> = ["Roleplay", "Action"]
    @State private var favoriteGamesText: String = "LisLife RP"
    @State private var claimFreeLisLife: Bool = true

    @State private var handleAvailable: Bool? = nil
    @State private var handleCheckMessage: String? = nil
    @State private var isSaving: Bool = false

    private let allPlatforms = ["PC", "iOS", "PS5", "Xbox", "Switch", "Mac"]
    private let allStyles = ["RP & Immersion", "Compétitif", "Co-op Chill", "Stratège", "Créatif", "Speedrun"]
    private let allGenres = ["Roleplay", "Action", "FPS", "RPG", "Course", "Survie", "Indé", "Simulation"]
    private let neonColors: [(hex: String, name: String)] = [
        ("#00F0FF", "Cyan Néon"),
        ("#A855F7", "Cyber Violet"),
        ("#10B981", "Émeraude"),
        ("#F59E0B", "Or Solaire"),
        ("#EC4899", "Magenta"),
        ("#1A66FF", "Cobalt")
    ]

    public init() {}

    private var draftPreview: ChatMeGamerHubProfile {
        let games = favoriteGamesText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return ChatMeGamerHubProfile(
            hasProfile: true,
            gamerHandle: gamerHandle.isEmpty ? vm.me.handle : gamerHandle,
            displayName: displayName.isEmpty ? vm.me.displayName : displayName,
            avatarUrl: vm.me.gamerHub?.avatarUrl ?? vm.me.avatarUrl,
            bannerColor: bannerColor,
            bio: bio,
            statusText: statusText,
            gamerMotto: gamerMotto,
            playstyleTag: playstyleTag,
            platforms: Array(selectedPlatforms).sorted(),
            favoriteGenres: Array(selectedGenres).sorted(),
            favoriteGames: games.isEmpty ? ["LisLife RP"] : games,
            isOnlineInGame: vm.me.gamerHub?.isOnlineInGame ?? false,
            xp: vm.me.gamerHub?.xp ?? 150,
            level: vm.me.gamerHub?.level ?? 1,
            ownsLisLife: (vm.me.gamerHub?.ownsLisLife ?? false) || claimFreeLisLife,
            dlcs: vm.me.gamerHub?.dlcs ?? []
        )
    }

    public var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    CenelisGamerLivePreviewCard(
                        profile: draftPreview,
                        fallbackAvatarUrl: vm.me.avatarUrl,
                        fallbackName: vm.me.displayName
                    )

                    if isWizardMode {
                        wizardStepIndicator
                        wizardStepContent
                    } else {
                        fullEditorContent
                    }
                }
                .padding(16)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
            .navigationTitle(isWizardMode ? "Assistant Cenelis Games Hub" : "Mon profil Gamer Hub")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
                if !isWizardMode {
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            Task { await submitProfile() }
                        } label: {
                            if isSaving { ProgressView() } else { Text("Enregistrer").bold() }
                        }
                        .disabled(isSaving || gamerHandle.trimmingCharacters(in: .whitespaces).count < 3)
                    }
                }
            }
            .onAppear(perform: loadInitialGamerData)
        }
    }

    private var wizardStepIndicator: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { idx in
                Capsule()
                    .fill(idx <= wizardStep ? Color(chatMeHex: bannerColor) : Color.secondary.opacity(0.25))
                    .frame(height: 6)
            }
        }
        .padding(.horizontal, 4)
    }

    @ViewBuilder
    private var wizardStepContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if wizardStep == 0 {
                Text("Étape 1 sur 3 · Choisissez votre identité Gamer")
                    .font(.system(size: 16, weight: .black, design: .rounded))

                gamerIdentityInputs

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { wizardStep = 1 }
                } label: {
                    Text("Continuer")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(ChatMePalette.electricBlue, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(gamerHandle.trimmingCharacters(in: .whitespaces).count < 3 || handleAvailable == false)
            } else if wizardStep == 1 {
                Text("Étape 2 sur 3 · Plateformes, Style & Jeux")
                    .font(.system(size: 16, weight: .black, design: .rounded))

                gamerPlatformsAndGamesInputs

                Toggle("Ajouter gratuitement « LisLife — Accès Ville RP » à ma bibliothèque", isOn: $claimFreeLisLife)
                    .font(.system(size: 13.5, weight: .semibold))
                    .tint(Color(chatMeHex: "#10B981"))

                HStack(spacing: 10) {
                    Button("Retour") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { wizardStep = 0 }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button("Continuer") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { wizardStep = 2 }
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ChatMePalette.electricBlue, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            } else {
                Text("Étape 3 sur 3 · Apparence Néon & Statut")
                    .font(.system(size: 16, weight: .black, design: .rounded))

                gamerAppearanceAndBioInputs

                HStack(spacing: 10) {
                    Button("Retour") {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) { wizardStep = 1 }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    Button {
                        Task { await submitProfile() }
                    } label: {
                        HStack {
                            if isSaving { ProgressView().tint(.black) }
                            Text("Créer mon profil (+150 XP)")
                                .font(.system(size: 15, weight: .black, design: .rounded))
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(
                            LinearGradient(colors: [Color(chatMeHex: "#00F0FF"), Color(chatMeHex: "#34D399")], startPoint: .leading, endPoint: .trailing),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                    }
                    .disabled(isSaving)
                }
            }
        }
        .padding(16)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var fullEditorContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Identité & Devise Gamer")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                gamerIdentityInputs
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            VStack(alignment: .leading, spacing: 12) {
                Text("Plateformes, Style & Jeux favoris")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                gamerPlatformsAndGamesInputs
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))

            VStack(alignment: .leading, spacing: 12) {
                Text("Couleur Néon, Bio & Statut")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                gamerAppearanceAndBioInputs
            }
            .padding(16)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private var gamerIdentityInputs: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("@")
                    .font(.system(size: 15.5, weight: .black, design: .monospaced))
                    .foregroundStyle(Color(chatMeHex: bannerColor))
                TextField("pseudo_gamer", text: $gamerHandle)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .onChange(of: gamerHandle) { _, val in
                        Task {
                            let res = await vm.checkGamerHandleAvailability(val)
                            handleAvailable = res.available
                            handleCheckMessage = res.available ? "Pseudo disponible sur Cenelis Games Hub ✓" : res.error
                        }
                    }
            }
            .padding(12)
            .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            if let msg = handleCheckMessage {
                Text(msg)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(handleAvailable == true ? ChatMePalette.onlineGreen : ChatMePalette.dangerRed)
            }

            TextField("Nom affiché en jeu", text: $displayName)
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            TextField("Devise / Titre court (ex: Pilote nocturne à LisLife)", text: $gamerMotto)
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }

    private var gamerPlatformsAndGamesInputs: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Style de jeu principal")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(allStyles, id: \.self) { st in
                        let sel = (playstyleTag == st)
                        Button {
                            ChatMeHaptics.light()
                            playstyleTag = st
                        } label: {
                            Text(st)
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                .foregroundStyle(sel ? .white : .primary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(sel ? ChatMePalette.electricBlue : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("Plateformes")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(allPlatforms, id: \.self) { pl in
                        let sel = selectedPlatforms.contains(pl)
                        Button {
                            ChatMeHaptics.light()
                            if sel && selectedPlatforms.count > 1 { selectedPlatforms.remove(pl) }
                            else { selectedPlatforms.insert(pl) }
                        } label: {
                            Text("🎮 \(pl)")
                                .font(.system(size: 12.5, weight: .bold))
                                .foregroundStyle(sel ? .white : .primary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(sel ? ChatMePalette.violetPulse : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("Genres appréciés")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(allGenres, id: \.self) { gr in
                        let sel = selectedGenres.contains(gr)
                        Button {
                            ChatMeHaptics.light()
                            if sel && selectedGenres.count > 1 { selectedGenres.remove(gr) }
                            else { selectedGenres.insert(gr) }
                        } label: {
                            Text(gr)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(sel ? .white : .primary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(sel ? ChatMePalette.aquaMint : ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            TextField("Jeux favoris (séparés par une virgule)", text: $favoriteGamesText)
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }

    private var gamerAppearanceAndBioInputs: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(neonColors, id: \.hex) { item in
                        Button {
                            ChatMeHaptics.light()
                            bannerColor = item.hex
                        } label: {
                            HStack(spacing: 6) {
                                Circle().fill(Color(chatMeHex: item.hex)).frame(width: 16, height: 16)
                                Text(item.name)
                                    .font(.system(size: 12, weight: .bold))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().strokeBorder(bannerColor == item.hex ? Color(chatMeHex: item.hex) : Color.secondary.opacity(0.25), lineWidth: 1.8)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            TextField("Statut Gamer (ex: Dispo Vocal, En session LisLife…)", text: $statusText)
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            TextField("Bio Gamer (votre parcours, équipe, objectifs…)", text: $bio, axis: .vertical)
                .lineLimit(2...4)
                .padding(12)
                .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }

    private func loadInitialGamerData() {
        if let g = vm.me.gamerHub, g.hasProfile {
            isWizardMode = false
            gamerHandle = g.gamerHandle
            displayName = g.displayName
            gamerMotto = g.gamerMotto
            bio = g.bio
            statusText = g.statusText.isEmpty ? "Prêt à rejoindre la ville" : g.statusText
            bannerColor = g.bannerColor.isEmpty ? "#00F0FF" : g.bannerColor
            playstyleTag = g.playstyleTag.isEmpty ? "RP & Immersion" : g.playstyleTag
            if !g.platforms.isEmpty { selectedPlatforms = Set(g.platforms) }
            if !g.favoriteGenres.isEmpty { selectedGenres = Set(g.favoriteGenres) }
            if !g.favoriteGames.isEmpty { favoriteGamesText = g.favoriteGames.joined(separator: ", ") }
            claimFreeLisLife = g.ownsLisLife
        } else {
            isWizardMode = true
            wizardStep = 0
            gamerHandle = vm.me.handle
            displayName = vm.me.displayName
            Task {
                let res = await vm.checkGamerHandleAvailability(gamerHandle)
                handleAvailable = res.available
                handleCheckMessage = res.available ? "Pseudo disponible sur Cenelis Games Hub ✓" : res.error
            }
        }
    }

    private func submitProfile() async {
        isSaving = true
        let games = favoriteGamesText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let ok = await vm.upsertGamerHubProfile(
            gamerHandle: gamerHandle,
            displayName: displayName,
            bannerColor: bannerColor,
            bio: bio,
            statusText: statusText,
            gamerMotto: gamerMotto,
            playstyleTag: playstyleTag,
            platforms: Array(selectedPlatforms).sorted(),
            favoriteGenres: Array(selectedGenres).sorted(),
            favoriteGames: games.isEmpty ? ["LisLife RP"] : games,
            claimFreeLisLife: claimFreeLisLife
        )
        isSaving = false
        if ok {
            dismiss()
        }
    }
}

// MARK: - 4. Recadrage Natif Interactif (Bannière 3:1 & Avatar 1:1)

#if canImport(UIKit)
public struct ChatMeNativeImageCropperSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let title: String
    public let sourceImage: UIImage
    public let aspectRatio: CGFloat
    public let isCircularMask: Bool
    public let onCropped: (Data) -> Void

    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    public init(
        title: String,
        sourceImage: UIImage,
        aspectRatio: CGFloat = 3.0,
        isCircularMask: Bool = false,
        onCropped: @escaping (Data) -> Void
    ) {
        self.title = title
        self.sourceImage = sourceImage
        self.aspectRatio = aspectRatio
        self.isCircularMask = isCircularMask
        self.onCropped = onCropped
    }

    public var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let cropWidth = max(220, geo.size.width - 36)
                let cropHeight = max(110, cropWidth / max(0.5, aspectRatio))

                ZStack {
                    Color.black.ignoresSafeArea()

                    Image(uiImage: sourceImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: cropWidth, height: cropHeight)
                        .scaleEffect(scale)
                        .offset(offset)
                        .clipShape(RoundedRectangle(cornerRadius: isCircularMask ? cropWidth / 2 : 18, style: .continuous))
                        .overlay {
                            if isCircularMask {
                                Circle().stroke(Color.white, lineWidth: 2)
                            } else {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color.white, lineWidth: 2)
                            }
                        }
                        .gesture(
                            SimultaneousGesture(
                                MagnificationGesture()
                                    .onChanged { val in
                                        scale = min(4.0, max(1.0, lastScale * val))
                                    }
                                    .onEnded { _ in
                                        lastScale = scale
                                    },
                                DragGesture()
                                    .onChanged { val in
                                        offset = CGSize(
                                            width: lastOffset.width + val.translation.width,
                                            height: lastOffset.height + val.translation.height
                                        )
                                    }
                                    .onEnded { _ in
                                        lastOffset = offset
                                    }
                            )
                        )

                    VStack {
                        Spacer()
                        HStack(spacing: 16) {
                            Image(systemName: "hand.draw.fill")
                            Text("Pincez pour zoomer et glissez pour ajuster le cadrage")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.bottom, 28)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annuler") { dismiss() }
                            .foregroundStyle(.white)
                    }
                    ToolbarItem(placement: .principal) {
                        Button("Réinitialiser") {
                            withAnimation(.spring(duration: 0.25)) {
                                scale = 1.0
                                lastScale = 1.0
                                offset = .zero
                                lastOffset = .zero
                            }
                        }
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Appliquer") {
                            let rendered = renderCroppedJPEG(cropWidth: cropWidth, cropHeight: cropHeight)
                            onCropped(rendered)
                            dismiss()
                        }
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(ChatMePalette.aquaMint)
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
    }

    private func renderCroppedJPEG(cropWidth: CGFloat, cropHeight: CGFloat) -> Data {
        let outWidth: CGFloat = isCircularMask ? 640 : 1200
        let outHeight: CGFloat = outWidth / max(0.5, aspectRatio)
        let ratio = outWidth / max(1, cropWidth)

        let renderer = UIGraphicsImageRenderer(size: CGSize(width: outWidth, height: outHeight))
        let img = renderer.image { _ in
            UIColor.black.setFill()
            UIRectFill(CGRect(x: 0, y: 0, width: outWidth, height: outHeight))

            let imgAspect = sourceImage.size.width / max(1, sourceImage.size.height)
            let boxAspect = outWidth / max(1, outHeight)
            var baseW = outWidth
            var baseH = outHeight
            if imgAspect > boxAspect {
                baseH = outHeight
                baseW = outHeight * imgAspect
            } else {
                baseW = outWidth
                baseH = outWidth / max(0.1, imgAspect)
            }

            let scaledW = baseW * scale
            let scaledH = baseH * scale
            let drawX = (outWidth - scaledW) / 2.0 + (offset.width * ratio)
            let drawY = (outHeight - scaledH) / 2.0 + (offset.height * ratio)
            sourceImage.draw(in: CGRect(x: drawX, y: drawY, width: scaledW, height: scaledH))
        }
        return img.jpegData(compressionQuality: 0.88) ?? Data()
    }
}
#endif

// MARK: - 5. Sélecteur Catalogue Livria & Écran « Voir + » (Outils Sociaux & Communautaires)

public struct ChatMePublicLivriaBookPickerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let onSelectBook: (ChatMeLivriaBook) -> Void
    @State private var query: String = ""
    @State private var books: [ChatMeLivriaBook] = []
    @State private var isLoading: Bool = true

    public init(onSelectBook: @escaping (ChatMeLivriaBook) -> Void) {
        self.onSelectBook = onSelectBook
    }

    public var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    HStack {
                        ProgressView()
                        Text("Chargement du catalogue Livria…")
                            .font(.system(size: 13.5))
                    }
                } else if books.isEmpty {
                    Text("Aucun livre trouvé sur Livria.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(books) { book in
                        Button {
                            onSelectBook(book)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                if let url = URL(string: book.coverUrl), !book.coverUrl.isEmpty {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFill()
                                        } else {
                                            Color.secondary.opacity(0.15)
                                        }
                                    }
                                    .frame(width: 44, height: 64)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(book.title)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.primary)
                                    Text(book.author)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Catalogue Livria")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Titre ou auteur…")
            .onChange(of: query) { _, val in
                Task {
                    isLoading = true
                    books = await vm.searchLivriaBooks(query: val)
                    isLoading = false
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
            .task {
                books = await vm.searchLivriaBooks(query: "")
                isLoading = false
            }
        }
    }
}

public struct ChatMeSocialMoreToolsView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        List {
            Section("Cercles, Stories & Création") {
                NavigationLink {
                    ChatMeCloseFriendsSheet()
                        .environmentObject(vm)
                } label: {
                    Label("Cercle « Amis proches » 🟢", systemImage: "person.2.circle.fill")
                }

                NavigationLink {
                    ChatMeStoryQuestionsInboxSheet()
                        .environmentObject(vm)
                } label: {
                    Label("Boîte à questions Story reçues ❓", systemImage: "questionmark.bubble.fill")
                }

                NavigationLink {
                    ChatMeAvatar3DStudioSheet()
                        .environmentObject(vm)
                } label: {
                    Label("Studio Avatar 3D Expressif", systemImage: "face.smiling.inverse")
                }
            }

            Section("Profil & Gaming") {
                NavigationLink {
                    ChatMeUnifiedProfileCustomizerView()
                        .environmentObject(vm)
                } label: {
                    Label("Personnaliser mon profil & ma Vitrine", systemImage: "paintbrush.pointed.fill")
                }

                NavigationLink {
                    CenelisGamerHubWizardAndEditorSheet()
                        .environmentObject(vm)
                } label: {
                    Label(
                        vm.me.gamerHub?.hasProfile == true
                            ? "Personnaliser mon profil Cenelis Games Hub"
                            : "Créer mon profil Cenelis Games Hub",
                        systemImage: "gamecontroller.fill"
                    )
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
        .navigationTitle("Plus d'outils sociaux")
        .navigationBarTitleDisplayMode(.inline)
    }
}
