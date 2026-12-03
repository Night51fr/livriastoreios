import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - 1. Défi Quotidien « Instant Live » (BeReal Double Caméra & Floutage jusqu'à publication)

public struct ChatMeInstantLiveSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingComposer: Bool = false

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            instantBannerCard

            if vm.instantLiveState.items.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "camera.on.rectangle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(ChatMePalette.brandGradient)
                    Text("Aucun Instant Live publié aujourd'hui")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("Soyez le premier à capturer l'instant présent (caméra arrière + selfie en incrustation) pour lancer le défi du jour !")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(22)
                .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                ForEach(vm.instantLiveState.items) { item in
                    ChatMeInstantLiveCardView(
                        item: item,
                        onUnlockTap: { showingComposer = true },
                        onReact: { emoji in
                            Task { await vm.reactInstantLive(instantId: item.id, emoji: emoji) }
                        }
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .task {
            await vm.reloadInstantLive()
        }
        .sheet(isPresented: $showingComposer) {
            ChatMeInstantLiveComposerSheet()
                .environmentObject(vm)
        }
    }

    private var instantBannerCard: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(ChatMePalette.brandGradient)
                    .frame(width: 46, height: 46)
                Image(systemName: "timer")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("Défi Instant Live du jour ⚠️")
                    .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                Text(vm.instantLiveState.hasPostedToday
                     ? "Vous avez publié votre Instant ! Tous ceux de vos amis sont déverrouillés."
                     : "Publiez votre photo double caméra pour déflouter les Instants de vos amis.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                showingComposer = true
            } label: {
                Text(vm.instantLiveState.hasPostedToday ? "Refaire" : "Capturer")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(ChatMePalette.electricBlue, in: Capsule())
            }
        }
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ChatMeInstantLiveCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    let item: ChatMeInstantLiveItem
    let onUnlockTap: () -> Void
    let onReact: (String) -> Void
    @State private var swappedPiP: Bool = false

    private var mainURL: URL? {
        ChatMeSocialMediaURL.resolve(swappedPiP && !item.frontMediaUrl.isEmpty ? item.frontMediaUrl : item.backMediaUrl)
    }

    private var pipURL: URL? {
        ChatMeSocialMediaURL.resolve(swappedPiP ? item.backMediaUrl : item.frontMediaUrl)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ChatMeAvatarView(
                    name: item.author?.displayName ?? "Ami",
                    avatarUrl: item.author?.avatarUrl ?? "",
                    colorHex: item.author?.avatarColor ?? "#1A66FF",
                    size: 38
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.author?.displayName ?? "Ami")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    HStack(spacing: 5) {
                        if !item.cityLabel.isEmpty {
                            Text("📍 \(item.cityLabel)")
                        }
                        Text(item.lateMinutes <= 2 ? "⚡ À l'heure" : "⏱️ \(item.lateMinutes) min en retard")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                }
                Spacer()
            }

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(chatMeHex: "#0B1933"))
                    .frame(height: 330)

                if item.isLockedUntilPost {
                    VStack(spacing: 12) {
                        Image(systemName: "eye.slash.circle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.white)
                        Text("Instant verrouillé")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Publiez votre Instant Live du jour pour révéler celui de \(item.author?.displayName ?? "votre ami").")
                            .font(.system(size: 12.5))
                            .foregroundStyle(.white.opacity(0.8))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                        Button("Publier mon Instant", action: onUnlockTap)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Color.white, in: Capsule())
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    if let url = mainURL {
                        AsyncImage(url: url) { phase in
                            if case .success(let img) = phase {
                                img.resizable().scaledToFill()
                            } else {
                                Color(chatMeHex: "#10203D")
                            }
                        }
                        .frame(height: 330)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    if !item.frontMediaUrl.isEmpty, let pip = pipURL {
                        Button {
                            withAnimation(.spring(duration: 0.25)) { swappedPiP.toggle() }
                        } label: {
                            AsyncImage(url: pip) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Color.black
                                }
                            }
                            .frame(width: 96, height: 128)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(.white, lineWidth: 2.2)
                            )
                            .shadow(radius: 6)
                        }
                        .buttonStyle(.plain)
                        .padding(12)
                    }
                }
            }

            if !item.caption.isEmpty && !item.isLockedUntilPost {
                Text(item.caption)
                    .font(.system(size: 14))
            }

            if !item.isLockedUntilPost {
                HStack(spacing: 8) {
                    ForEach(["🔥", "😍", "😂", "⚡", "👏"], id: \.self) { em in
                        Button {
                            onReact(em)
                        } label: {
                            Text(em)
                                .font(.system(size: 17))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(ChatMePalette.subtleFill(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    if !item.reactions.isEmpty {
                        Text("\(item.reactions.map(\.emoji).joined()) \(item.reactions.count)")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

public struct ChatMeInstantLiveComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var backPicker: PhotosPickerItem? = nil
    @State private var frontPicker: PhotosPickerItem? = nil
    @State private var backData: Data? = nil
    @State private var frontData: Data? = nil
    @State private var caption: String = ""
    @State private var cityLabel: String = ""
    @State private var isSending: Bool = false

    public var body: some View {
        NavigationStack {
            Form {
                Section("Photo principale (Scène devant vous)") {
                    PhotosPicker(selection: $backPicker, matching: .images) {
                        Label(backData == nil ? "Choisir / Prendre la vue arrière" : "Vue arrière prête ✓", systemImage: "camera.fill")
                    }
                    .onChange(of: backPicker) { _, item in
                        Task {
                            if let d = try? await item?.loadTransferable(type: Data.self) { backData = d }
                        }
                    }
                }

                Section("Incrustation Selfie (Optionnel)") {
                    PhotosPicker(selection: $frontPicker, matching: .images) {
                        Label(frontData == nil ? "Ajouter votre selfie en médaillon PiP" : "Selfie PiP prêt ✓", systemImage: "person.crop.square.fill")
                    }
                    .onChange(of: frontPicker) { _, item in
                        Task {
                            if let d = try? await item?.loadTransferable(type: Data.self) { frontData = d }
                        }
                    }
                }

                Section("Détails de l'instant") {
                    TextField("Que faites-vous en ce moment ?", text: $caption)
                    TextField("Ville / quartier (optionnel)", text: $cityLabel)
                }
            }
            .navigationTitle("Capturer l'Instant Live")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        guard let backData else { return }
                        isSending = true
                        Task {
                            let ok = await vm.publishInstantLive(
                                backImageData: backData,
                                frontImageData: frontData,
                                caption: caption,
                                cityLabel: cityLabel
                            )
                            isSending = false
                            if ok { dismiss() }
                        }
                    } label: {
                        if isSending { ProgressView() } else { Text("Publier").bold() }
                    }
                    .disabled(backData == nil || isSending)
                }
            }
        }
    }
}

// MARK: - 2. Lives Audio & Vidéo Publics (« ChatMe Live / Spaces »)

private enum LiveSpacesModal: Identifiable {
    case create
    case stage(ChatMeLiveRoom)

    var id: String {
        switch self {
        case .create: return "create_live"
        case .stage(let r): return "stage_\(r.id)"
        }
    }
}

public struct ChatMeLiveSpacesSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var modal: LiveSpacesModal? = nil

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Salons Live & Spaces en direct")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                    Text("Salons audio façon Spaces ou Lives vidéo interactifs propulsés par Viple Visio.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    modal = .create
                } label: {
                    Label("Go Live", systemImage: "dot.radiowaves.left.and.right")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(Color(chatMeHex: "#EF4444"), in: Capsule())
                }
            }
            .padding(14)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            if vm.liveRooms.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "waveform.badge.mic")
                        .font(.system(size: 36))
                        .foregroundStyle(ChatMePalette.violetPulse)
                    Text("Aucun Live actif en ce moment")
                        .font(.system(size: 15.5, weight: .bold))
                    Text("Lancez un Space audio ou un Live vidéo pour discuter en direct avec vos abonnés !")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(22)
                .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                ForEach(vm.liveRooms) { room in
                    Button {
                        Task {
                            let joined = await vm.interactLiveRoom(roomId: room.id, action: "join") ?? room
                            modal = .stage(joined)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            ChatMeAvatarView(
                                name: room.host?.displayName ?? "Hôte",
                                avatarUrl: room.host?.avatarUrl ?? "",
                                colorHex: room.host?.avatarColor ?? "#7C4DFF",
                                size: 48,
                                isOnline: true
                            )
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text("EN DIRECT")
                                        .font(.system(size: 10, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color(chatMeHex: "#EF4444"), in: Capsule())
                                    Text(room.topicTag)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(ChatMePalette.aquaMint)
                                }
                                Text(room.title)
                                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                Text("\(room.viewerCount) spectateur(s) · \(room.mode == "video" ? "Vidéo Live" : "Space Audio")")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right.circle.fill")
                                .font(.system(size: 24))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        .padding(14)
                        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 14)
        .task { await vm.reloadLiveRooms() }
        .sheet(item: $modal) { route in
            switch route {
            case .create:
                ChatMeStartLiveSheet { created in
                    if let created { modal = .stage(created) }
                }
                .environmentObject(vm)
            case .stage(let rm):
                ChatMeLiveStageSheet(initialRoom: rm)
                    .environmentObject(vm)
            }
        }
    }
}

