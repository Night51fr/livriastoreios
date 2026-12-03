import SwiftUI
import PhotosUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - 1. Cadres d'Avatar Déblocables & Bulles de Notes 24h Musicales

public struct ChatMeFramedAvatarView: View {
    public let user: ChatMeUser
    public let size: CGFloat

    public init(user: ChatMeUser, size: CGFloat = 68) {
        self.user = user
        self.size = size
    }

    private var frameColors: [Color]? {
        switch user.avatarFrame {
        case "neon_pulse": return [Color(chatMeHex: "#00C9B1"), Color(chatMeHex: "#1A66FF")]
        case "solar_crown": return [Color(chatMeHex: "#F59E0B"), Color(chatMeHex: "#EF4444")]
        case "cyber_violet": return [Color(chatMeHex: "#7C4DFF"), Color(chatMeHex: "#EC4899")]
        case "emerald_flame": return [Color(chatMeHex: "#10B981"), Color(chatMeHex: "#34D399")]
        default: return nil
        }
    }

    public var body: some View {
        ZStack {
            if let cols = frameColors {
                Circle()
                    .strokeBorder(
                        LinearGradient(colors: cols, startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: max(3, size * 0.06)
                    )
                    .frame(width: size + 10, height: size + 10)
                    .shadow(color: cols[0].opacity(0.45), radius: 6)
            }
            ChatMeAvatarView(
                name: user.displayName,
                avatarUrl: user.avatarUrl,
                colorHex: user.avatarColor,
                size: size,
                isOnline: user.isOnline
            )
        }
    }
}

public struct ChatMeNote24hComposerSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var noteText: String = ""
    @State private var musicTitle: String = ""
    @State private var musicArtist: String = ""
    @State private var city: String = ""
    @State private var audience: String = "everyone"
    @State private var musicQuery: String = ""
    @State private var musicResults: [ChatMeStoryMusicTrack] = []

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section("Bulle d'humeur 24h (flotte au-dessus de votre avatar)") {
                    TextField("Une pensée courte (ex: Café & code ☕)…", text: $noteText)
                    TextField("Ville actuelle (optionnel)", text: $city)
                    Picker("Visibilité", selection: $audience) {
                        Text("Tout le monde").tag("everyone")
                        Text("🟢 Cercle Amis proches").tag("close_friends")
                    }
                }

                Section("Statut musical en écoute 🎵") {
                    HStack {
                        TextField("Chercher un morceau…", text: $musicQuery)
                        Button("Chercher") {
                            Task { musicResults = await vm.searchStoryMusic(query: musicQuery) }
                        }
                    }
                    if !musicTitle.isEmpty {
                        HStack {
                            Label("\(musicTitle) — \(musicArtist)", systemImage: "music.note")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(ChatMePalette.aquaMint)
                            Spacer()
                            Button("Retirer") {
                                musicTitle = ""
                                musicArtist = ""
                            }
                            .font(.system(size: 12))
                        }
                    }
                    ForEach(musicResults.prefix(5)) { tr in
                        Button {
                            musicTitle = tr.title
                            musicArtist = tr.artist
                            musicResults = []
                        } label: {
                            Text("🎵 \(tr.title) · \(tr.artist)")
                                .font(.system(size: 13.5))
                        }
                    }
                }
            }
            .navigationTitle("Note 24h & Musique")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                noteText = vm.me.noteText
                musicTitle = vm.me.noteMusicTitle
                musicArtist = vm.me.noteMusicArtist
                city = vm.me.noteCity
                audience = vm.me.noteAudience
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Publier") {
                        Task {
                            await vm.updateBentoProfile(
                                noteText: noteText,
                                noteMusicTitle: musicTitle,
                                noteMusicArtist: musicArtist,
                                noteCity: city,
                                noteAudience: audience
                            )
                            dismiss()
                        }
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - 2. Profil « Vitrine Bento » (Compteurs Abonnés/Karma, Badges, Tuiles Bento & Posts Épinglés)

