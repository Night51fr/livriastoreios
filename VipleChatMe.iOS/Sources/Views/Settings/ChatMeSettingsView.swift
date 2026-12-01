import SwiftUI
import PhotosUI

// MARK: - Onglet 5 : Profil, Messages Importants, Confidentialité & Appareils Viple Live ID (`ChatMeSettingsView.swift` • Swift 6)

public struct ChatMeSettingsView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme

    @State private var selectedAvatarItem: PhotosPickerItem? = nil
    @State private var showingEditProfile: Bool = false
    @State private var showingSignOutConfirm: Bool = false
    @State private var readReceipts: Bool = true
    @State private var onlineVisible: Bool = true

    public init() {}

    public var body: some View {
        NavigationStack {
            ZStack {
                ChatMePalette.screenBackground(for: colorScheme)
                    .ignoresSafeArea()

                List {
                    Section {
                        profileHeaderCard
                    }

                    Section("Contenus & Organisation") {
                        NavigationLink {
                            StarredMessagesListView()
                                .environmentObject(vm)
                        } label: {
                            Label("Messages importants", systemImage: "star.fill")
                        }

                        Button {
                            vm.activeChatFilter = .archived
                            vm.selectedTab = .chats
                        } label: {
                            Label("Discussions archivées (\(vm.conversations.filter(\.isArchived).count))", systemImage: "archivebox.fill")
                                .foregroundStyle(.primary)
                        }
                    }

                    Section("Confidentialité (WhatsApp & Messenger)") {
                        Toggle(isOn: $readReceipts) {
                            Label("Confirmations de lecture (✓✓)", systemImage: "checkmark.circle.fill")
                        }
                        .onChange(of: readReceipts) { _, val in
                            Task { _ = await vm.updateProfile(readReceiptsEnabled: val) }
                        }

                        Toggle(isOn: $onlineVisible) {
                            Label("Afficher mon statut En ligne", systemImage: "circle.fill")
                        }
                        .onChange(of: onlineVisible) { _, val in
                            Task { _ = await vm.updateProfile(onlineVisible: val) }
                        }
                    }

                    Section("Compte Viple Live ID & Sécurité") {
                        HStack {
                            Label("Identifiant Viple", systemImage: "person.badge.shield.checkmark.fill")
                            Spacer()
                            Text(vm.me.vipleMail)
                                .font(.system(size: 13.5))
                                .foregroundStyle(.secondary)
                        }

                        if !vm.me.cid.isEmpty {
                            HStack {
                                Label("CID Viple Network", systemImage: "number.square.fill")
                                Spacer()
                                Text(vm.me.cid)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        NavigationLink {
                            ConnectedDevicesManagerView()
                                .environmentObject(vm)
                        } label: {
                            Label("Appareils connectés", systemImage: "iphone.gen3")
                        }
                    }

                    Section {
                        Button(role: .destructive) {
                            showingSignOutConfirm = true
                        } label: {
                            HStack {
                                Spacer()
                                Label("Se déconnecter de Viple ChatMe", systemImage: "rectangle.portrait.and.arrow.right")
                                    .font(.system(size: 15, weight: .bold))
                                Spacer()
                            }
                        }
                    } footer: {
                        Text("Viple ChatMe pour iOS · v2026.11.1 · chatme.viplenetwork.com")
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.top, 8)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Réglages")
            .onAppear {
                readReceipts = vm.me.readReceiptsEnabled
                onlineVisible = vm.me.onlineVisible
            }
            .onChange(of: selectedAvatarItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        await vm.uploadNewAvatar(imageData: data)
                    }
                    selectedAvatarItem = nil
                }
            }
            .sheet(isPresented: $showingEditProfile) {
                EditProfileSheet()
                    .environmentObject(vm)
            }
            .alert("Se déconnecter ?", isPresented: $showingSignOutConfirm) {
                Button("Annuler", role: .cancel) {}
                Button("Se déconnecter", role: .destructive) {
                    Task { await vm.signOut() }
                }
            } message: {
                Text("Votre session Viple ChatMe sera fermée sur cet iPhone.")
            }
        }
    }

    private var profileHeaderCard: some View {
        HStack(spacing: 14) {
            PhotosPicker(selection: $selectedAvatarItem, matching: .images) {
                ZStack(alignment: .bottomTrailing) {
                    ChatMeAvatarView(
                        name: vm.me.displayName,
                        avatarUrl: vm.me.avatarUrl,
                        colorHex: vm.me.avatarColor,
                        size: 66,
                        isOnline: true
                    )
                    Image(systemName: "camera.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(ChatMePalette.electricBlue)
                        .background(Circle().fill(Color.white))
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(vm.me.displayName)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                Text("@\(vm.me.handle)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(ChatMePalette.electricBlue)
                Text(vm.me.aboutBio)
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Button {
                showingEditProfile = true
            } label: {
                Image(systemName: "pencil.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(ChatMePalette.electricBlue)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 6)
    }
}

private struct EditProfileSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String = ""
    @State private var handle: String = ""
    @State private var aboutBio: String = ""
    @State private var moodEmoji: String = "⚡"
    @State private var avatarColor: String = "#1A66FF"

    private let palette = ["#1A66FF", "#00C4A7", "#7C4DFF", "#FF4D8D", "#FF8A00", "#0EA5E9", "#10B981"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Identité publique Viple ChatMe") {
                    TextField("Nom affiché", text: $displayName)
                    HStack {
                        Text("@").foregroundStyle(.secondary)
                        TextField("pseudo", text: $handle)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)
                    }
                    TextField("Actu / Bio", text: $aboutBio)
                }

                Section("Couleur d'avatar par défaut") {
                    HStack(spacing: 12) {
                        ForEach(palette, id: \.self) { hex in
                            Button {
                                avatarColor = hex
                            } label: {
                                Circle()
                                    .fill(Color(chatMeHex: hex))
                                    .frame(width: 32, height: 32)
                                    .overlay(Circle().stroke(Color.primary, lineWidth: avatarColor == hex ? 2.5 : 0))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .navigationTitle("Modifier le profil")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                displayName = vm.me.displayName
                handle = vm.me.handle
                aboutBio = vm.me.aboutBio
                moodEmoji = vm.me.moodEmoji
                avatarColor = vm.me.avatarColor
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        Task {
                            let ok = await vm.updateProfile(
                                displayName: displayName,
                                handle: handle,
                                aboutBio: aboutBio,
                                moodEmoji: moodEmoji,
                                avatarColor: avatarColor
                            )
                            if ok { dismiss() }
                        }
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}

private struct StarredMessagesListView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    var body: some View {
        List {
            if vm.starredMessages.isEmpty {
                Text("Aucun message marqué d'une étoile.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(vm.starredMessages) { msg in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack {
                            Text(msg.senderName)
                                .font(.system(size: 13.5, weight: .bold))
                            Spacer()
                            Text(ChatMeDateFormatter.shortRelativeTime(from: msg.createdAtUtc))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text(msg.body.isEmpty ? "Média important" : msg.body)
                            .font(.system(size: 15))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle("Messages importants")
        .task {
            await vm.loadStarredMessages()
        }
    }
}

private struct ConnectedDevicesManagerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    var body: some View {
        List {
            ForEach(vm.connectedDevices) { dev in
                HStack(spacing: 12) {
                    Image(systemName: "iphone")
                        .font(.system(size: 24))
                        .foregroundStyle(ChatMePalette.electricBlue)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(dev.deviceName)
                                .font(.system(size: 15, weight: .bold))
                            if dev.isCurrentDevice {
                                Text("Cet iPhone")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(ChatMePalette.onlineGreen.opacity(0.2)))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                            }
                        }
                        Text("\(dev.osVersion) · v\(dev.appVersion)")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if !dev.isCurrentDevice {
                        Button("Déconnecter", role: .destructive) {
                            Task { await vm.revokeDevice(dev.deviceId) }
                        }
                        .font(.system(size: 12.5, weight: .bold))
                    }
                }
            }
        }
        .navigationTitle("Appareils connectés")
        .task {
            await vm.loadConnectedDevices()
        }
    }
}