private struct ChatMeStartLiveSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    let onStarted: (ChatMeLiveRoom?) -> Void

    @State private var title: String = ""
    @State private var topic: String = "Discussion libre"
    @State private var mode: String = "audio"

    var body: some View {
        NavigationStack {
            Form {
                Section("Titre & Thème du Live") {
                    TextField("Titre (ex: Débat Tech & Lecture du soir)", text: $title)
                    TextField("Catégorie (ex: Gaming, Musique, Q&A)", text: $topic)
                }
                Section("Format de diffusion") {
                    Picker("Mode", selection: $mode) {
                        Text("🎙️ Space Audio").tag("audio")
                        Text("📹 Live Vidéo").tag("video")
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("Démarrer un Live")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lancer") {
                        Task {
                            let created = await vm.startLiveRoom(title: title, topicTag: topic, mode: mode)
                            dismiss()
                            onStarted(created)
                        }
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium])
    }
}

public struct ChatMeLiveStageSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let initialRoom: ChatMeLiveRoom
    @State private var chatDraft: String = ""

    private var room: ChatMeLiveRoom {
        vm.liveRooms.first(where: { $0.id == initialRoom.id }) ?? initialRoom
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                // Scène des intervenants (Speakers)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("SUR SCÈNE (\(room.speakers.count))")
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Label("\(room.viewerCount) en écoute", systemImage: "person.2.wave.2.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(ChatMePalette.onlineGreen)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 76))], spacing: 12) {
                        ForEach(room.speakers) { sp in
                            VStack(spacing: 5) {
                                ChatMeAvatarView(name: sp.displayName, avatarUrl: sp.avatarUrl, colorHex: sp.avatarColor, size: 54, isOnline: true)
                                Text(sp.displayName)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .lineLimit(1)
                                Text(sp.id == room.host?.id ? "Hôte 🎙️" : "Intervenant")
                                    .font(.system(size: 10))
                                    .foregroundStyle(ChatMePalette.aquaMint)
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 14)

                // Mains levées (pour l'hôte)
                if room.isHost && !room.raisedHands.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(room.raisedHands) { rh in
                                Button {
                                    Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "approve_speaker", targetUserId: rh.id) }
                                } label: {
                                    Label("Faire monter \(rh.displayName) ✋", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(ChatMePalette.electricBlue.opacity(0.15), in: Capsule())
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }

                // Chat défilant & cadeaux virtuels
                List(room.messages) { m in
                    HStack(spacing: 8) {
                        if !m.giftEmoji.isEmpty {
                            Text(m.giftEmoji).font(.system(size: 20))
                        }
                        Text(m.sender?.displayName ?? "Membre")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Text(m.body.isEmpty ? "a envoyé un cadeau !" : m.body)
                            .font(.system(size: 13.5))
                    }
                }
                .listStyle(.plain)

                // Barre de cadeaux emojis + Lever la main + Message
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        ForEach(["🔥", "💎", "🚀", "👑", "🎉"], id: \.self) { gift in
                            Button {
                                Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "chat", giftEmoji: gift) }
                            } label: {
                                Text(gift)
                                    .font(.system(size: 19))
                                    .frame(width: 38, height: 34)
                                    .background(Color.secondary.opacity(0.12), in: Capsule())
                            }
                        }
                        Spacer()
                        if !room.isHost {
                            Button {
                                Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "raise_hand") }
                            } label: {
                                Label("Lever la main ✋", systemImage: "hand.raised.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(ChatMePalette.violetPulse.opacity(0.18), in: Capsule())
                            }
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("Réagir en direct…", text: $chatDraft)
                            .textFieldStyle(.roundedBorder)
                        Button {
                            let msg = chatDraft
                            chatDraft = ""
                            Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "chat", messageBody: msg) }
                        } label: {
                            Image(systemName: "paperplane.circle.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(ChatMePalette.electricBlue)
                        }
                        .disabled(chatDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
            }
            .navigationTitle(room.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Quitter") {
                        Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "leave") }
                        dismiss()
                    }
                }
                if room.isHost {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Terminer", role: .destructive) {
                            Task { _ = await vm.interactLiveRoom(roomId: room.id, action: "end") }
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 3. Albums & Stories Collaboratives (« Photodump ») & Boîte à Questions Story

public struct ChatMePhotodumpSectionView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var showingCreator: Bool = false
    @State private var activeAlbum: ChatMeCollabAlbum? = nil

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Albums collaboratifs « Photodump »")
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                    Text("Créez un album partagé pour une soirée, un voyage ou un événement avec vos amis.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    showingCreator = true
                } label: {
                    Label("Créer", systemImage: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 8)
                        .background(ChatMePalette.brandGradient, in: Capsule())
                }
            }
            .padding(14)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            ForEach(vm.collabAlbums) { album in
                Button {
                    activeAlbum = album
                } label: {
                    HStack(spacing: 12) {
                        Text(album.coverEmoji)
                            .font(.system(size: 28))
                            .frame(width: 52, height: 52)
                            .background(ChatMePalette.subtleFill(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(album.title)
                                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                                .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                            Text("\(album.items.count) photo(s) · \(album.memberIds.count) contributeur(s)")
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .task { await vm.reloadCollabAlbums() }
        .sheet(isPresented: $showingCreator) {
            ChatMeCreateCollabAlbumSheet()
                .environmentObject(vm)
        }
        .sheet(item: $activeAlbum) { alb in
            ChatMeCollabAlbumDetailSheet(initialAlbum: alb)
                .environmentObject(vm)
        }
    }
}

private struct ChatMeCreateCollabAlbumSheet: View {
    @EnvironmentObject var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var title: String = ""
    @State private var description: String = ""
    @State private var emoji: String = "📸"
    @State private var selectedMembers: Set<Int> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Infos de l'album") {
                    TextField("Titre (ex: Week-end à Lyon)", text: $title)
                    TextField("Description", text: $description)
                    Picker("Icône", selection: $emoji) {
                        ForEach(["📸", "🎉", "🏖️", "🎮", "🍕", "🏔️"], id: \.self) { e in
                            Text(e).tag(e)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Amis contributeurs") {
                    ForEach(vm.contacts) { c in
                        Button {
                            if selectedMembers.contains(c.id) { selectedMembers.remove(c.id) }
                            else { selectedMembers.insert(c.id) }
                        } label: {
                            HStack {
                                Text(c.displayName)
                                Spacer()
                                if selectedMembers.contains(c.id) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Nouveau Photodump")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Créer") {
                        Task {
                            await vm.createCollabAlbum(title: title, description: description, coverEmoji: emoji, memberIds: Array(selectedMembers))
                            dismiss()
                        }
                    }
                    .bold()
                }
            }
        }
    }
}

public struct ChatMeCollabAlbumDetailSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    public let initialAlbum: ChatMeCollabAlbum

    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var caption: String = ""

    private var album: ChatMeCollabAlbum {
        vm.collabAlbums.first(where: { $0.id == initialAlbum.id }) ?? initialAlbum
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        TextField("Légende de votre photo…", text: $caption)
                            .textFieldStyle(.roundedBorder)
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Label("Ajouter", systemImage: "photo.badge.plus")
                                .font(.system(size: 13.5, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(ChatMePalette.electricBlue, in: Capsule())
                        }
                        .onChange(of: pickerItem) { _, it in
                            Task {
                                if let d = try? await it?.loadTransferable(type: Data.self) {
                                    let cap = caption
                                    caption = ""
                                    await vm.addPhotoToCollabAlbum(albumId: album.id, imageData: d, caption: cap)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(album.items) { item in
                            VStack(alignment: .leading, spacing: 5) {
                                if let url = ChatMeSocialMediaURL.resolve(item.mediaUrl) {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let img) = phase {
                                            img.resizable().scaledToFill()
                                        } else {
                                            Color.secondary.opacity(0.15)
                                        }
                                    }
                                    .frame(height: 165)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                Text(item.uploader?.displayName ?? "Ami")
                                    .font(.system(size: 12, weight: .bold))
                                if !item.caption.isEmpty {
                                    Text(item.caption)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .padding(.vertical, 12)
            }
            .navigationTitle("\(album.coverEmoji) \(album.title)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
        }
    }
}

public struct ChatMeStoryQuestionsInboxSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var answersById: [Int: String] = [:]

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                if vm.storyQuestionsInbox.isEmpty {
                    Text("Aucune question reçue pour le moment. Activez l'autocollant « Boîte à questions » en publiant une Story !")
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.storyQuestionsInbox) { q in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label(
                                    q.isAnonymous ? "Question anonyme 🎭" : (q.asker?.displayName ?? "Membre"),
                                    systemImage: q.isAnonymous ? "theatermasks.fill" : "person.fill"
                                )
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(ChatMePalette.violetPulse)
                                Spacer()
                                Text(ChatMeDateFormatter.shortRelativeTime(from: q.createdAtUtc))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }

                            Text("« \(q.questionText) »")
                                .font(.system(size: 15, weight: .bold, design: .rounded))

                            if !q.answerText.isEmpty {
                                Label("Répondu en Story : \(q.answerText)", systemImage: "checkmark.seal.fill")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(ChatMePalette.onlineGreen)
                            } else {
                                HStack {
                                    TextField(
                                        "Votre réponse publique…",
                                        text: Binding(
                                            get: { answersById[q.id] ?? "" },
                                            set: { answersById[q.id] = $0 }
                                        )
                                    )
                                    .textFieldStyle(.roundedBorder)

                                    Button("Partager en Story") {
                                        let ans = answersById[q.id] ?? ""
                                        guard !ans.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                                        Task { await vm.answerAndShareStoryQuestion(questionId: q.id, answerText: ans) }
                                    }
                                    .font(.system(size: 12, weight: .bold))
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Boîte à questions Story")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task { await vm.reloadStoryQuestionsInbox() }
        }
    }
}