public struct ChatMeBentoShowcaseSection: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    public let user: ChatMeUser
    public let isMe: Bool
    public let onEditBento: (() -> Void)?

    public init(user: ChatMeUser, isMe: Bool, onEditBento: (() -> Void)? = nil) {
        self.user = user
        self.isMe = isMe
        self.onEditBento = onEditBento
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Compteurs Abonnés · Abonnements · Karma · Niveau
            HStack(spacing: 0) {
                statCounter(value: "\(user.followersCount)", label: "Abonnés")
                Divider().frame(height: 28)
                statCounter(value: "\(user.followingCount)", label: "Suivis")
                Divider().frame(height: 28)
                statCounter(value: "\(user.totalKarma)", label: "Karma")
                Divider().frame(height: 28)
                statCounter(value: "Niv. \(user.socialLevel)", label: "\(user.xpScore) XP")
            }
            .padding(.vertical, 12)
            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            // Badges débloqués
            if !user.badges.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(user.badges) { b in
                            HStack(spacing: 5) {
                                Image(systemName: b.icon)
                                    .font(.system(size: 11.5, weight: .bold))
                                Text(b.label)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                            }
                            .foregroundStyle(Color(chatMeHex: b.colorHex))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Color(chatMeHex: b.colorHex).opacity(0.14), in: Capsule())
                        }
                    }
                }
            }

            // Grille modulaire « Vitrine Bento »
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Vitrine Bento", systemImage: "square.grid.2x2.fill")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                    Spacer()
                    if isMe, let onEditBento {
                        Button("Personnaliser", action: onEditBento)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    // Carte 1 : Note / Musique 24h
                    BentoTileCard(
                        icon: "music.quarternote.3",
                        accent: ChatMePalette.aquaMint,
                        title: user.noteMusicTitle.isEmpty ? "Musique & Vibe" : user.noteMusicTitle,
                        subtitle: !user.noteMusicArtist.isEmpty
                            ? user.noteMusicArtist
                            : (user.favoriteMusic.isEmpty ? "\(user.moodEmoji) \(user.moodText)" : user.favoriteMusic)
                    )

                    // Carte 2 : Karma Post & Commentaire façon Reddit
                    BentoTileCard(
                        icon: "arrow.up.forward.circle.fill",
                        accent: Color(chatMeHex: "#FF5722"),
                        title: "\(user.postKarma) Karma Posts",
                        subtitle: "\(user.commentKarma) Karma Commentaires"
                    )

                    // Carte 3 : Coup de cœur Livria
                    if let book = user.favoriteBook, !book.title.isEmpty {
                        BentoTileCard(
                            icon: "book.closed.fill",
                            accent: ChatMePalette.violetPulse,
                            title: book.title,
                            subtitle: book.author
                        )
                    }

                    // Carte 4 : Site / Lien externe
                    if !user.websiteUrl.isEmpty {
                        Button {
                            let raw = user.websiteUrl.hasPrefix("http") ? user.websiteUrl : "https://\(user.websiteUrl)"
                            if let u = URL(string: raw) { openURL(u) }
                        } label: {
                            BentoTileCard(
                                icon: "link.circle.fill",
                                accent: ChatMePalette.electricBlue,
                                title: "Lien & Portfolio",
                                subtitle: user.websiteUrl
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Publications récentes & épinglées du profil
            if !user.recentPosts.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Publications vitrine (\(user.recentPosts.count))")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                    ForEach(user.recentPosts.prefix(4)) { post in
                        HStack(spacing: 10) {
                            if user.pinnedPostIds.contains(post.id) {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(ChatMePalette.starAmber)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(post.title.isEmpty ? post.body : post.title)
                                    .font(.system(size: 13.5, weight: .bold))
                                    .lineLimit(2)
                                Text("⬆️ \(post.voteScore) · 💬 \(post.commentsCount)")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(11)
                        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
    }

    private func statCounter(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct BentoTileCard: View {
    @Environment(\.colorScheme) private var colorScheme
    let icon: String
    let accent: Color
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(accent)
            Text(title)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .lineLimit(1)
            Text(subtitle)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .topLeading)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

public struct ChatMeBentoProfileEditorSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var websiteUrl: String = ""
    @State private var bannerTheme: String = "cobalt_aurora"
    @State private var avatarFrame: String = "none"
    @State private var bannerPicker: PhotosPickerItem? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section("Bannière de profil") {
                    PhotosPicker(selection: $bannerPicker, matching: .images) {
                        Label("Importer une photo de bannière", systemImage: "photo.fill")
                    }
                    .onChange(of: bannerPicker) { _, it in
                        Task {
                            if let d = try? await it?.loadTransferable(type: Data.self) {
                                await vm.uploadProfileBanner(imageData: d)
                            }
                        }
                    }

                    Picker("Thème de bannière", selection: $bannerTheme) {
                        Text("Aurore Cobalt").tag("cobalt_aurora")
                        Text("Néon Cyber").tag("cyber_violet")
                        Text("Or Solaire").tag("solar_gold")
                        Text("Émeraude").tag("emerald_mist")
                    }
                }

                Section("Cadre d'avatar animé") {
                    Picker("Cadre", selection: $avatarFrame) {
                        Text("Classique").tag("none")
                        Text("✨ Halo Néon").tag("neon_pulse")
                        Text("👑 Or Solaire").tag("solar_crown")
                        Text("🔮 Cyber Cosmique").tag("cyber_violet")
                        Text("🌿 Flamme Émeraude").tag("emerald_flame")
                    }
                }

                Section("Carte Lien Externe / Portfolio") {
                    TextField("https://monsite.fr ou @portfolio", text: $websiteUrl)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
            }
            .navigationTitle("Personnaliser ma Vitrine")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                websiteUrl = vm.me.websiteUrl
                bannerTheme = vm.me.bannerTheme
                avatarFrame = vm.me.avatarFrame
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        Task {
                            await vm.updateBentoProfile(
                                bannerTheme: bannerTheme,
                                websiteUrl: websiteUrl,
                                avatarFrame: avatarFrame
                            )
                            dismiss()
                        }
                    }
                    .bold()
                }
            }
        }
    }
}

