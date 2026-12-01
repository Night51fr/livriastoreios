import SwiftUI

// MARK: - Fiche Infos Discussion, Thèmes Dégradés & Gestion Groupe (`ConversationInfoSheet.swift` • Swift 6)

public struct ConversationInfoSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public let conversation: ChatMeConversation
    @State private var selectedThemeId: String = "viple_cobalt"
    @State private var disappearingSeconds: Int = 0

    public init(conversation: ChatMeConversation) {
        self.conversation = conversation
    }

    private var currentConv: ChatMeConversation {
        vm.conversations.first(where: { $0.id == conversation.id }) ?? conversation
    }

    private var sharedPhotos: [ChatMeMessage] {
        (vm.messagesByConversation[conversation.id] ?? []).filter {
            ($0.kind == "image" || $0.kind == "gif") && !$0.deletedForEveryone && !$0.mediaUrl.isEmpty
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

                Section("Thème de la discussion (Messenger)") {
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

                Section("Confidentialité & Messages éphémères") {
                    Picker("Messages éphémères", selection: $disappearingSeconds) {
                        Text("Désactivés").tag(0)
                        Text("24 heures").tag(86_400)
                        Text("7 jours").tag(604_800)
                    }
                    .onChange(of: disappearingSeconds) { _, val in
                        Task {
                            await vm.updateConversationSettings(
                                conversationId: currentConv.id,
                                disappearingSeconds: val
                            )
                        }
                    }
                }

                if !sharedPhotos.isEmpty {
                    Section("Photos & Médias partagés (\(sharedPhotos.count))") {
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
                    Section("Membres du groupe (\(currentConv.members.count))") {
                        ForEach(currentConv.members) { member in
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
                                    Text("Admin")
                                        .font(.system(size: 11, weight: .bold))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }

                        Button(role: .destructive) {
                            Task {
                                await vm.leaveGroup(conversationId: currentConv.id)
                                dismiss()
                            }
                        } label: {
                            Label("Quitter ce groupe", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                    }
                }
            }
            .navigationTitle("Infos")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                selectedThemeId = currentConv.themeId
                disappearingSeconds = currentConv.disappearingSeconds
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
