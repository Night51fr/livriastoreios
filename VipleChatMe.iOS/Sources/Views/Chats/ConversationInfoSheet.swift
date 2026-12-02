import SwiftUI
import PhotosUI

// MARK: - Fiche Infos Discussion, Cenelis MailRTE, Fond d'Écran, Thèmes & Groupe (`ConversationInfoSheet.swift` • Swift 6)

public struct ConversationInfoSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversation: ChatMeConversation
    @State private var selectedThemeId: String = "viple_cobalt"
    @State private var disappearingSeconds: Int = 0
    @State private var mailRteEnabled: Bool = false
    @State private var privateRteEnabled: Bool = false
    @State private var pickedWallpaperItem: PhotosPickerItem? = nil
    @State private var isUploadingWallpaper: Bool = false

    public init(conversation: ChatMeConversation) {
        self.conversation = conversation
    }

    private var currentConv: ChatMeConversation {
        vm.conversations.first(where: { $0.id == conversation.id }) ?? conversation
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

                        Text(currentConv.title)
                            .font(.system(size: 22, weight: .black, design: .rounded))

                        if let peer = currentConv.peer {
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

                        if let peer = currentConv.peer {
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
                                            .foregroundStyle(ChatMePalette.electricBlue)
                                            .frame(width: 44, height: 44)
                                            .background(Circle().fill(ChatMePalette.electricBlue.opacity(0.14)))
                                        Text("Profil")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(.primary)
                                    }
                                }
                                .buttonStyle(.plain)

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

                Section("Fond d'écran de la discussion") {
                    if !currentConv.wallpaperUrl.isEmpty,
                       let wpURL = ChatMeAPIClient.shared.resolveMediaURL(currentConv.wallpaperUrl) {
                        HStack(spacing: 14) {
                            AsyncImage(url: wpURL) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Color.secondary.opacity(0.2)
                                }
                            }
                            .frame(width: 62, height: 92)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                            )

                            VStack(alignment: .leading, spacing: 6) {
                                Text("Photo d'arrière-plan active")
                                    .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                Text("Visible uniquement par vous dans cette discussion.")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(.vertical, 4)
                    }

                    PhotosPicker(selection: $pickedWallpaperItem, matching: .images) {
                        HStack(spacing: 10) {
                            if isUploadingWallpaper {
                                ProgressView()
                            } else {
                                Image(systemName: "photo.on.rectangle.angled")
                                    .foregroundStyle(ChatMePalette.electricBlue)
                            }
                            Text(currentConv.wallpaperUrl.isEmpty ? "Choisir une photo d'arrière-plan" : "Changer la photo d'arrière-plan")
                                .font(.system(size: 15, weight: .semibold))
                        }
                    }
                    .disabled(isUploadingWallpaper)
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

                    if !currentConv.wallpaperUrl.isEmpty {
                        Button(role: .destructive) {
                            Task { await vm.clearConversationWallpaper(for: currentConv) }
                        } label: {
                            Label("Retirer le fond d'écran", systemImage: "trash")
                        }
                    }
                }

                Section("Couleurs de la discussion") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 95), spacing: 12)], spacing: 12) {
                        ForEach(vm.themes) { theme in
                            Button {
                                selectedThemeId = theme.id
                                ChatMeHaptics.light()
                                Task {
                                    await vm.updateConversationSettings(
                                        conversationId: currentConv.id,
                                        themeId: theme.id
                                    )
                                }
                            } label: {
                                VStack(spacing: 6) {
                                    Circle()
                                        .fill(theme.bubbleGradient)
                                        .frame(width: 44, height: 44)
                                        .overlay(
                                            Image(systemName: theme.icon)
                                                .foregroundStyle(.white)
                                                .font(.system(size: 18, weight: .bold))
                                        )
                                        .overlay(
                                            Circle()
                                                .stroke(Color.primary, lineWidth: currentConv.themeId == theme.id ? 2.5 : 0)
                                        )
                                    Text(theme.name)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                                .padding(.vertical, 6)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Section("Messages éphémères") {
                    Picker("Disparition automatique", selection: $disappearingSeconds) {
                        Text("Désactivés").tag(0)
                        Text("24 heures").tag(86_400)
                        Text("7 jours").tag(604_800)
                    }
                    .onChange(of: disappearingSeconds) { _, val in
                        guard val != currentConv.disappearingSeconds else { return }
                        Task {
                            await vm.updateConversationSettings(
                                conversationId: currentConv.id,
                                disappearingSeconds: val
                            )
                        }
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
                selectedThemeId = currentConv.themeId
                disappearingSeconds = currentConv.disappearingSeconds
                mailRteEnabled = currentConv.mailRteEnabled
                privateRteEnabled = currentConv.privateRteEnabled
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }

    private func quickHeaderCircle(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(ChatMePalette.electricBlue.opacity(0.14)))
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
        .buttonStyle(.plain)
    }
}