// MARK: - 3. Flammes (Streaks) & « Planète d'Amitié » Solaire

public struct ChatMeFriendshipPlanetSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Système Solaire interactif
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(chatMeHex: "#060E24"), Color(chatMeHex: "#121E42")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .frame(height: 280)

                        ForEach([75.0, 118.0, 155.0], id: \.self) { radius in
                            Circle()
                                .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                                .frame(width: radius * 2, height: radius * 2)
                        }

                        // Soleil central (Moi)
                        VStack(spacing: 3) {
                            ChatMeFramedAvatarView(user: vm.me, size: 52)
                            Text("☀️ Moi")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(.white)
                        }

                        // Amis en orbite (#1, #2, #3, #4)
                        ForEach(Array(vm.streaksPlanet.orbits.prefix(4).enumerated()), id: \.element.id) { idx, orb in
                            let angle = Double(idx) * (.pi / 2.0) - (.pi / 4.0)
                            let dist: CGFloat = idx == 0 ? 78 : (idx == 1 ? 105 : 124)
                            VStack(spacing: 2) {
                                ChatMeAvatarView(name: orb.peer.displayName, avatarUrl: orb.peer.avatarUrl, colorHex: orb.peer.avatarColor, size: 38)
                                Text("🔥\(orb.streakDays)j")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(ChatMePalette.starAmber)
                            }
                            .offset(x: cos(angle) * dist, y: sin(angle) * dist)
                        }
                    }

                    // Résumé Streaks
                    HStack(spacing: 12) {
                        streakSummaryBox(value: "🔥 \(vm.streaksPlanet.bestStreakDays) j", label: "Record de Flammes")
                        streakSummaryBox(value: "⚡ \(vm.streaksPlanet.activeFlamesCount)", label: "Flammes actives")
                    }

                    // Classement détaillé des orbites & boucliers
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Orbites d'amitié & Boucliers de série")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))

                        ForEach(vm.streaksPlanet.orbits) { orb in
                            HStack(spacing: 12) {
                                ChatMeAvatarView(name: orb.peer.displayName, avatarUrl: orb.peer.avatarUrl, colorHex: orb.peer.avatarColor, size: 44, isOnline: orb.peer.isOnline)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(orb.peer.displayName)
                                        .font(.system(size: 14.5, weight: .bold))
                                    Text(orb.planetLabel)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(ChatMePalette.aquaMint)
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("🔥 \(orb.streakDays) jour(s)")
                                        .font(.system(size: 13.5, weight: .heavy, design: .rounded))
                                        .foregroundStyle(Color(chatMeHex: "#FF5722"))
                                    Text("🛡️ \(orb.shieldsLeft) bouclier(s)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(12)
                            .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
                .padding(16)
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Planète d'amitié & Flammes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task { await vm.reloadStreaksPlanet() }
        }
    }

    private func streakSummaryBox(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 20, weight: .heavy, design: .rounded))
            Text(label).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - 4. Cercles « Amis Proches » (Cercle Vert 🟢)

public struct ChatMeCloseFriendsSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    public init() {}

    private var closeIds: Set<Int> {
        Set(vm.closeFriends.map(\.id))
    }

    public var body: some View {
        NavigationStack {
            List {
                Section {
                    Label("Vos Stories, Notes 24h et publications marquées « Amis proches » ne seront visibles que par les personnes sélectionnées ci-dessous (anneau vert).", systemImage: "person.2.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(ChatMePalette.onlineGreen)
                }

                Section("Vos contacts (\(vm.closeFriends.count) sélectionné(s))") {
                    ForEach(vm.contacts) { c in
                        Button {
                            Task { await vm.toggleCloseFriend(userId: c.id) }
                        } label: {
                            HStack(spacing: 12) {
                                ChatMeAvatarView(name: c.displayName, avatarUrl: c.avatarUrl, colorHex: c.avatarColor, size: 40)
                                VStack(alignment: .leading) {
                                    Text(c.displayName).font(.system(size: 15, weight: .semibold))
                                    Text("@\(c.handle)").font(.system(size: 12)).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: closeIds.contains(c.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundStyle(closeIds.contains(c.id) ? ChatMePalette.onlineGreen : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("🟢 Amis proches")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Terminé") { dismiss() } }
            }
            .task { await vm.reloadCloseFriends() }
        }
    }
}

// MARK: - 5. Studio Avatar 3D Expressif (Création & Application directe en Photo de Profil)

public struct ChatMeAvatar3DStudioSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var config: ChatMeAvatar3DConfig = ChatMeAvatar3DConfig()
    @State private var isSaving: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        ChatMeAvatar3DRenderCanvas(config: config, size: 156)
                            .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
                        Spacer()
                    }
                    .padding(.vertical, 8)
                }

                Section("Expression & Style") {
                    Picker("Expression", selection: $config.expressionEmoji) {
                        ForEach(["😎", "😄", "🤩", "🥳", "🤠", "🦊", "🤖", "👑"], id: \.self) { em in
                            Text(em).tag(em)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("Accessoire", selection: $config.accessory) {
                        Text("Aucun").tag("none")
                        Text("🎧 Casque Studio").tag("headphones")
                        Text("👑 Couronne").tag("crown")
                        Text("✨ Halo").tag("halo")
                    }
                }

                Section("Teintes 3D") {
                    Picker("Fond volumétrique", selection: $config.bgHex) {
                        Text("Cobalt Nuit").tag("#0F1E3A")
                        Text("Néon Violet").tag("#2D1259")
                        Text("Lagune").tag("#083344")
                        Text("Corail").tag("#4C1D24")
                    }
                    Picker("Tenue", selection: $config.outfitHex) {
                        Text("Bleu Électrique").tag("#1A66FF")
                        Text("Menthe").tag("#00C9B1")
                        Text("Or").tag("#F59E0B")
                        Text("Rose").tag("#EC4899")
                    }
                }
            }
            .navigationTitle("Studio Avatar 3D")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let existing = vm.me.avatar3d { config = existing }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        isSaving = true
                        Task {
                            await vm.updateBentoProfile(avatar3d: config)
                            #if canImport(UIKit)
                            let renderer = ImageRenderer(content: ChatMeAvatar3DRenderCanvas(config: config, size: 512))
                            renderer.scale = 1.0
                            if let uiImage = renderer.uiImage, let jpg = uiImage.jpegData(compressionQuality: 0.92) {
                                if let authRes = try? await ChatMeAPIClient.shared.uploadProfileAvatar(imageData: jpg),
                                   let updated = authRes.user {
                                    vm.me.avatarUrl = updated.avatarUrl
                                }
                            }
                            #endif
                            isSaving = false
                            dismiss()
                        }
                    } label: {
                        if isSaving { ProgressView() } else { Text("Appliquer au profil").bold() }
                    }
                    .disabled(isSaving)
                }
            }
        }
    }
}

public struct ChatMeAvatar3DRenderCanvas: View {
    public let config: ChatMeAvatar3DConfig
    public let size: CGFloat

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(chatMeHex: config.outfitHex).opacity(0.85), Color(chatMeHex: config.bgHex)],
                        center: .topLeading,
                        startRadius: size * 0.08,
                        endRadius: size * 0.65
                    )
                )

            // Buste 3D ombré
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [Color(chatMeHex: config.outfitHex), Color(chatMeHex: config.outfitHex).opacity(0.6)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: size * 0.56, height: size * 0.36)
                .offset(y: size * 0.32)

            // Visage sphérique 3D
            Text(config.expressionEmoji)
                .font(.system(size: size * 0.46))
                .shadow(color: .black.opacity(0.25), radius: 6, y: 4)
                .offset(y: -size * 0.02)

            if config.accessory == "crown" {
                Text("👑")
                    .font(.system(size: size * 0.22))
                    .offset(y: -size * 0.30)
            } else if config.accessory == "headphones" {
                Image(systemName: "headphones")
                    .font(.system(size: size * 0.32, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(y: -size * 0.06)
            } else if config.accessory == "halo" {
                Ellipse()
                    .stroke(ChatMePalette.starAmber, lineWidth: size * 0.03)
                    .frame(width: size * 0.42, height: size * 0.10)
                    .offset(y: -size * 0.33)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

// MARK: - 6. Souvenirs « Il y a 1 an » & Rétrospective « ChatMe Wrapped »

public struct ChatMeMemoriesAndWrappedSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var wrapped: ChatMeMemoriesWrapped? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                if let w = wrapped {
                    VStack(spacing: 18) {
                        // Carte rétrospective « ChatMe Wrapped »
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("✨ CHATME WRAPPED \(String(w.year))")
                                    .font(.system(size: 12, weight: .heavy))
                                    .foregroundStyle(ChatMePalette.aquaMint)
                                Spacer()
                                Button {
                                    Task {
                                        _ = await vm.publishAdvancedSocialOrRedditPost(
                                            title: "Mon ChatMe Wrapped \(w.year) ✨",
                                            bodyText: "💬 **\(w.messagesSent)** messages envoyés · 🔥 Record de **\(w.bestStreakDays)** jours de Flammes · ⭐ **\(w.totalKarma)** Karma · 🎵 Vibe : *\(w.favoriteMusic)* #chatmewrapped"
                                        )
                                        dismiss()
                                    }
                                } label: {
                                    Label("Partager", systemImage: "square.and.arrow.up")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(Color.white, in: Capsule())
                                }
                            }

                            Text("Votre année sociale en un coup d'œil")
                                .font(.system(size: 21, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                wrappedMetric("💬 \(w.messagesSent)", "Messages échangés")
                                wrappedMetric("🔥 \(w.bestStreakDays) j", "Meilleure Flamme")
                                wrappedMetric("🎬 \(w.clipsPublished + w.storiesPublished)", "Stories & Clips")
                                wrappedMetric("⬆️ \(w.totalKarma)", "Karma cumulé")
                            }

                            if let bf = w.topFriend {
                                HStack(spacing: 10) {
                                    ChatMeAvatarView(name: bf.displayName, avatarUrl: bf.avatarUrl, colorHex: bf.avatarColor, size: 40)
                                    VStack(alignment: .leading) {
                                        Text("Binôme #1 de l'année")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(ChatMePalette.starAmber)
                                        Text(bf.displayName)
                                            .font(.system(size: 15, weight: .heavy))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .padding(.top, 4)
                            }
                        }
                        .padding(18)
                        .background(
                            LinearGradient(
                                colors: [Color(chatMeHex: "#1A1047"), Color(chatMeHex: "#1A66FF"), Color(chatMeHex: "#00C9B1")],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
                        )

                        // Archive des Souvenirs Stories
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Archive de vos Souvenirs (\(w.memories.count))")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                            if w.memories.isEmpty {
                                Text("Vos Stories publiées sont automatiquement conservées dans votre capsule Souvenirs privée.")
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                            } else {
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                    ForEach(w.memories) { mem in
                                        VStack(alignment: .leading, spacing: 5) {
                                            if let url = ChatMeSocialMediaURL.resolve(mem.mediaUrl), !mem.mediaUrl.isEmpty {
                                                AsyncImage(url: url) { phase in
                                                    if case .success(let img) = phase {
                                                        img.resizable().scaledToFill()
                                                    } else {
                                                        Color.secondary.opacity(0.15)
                                                    }
                                                }
                                                .frame(height: 145)
                                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                            } else {
                                                Text(mem.caption.isEmpty ? "Souvenir texte" : mem.caption)
                                                    .font(.system(size: 13, weight: .bold))
                                                    .foregroundStyle(.white)
                                                    .padding(12)
                                                    .frame(maxWidth: .infinity, minHeight: 145)
                                                    .background(ChatMePalette.brandGradient, in: RoundedRectangle(cornerRadius: 14))
                                            }
                                            Text(ChatMeDateFormatter.shortRelativeTime(from: mem.createdAtUtc))
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .padding(16)
                } else {
                    ProgressView().padding(40)
                }
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Souvenirs & Wrapped")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task {
                wrapped = await vm.fetchMemoriesAndWrapped()
            }
        }
    }

    private func wrappedMetric(_ val: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(val).font(.system(size: 18, weight: .heavy, design: .rounded)).foregroundStyle(.white)
            Text(label).font(.system(size: 11.5)).foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - 7. Tableau de Bord « Statistiques Créateur »

public struct ChatMeCreatorAnalyticsSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var stats: ChatMeCreatorAnalytics? = nil

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                if let s = stats {
                    VStack(alignment: .leading, spacing: 16) {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            kpiCard("Portée totale", "\(s.totalReach) vues", "eye.fill", ChatMePalette.electricBlue)
                            kpiCard("Abonnés", "\(s.followersTotal) (+\(s.newFollowers7d) 7j)", "person.badge.plus", ChatMePalette.onlineGreen)
                            kpiCard("Réactions reçues", "\(s.totalReactions)", "heart.fill", Color(chatMeHex: "#EC4899"))
                            kpiCard("Karma Créateur", "\(s.postKarma + s.commentKarma)", "arrow.up.circle.fill", ChatMePalette.starAmber)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Répartition des vues")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                            HStack {
                                Text("Publications Fil : **\(s.postViews)**")
                                Spacer()
                                Text("Clips : **\(s.clipViews)**")
                                Spacer()
                                Text("Stories : **\(s.storyViews)**")
                            }
                            .font(.system(size: 13))
                        }
                        .padding(14)
                        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18))

                        VStack(alignment: .leading, spacing: 12) {
                            Text("Heures de pic d'audience")
                                .font(.system(size: 15, weight: .heavy, design: .rounded))
                            HStack(alignment: .bottom, spacing: 18) {
                                ForEach(s.peakHours) { h in
                                    VStack(spacing: 6) {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(ChatMePalette.brandGradient)
                                            .frame(width: 36, height: CGFloat(max(20, h.score)))
                                        Text(h.hourLabel)
                                            .font(.system(size: 12, weight: .bold))
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                            }
                            .frame(height: 130, alignment: .bottom)
                        }
                        .padding(14)
                        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18))
                    }
                    .padding(16)
                } else {
                    ProgressView().padding(40)
                }
            }
            .background(ChatMePalette.screenBackground(for: colorScheme))
            .navigationTitle("Statistiques Créateur")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fermer") { dismiss() } }
            }
            .task {
                stats = await vm.fetchCreatorAnalytics()
            }
        }
    }

    private func kpiCard(_ title: String, _ val: String, _ icon: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint).font(.system(size: 18, weight: .bold))
            Text(val).font(.system(size: 18, weight: .heavy, design: .rounded))
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(ChatMePalette.cardBackground(for: colorScheme), in: RoundedRectangle(cornerRadius: 18))
    }
}
