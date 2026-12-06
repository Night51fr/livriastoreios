import SwiftUI
#if canImport(ReplayKit)
import ReplayKit
#endif

// MARK: - Multi-Comptes, Gestionnaire de Stockage, Appel Flottant PiP & Journal des Mises à Jour (`ChatMeMegaSettingsAndChangelogViews.swift` • Swift 6)

// MARK: 1. Bascule Multi-Comptes en 1 Appui (`MultiAccountSwitcherSheet`)

public struct MultiAccountSwitcherSheet: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var showingAddAccountForm: Bool = false
    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isAdding: Bool = false

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                Section("Comptes enregistrés sur cet iPhone") {
                    ForEach(vm.savedAccounts) { acc in
                        let isCurrent = acc.userId == vm.me.id && !vm.isAdminModeActive
                        Button {
                            guard !isCurrent else { return }
                            Task {
                                await vm.switchAccountInstantly(to: acc)
                                dismiss()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                ChatMeAvatarView(
                                    name: acc.displayName,
                                    avatarUrl: acc.avatarUrl,
                                    colorHex: acc.avatarColor,
                                    size: 46,
                                    isOnline: isCurrent
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(acc.displayName)
                                        .font(.system(size: 15.5, weight: .bold))
                                        .foregroundStyle(.primary)
                                    Text("@\(acc.handle) · \(acc.vipleMail)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if isCurrent {
                                    Label("Actif", systemImage: "checkmark.circle.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(ChatMePalette.onlineGreen)
                                } else {
                                    Text("Basculer")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.15)))
                                        .foregroundStyle(ChatMePalette.electricBlue)
                                }
                            }
                            .padding(.vertical, 3)
                        }
                        .swipeActions {
                            if !isCurrent {
                                Button(role: .destructive) {
                                    vm.removeSavedAccount(acc.userId)
                                } label: {
                                    Label("Retirer", systemImage: "trash.fill")
                                }
                            }
                        }
                    }
                }

                if showingAddAccountForm {
                    Section("Connecter un compte Viple ID supplémentaire") {
                        TextField("Adresse e-mail Viple ID", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField("Mot de passe", text: $password)

                        Button {
                            guard !isAdding else { return }
                            isAdding = true
                            Task {
                                await vm.signInWithVipleCredentials(email: email, password: password)
                                isAdding = false
                                if vm.authErrorMessage == nil {
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack {
                                Spacer()
                                if isAdding {
                                    ProgressView()
                                } else {
                                    Label("Ajouter et basculer sur ce compte", systemImage: "person.crop.circle.badge.plus")
                                        .font(.system(size: 14.5, weight: .bold))
                                }
                                Spacer()
                            }
                        }
                        .disabled(email.trimmingCharacters(in: .whitespaces).isEmpty || password.isEmpty || isAdding)

                        if let err = vm.authErrorMessage {
                            Text(err)
                                .font(.system(size: 12.5))
                                .foregroundStyle(ChatMePalette.dangerRed)
                        }
                    }
                } else {
                    Section {
                        Button {
                            withAnimation { showingAddAccountForm = true }
                        } label: {
                            Label("Ajouter un autre compte Viple ID…", systemImage: "plus.circle.fill")
                                .font(.system(size: 15, weight: .bold))
                        }

                        Button {
                            dismiss()
                            Task { await vm.signInWithOIDCBrowser() }
                        } label: {
                            Label("Connexion via navigateur Viple Live ID", systemImage: "globe.badge.chevron.backward")
                                .font(.system(size: 14.5, weight: .semibold))
                        }
                    } footer: {
                        Text("Basculez instantanément entre votre compte personnel et votre compte secondaire sans ressaisir vos identifiants.")
                    }
                }
            }
            .navigationTitle("Multi-comptes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                }
            }
        }
    }
}

// MARK: 2. Gestionnaire Intelligent du Stockage & Cache Local (`ChatMeStorageManagerView`)

public struct ChatMeStorageManagerView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @State private var overview: ChatMeStorageOverviewResponse? = nil
    @State private var localCacheBytes: Int64 = 0
    @State private var isLoading: Bool = true

    public init() {}

    public var body: some View {
        List {
            Section("Espace utilisé & Cache iPhone") {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Cache local sur cet iPhone")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(formatBytes(localCacheBytes))
                                .font(.system(size: 24, weight: .black, design: .rounded))
                        }
                        Spacer()
                        Button {
                            vm.clearLocalMediaCache()
                            localCacheBytes = vm.computeLocalCacheSizeBytes()
                        } label: {
                            Label("Vider le cache", systemImage: "sparkles")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(ChatMePalette.electricBlue))
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }

                    if let ov = overview {
                        Divider()
                        HStack(spacing: 14) {
                            statPill(label: "Photos", bytes: ov.photosBytes, color: ChatMePalette.electricBlue)
                            statPill(label: "Vidéos", bytes: ov.videosBytes, color: ChatMePalette.violetPulse)
                            statPill(label: "Vocaux", bytes: ov.voicesBytes, color: ChatMePalette.aquaMint)
                            statPill(label: "Fichiers", bytes: ov.filesBytes, color: ChatMePalette.starAmber)
                        }
                    }
                }
                .padding(.vertical, 6)

                Picker("Rétention locale automatique", selection: $vm.localRetentionDays) {
                    Text("7 jours").tag(7)
                    Text("1 mois").tag(30)
                    Text("3 mois").tag(90)
                    Text("Illimitée").tag(3650)
                }
            }

            Section("Détail par conversation") {
                if isLoading {
                    ProgressView().frame(maxWidth: .infinity).padding()
                } else if let items = overview?.conversations, !items.isEmpty {
                    ForEach(items) { item in
                        HStack(spacing: 12) {
                            ChatMeAvatarView(name: item.title, avatarUrl: item.avatarUrl, colorHex: item.avatarColor, size: 42)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .lineLimit(1)
                                Text("\(item.mediaCount) média(s) · Cloud \(formatBytes(item.totalBytes))")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Purger cache") {
                                vm.clearLocalMediaCache(forConversationId: item.conversationId)
                            }
                            .font(.system(size: 11.5, weight: .bold))
                            .buttonStyle(.bordered)
                        }
                    }
                } else {
                    Text("Aucun média volumineux stocké.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Stockage & Données")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            localCacheBytes = vm.computeLocalCacheSizeBytes()
            overview = await vm.fetchStorageOverview()
            isLoading = false
        }
    }

    private func statPill(label: String, bytes: Int64, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Circle().fill(color).frame(width: 7, height: 7)
                Text(label).font(.system(size: 11, weight: .bold))
            }
            Text(formatBytes(bytes))
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, bytes), countStyle: .file)
    }
}

// MARK: 3. Bulle Flottante Picture-in-Picture (PiP) pour Appels 1:1 & Appels de Groupe

public struct FloatingActiveCallPiPOverlay: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    public let call: ChatMeCallRecord
    @State private var dragOffset: CGSize = .zero

    public init(call: ChatMeCallRecord) {
        self.call = call
    }

    public var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(ChatMePalette.onlineGreen.opacity(0.24))
                    .frame(width: 38, height: 38)
                Image(systemName: call.isVideo ? "video.fill" : "phone.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(ChatMePalette.onlineGreen)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(call.peer?.displayName ?? "Appel en cours")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(ChatMeDateFormatter.durationLabel(seconds: Double(vm.activeCallElapsedSeconds)))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(ChatMePalette.aquaMint)
            }

            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                    vm.isActiveCallMinimizedPiP = false
                }
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.white.opacity(0.16)))
            }
            .buttonStyle(.plain)

            Button {
                Task { await vm.endOrDeclineActiveCall() }
            } label: {
                Image(systemName: "phone.down.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(ChatMePalette.dangerRed))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            Capsule()
                .fill(Color(chatMeHex: "#0A162D").opacity(0.96))
                .overlay(Capsule().stroke(ChatMePalette.aquaMint.opacity(0.45), lineWidth: 1.2))
                .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
        )
        .offset(dragOffset)
        .gesture(
            DragGesture()
                .onChanged { val in dragOffset = val.translation }
        )
    }
}

// MARK: 4. Écran « Mises à jour » (Changelogs sous Crédits — Première entrée : ChatMe 2026.12.3)

public struct ChatMeChangelogsView: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    private struct ChangelogSectionItem {
        let icon: String
        let tint: Color
        let title: String
        let description: String
    }

    private let v2026_12_3_items: [ChangelogSectionItem] = [
        ChangelogSectionItem(
            icon: "video.circle.fill",
            tint: ChatMePalette.electricBlue,
            title: "Vidéo-bulles rondes instantanées",
            description: "Enregistrez des messages vidéo circulaires jusqu'à 60 secondes directement depuis la barre de discussion avec lecture instantanée dans la bulle."
        ),
        ChangelogSectionItem(
            icon: "1.circle.fill",
            tint: ChatMePalette.aquaMint,
            title: "Médias à « Vue unique » & Alerte capture d'écran",
            description: "Envoyez des photos et vidéos consultables une seule fois avant destruction automatique, avec notification immédiate dans la discussion en cas de capture d'écran."
        ),
        ChangelogSectionItem(
            icon: "party.popper.fill",
            tint: ChatMePalette.starAmber,
            title: "Effets d'envoi sur les bulles & plein écran + Encre invisible",
            description: "Appuyez longuement sur Envoyer pour accompagner vos messages d'effets Impact, Doux, Encre invisible à gratter, Confettis, Feux d'artifice ou Pluie de cœurs."
        ),
        ChangelogSectionItem(
            icon: "sparkles.square.filled.on.square",
            tint: ChatMePalette.violetPulse,
            title: "Stickers maison par détourage photo en 1 toucher",
            description: "Isoler automatiquement le sujet d'une photo reçue ou choisie dans votre galerie pour créer et envoyer vos propres stickers détourés."
        ),
        ChangelogSectionItem(
            icon: "wand.and.stars",
            tint: Color(chatMeHex: "#EC4899"),
            title: "Éditeur média complet avant envoi & Qualité HD sans compression",
            description: "Recadrez, dessinez, ajoutez du texte, floutez rapidement les informations sensibles sur vos photos et activez l'envoi HD sans compression."
        ),
        ChangelogSectionItem(
            icon: "doc.viewfinder.fill",
            tint: ChatMePalette.electricBlue,
            title: "Partage de gros fichiers jusqu'à 2 Go & Visionneuse intégrée",
            description: "Envoyez PDF, archives ZIP, documents Office ou fichiers audio lourds avec prévisualisation QuickLook directement dans ChatMe."
        ),
        ChangelogSectionItem(
            icon: "folder.fill.badge.plus",
            tint: ChatMePalette.aquaMint,
            title: "Dossiers de discussions personnalisés",
            description: "Organisez vos conversations par onglets sur mesure (Famille, Travail, VIP, Non lus) en haut de la liste des discussions."
        ),
        ChangelogSectionItem(
            icon: "bubble.left.and.text.bubble.right.fill",
            tint: ChatMePalette.violetPulse,
            title: "Sujets (« Topics ») & Fils de réponses (« Threads »)",
            description: "Structurez vos groupes en salons thématiques et ouvrez des fils de réponses dédiés sous n'importe quel message sans surcharger le chat principal."
        ),
        ChangelogSectionItem(
            icon: "shield.lefthalf.filled.badge.checkmark",
            tint: ChatMePalette.onlineGreen,
            title: "Rôles, modération avancée, Mode lent & Liens d'invitation révocables",
            description: "Nommez des administrateurs et modérateurs, activez un délai anti-spam (Slow Mode), validez les demandes d'adhésion et partagez des liens d'invitation révocables."
        ),
        ChangelogSectionItem(
            icon: "calendar.badge.checkmark",
            tint: ChatMePalette.starAmber,
            title: "Événements de groupe & RSVP natifs",
            description: "Créez des cartes d'événements datées et localisées avec réponses J'y vais / Peut-être / Absent en un toucher."
        ),
        ChangelogSectionItem(
            icon: "tag.fill",
            tint: ChatMePalette.electricBlue,
            title: "Surnoms personnalisés par discussion",
            description: "Attribuez un surnom propre à chaque participant à l'intérieur d'une conversation ou d'un groupe."
        ),
        ChangelogSectionItem(
            icon: "person.3.sequence.fill",
            tint: ChatMePalette.aquaMint,
            title: "Appels audio/vidéo de groupe, Partage d'écran & Mode flottant PiP",
            description: "Lancez ou rejoignez à la volée des salons vocaux et vidéo de groupe, partagez votre écran iPhone et réduisez l'appel en bulle flottante Picture-in-Picture."
        ),
        ChangelogSectionItem(
            icon: "platter.filled.top.iphone",
            tint: ChatMePalette.violetPulse,
            title: "Live Activities & Dynamic Island iOS",
            description: "Suivez en temps réel vos colis Viple Delivery, vos appels en cours et votre partage de position en direct sur l'écran verrouillé et la Dynamic Island."
        ),
        ChangelogSectionItem(
            icon: "music.quarternote.3",
            tint: Color(chatMeHex: "#EC4899"),
            title: "Musique dans les bulles & Écoute synchronisée",
            description: "Partagez des titres écoutables dans la discussion et lancez une session d'écoute synchronisée pour tous les membres présents."
        ),
        ChangelogSectionItem(
            icon: "gamecontroller.fill",
            tint: ChatMePalette.starAmber,
            title: "Mini-jeux multijoueurs intégrés aux bulles",
            description: "Défiez vos amis au Morpion, au Puissance 4, à la Bataille Navale Express et au Quiz Duel sans quitter la conversation."
        ),
        ChangelogSectionItem(
            icon: "faceid",
            tint: ChatMePalette.onlineGreen,
            title: "Coffre secret de discussions verrouillées par Face ID",
            description: "Masquez vos conversations sensibles dans un coffre protégé par Face ID / Touch ID ou le code de votre iPhone."
        ),
        ChangelogSectionItem(
            icon: "person.2.badge.gearshape.fill",
            tint: ChatMePalette.electricBlue,
            title: "Multi-comptes fluide en 1 appui",
            description: "Enregistrez plusieurs comptes Viple ID et basculez instantanément de l'un à l'autre depuis les Réglages ou l'onglet Discussions."
        ),
        ChangelogSectionItem(
            icon: "internaldrive.fill",
            tint: ChatMePalette.aquaMint,
            title: "Gestionnaire intelligent du stockage & du cache",
            description: "Visualisez l'espace utilisé par catégorie et par discussion, réglez la rétention locale automatique et videz le cache en un toucher."
        ),
        ChangelogSectionItem(
            icon: "sparkles",
            tint: ChatMePalette.violetPulse,
            title: "Résumé IA des messages manqués, Aide à la rédaction & Commandes « / »",
            description: "Résumez les longues discussions en un toucher, corrigez ou reformulez vos brouillons et utilisez les commandes rapides (/tache, /livre, /colis, /jeu, /de, /piece, /confetti)."
        ),
        ChangelogSectionItem(
            icon: "slider.horizontal.below.rectangle",
            tint: ChatMePalette.onlineGreen,
            title: "Interface épurée, Démarrage rapide & Centre de mises à jour",
            description: "Option pour désactiver l'animation « Cenelis Apps » au démarrage, nouveau menu unifié en haut à droite des conversations (Appel vidéo, Recherche, Mode éphémère, Signaler, Bloquer) et historique complet des versions."
        )
    ]

    private let v2026_12_4_items: [ChangelogSectionItem] = [
        ChangelogSectionItem(
            icon: "play.rectangle.on.rectangle.fill",
            tint: ChatMePalette.aquaMint,
            title: "« ChatMe Clips » (Flux vidéo vertical + Duo / Remix)",
            description: "Lecteur vidéo plein écran à balayage vertical façon Reels/TikTok avec bande-son musicale, vitesse ajustable (0.5x à 2x), filtres cinéma et mode Duo / Remix en écran scindé."
        ),
        ChangelogSectionItem(
            icon: "timer",
            tint: Color(chatMeHex: "#FF5722"),
            title: "Défi quotidien « Instant Live » (Double Caméra)",
            description: "Notification quotidienne surprise pour capturer l'instant présent (vue arrière + selfie PiP). Les Instants de vos amis restent floutés tant que vous n'avez pas publié le vôtre."
        ),
        ChangelogSectionItem(
            icon: "globe.americas.fill",
            tint: ChatMePalette.electricBlue,
            title: "Communautés thématiques façon Reddit (`c/general`, `c/lislife`, `c/lecture`, `c/tech`, `c/entraide` + création libre)",
            description: "Créez et rejoignez des communautés `c/…` avec bannière, charte, Wiki collaboratif en Markdown, classement des meilleurs contributeurs et Fils personnalisés (Custom Feeds)."
        ),
        ChangelogSectionItem(
            icon: "arrow.up.arrow.down.circle.fill",
            tint: Color(chatMeHex: "#FF5722"),
            title: "Votes Upvote / Downvote, Karma & Tris Hot / Top / Récents / Controversés",
            description: "Votez positivement ou négativement sur les publications et commentaires, cumulez du Karma Posts & Karma Commentaires et triez par Tendances, Top (24h/Semaine/Mois/Toujours), Récents ou Controversés."
        ),
        ChangelogSectionItem(
            icon: "list.bullet.indent",
            tint: ChatMePalette.violetPulse,
            title: "Commentaires en arborescence pliable, Badge OP & Statut « Résolu ✅ »",
            description: "Sous-réponses multi-niveaux avec barres verticales colorées repliables en un toucher, badge OP pour l'auteur et épinglage de la Meilleure réponse."
        ),
        ChangelogSectionItem(
            icon: "doc.richtext.fill",
            tint: ChatMePalette.aquaMint,
            title: "Markdown enrichi, Balises Spoiler (`>!…!<`), Sessions AMA, Megathreads & Awards",
            description: "Titres, citations, blocs de code, floutage Spoiler au clic, sessions « Posez-moi toutes vos questions » (AMA), Mégafils en direct et 5 Récompenses (Awards) offrant du Karma bonus."
        ),
        ChangelogSectionItem(
            icon: "shield.lefthalf.filled",
            tint: ChatMePalette.onlineGreen,
            title: "Flairs Posts/Membres, Auto-Modération (ModQueue), Crosspost & Pseudo temporaire",
            description: "Étiquettes colorées filtrables, AutoMod par mots-clés avec file d'attente ModQueue, verrouillage/épinglage, Crosspost inter-communautés et publications anonymes encadrées."
        ),
        ChangelogSectionItem(
            icon: "square.grid.2x2.fill",
            tint: ChatMePalette.electricBlue,
            title: "Profil « Vitrine Bento », Abonnements Suivre/Abonnés, Niveaux XP & Cadres animés",
            description: "Bannière personnalisée, cartes Bento modulaires (livre Livria, musique, site web, Karma), abonnements asymétriques « Suivre », Fil double « Pour toi / Suivis », hashtags # et cadres d'avatar."
        ),
        ChangelogSectionItem(
            icon: "flame.fill",
            tint: ChatMePalette.starAmber,
            title: "Flammes Streaks 🔥, Planète d'amitié 🪐, Notes 24h musicales & Cercles Amis proches 🟢",
            description: "Séries de jours consécutifs avec boucliers de sauvegarde, système solaire interactif de vos meilleurs amis, bulles musicales 24h et anneau vert « Amis proches »."
        ),
        ChangelogSectionItem(
            icon: "dot.radiowaves.left.and.right",
            tint: Color(chatMeHex: "#EC4899"),
            title: "Lives Spaces Audio/Vidéo, Photodump, Boîte à questions Story, Avatar 3D, Radar Carte, Wrapped & Analytics",
            description: "Salons Live publics avec montée sur scène et cadeaux, albums collaboratifs Photodump, Q&A anonymes en Story, réactions selfie caméra, Studio Avatar 3D, Moments publics sur la Carte, épingles Livria, ChatMe Wrapped et Statistiques Créateur."
        )
    ]

    private let v2026_12_5_items: [ChangelogSectionItem] = [
        ChangelogSectionItem(
            icon: "pencil.and.scribble",
            tint: ChatMePalette.electricBlue,
            title: "Nouvelle vue unifiée « Personnaliser mon profil » (Native & Animée)",
            description: "Toute la personnalisation regroupée dans un studio fluide et épuré : aperçu interactif en direct, bouton crayon sur la bannière (importer, recadrer en 3:1, dégradés, supprimer) et sur l'avatar (recadrage circulaire, cadres animés, Avatar 3D), Identité, Vitrine Bento et Gamer Hub."
        ),
        ChangelogSectionItem(
            icon: "gamecontroller.fill",
            tint: ChatMePalette.violetPulse,
            title: "Assistant de création & Personnalisation Cenelis Games Hub",
            description: "Créez votre profil joueur Cenelis Games directement depuis ChatMe (vérification de pseudo @gamerHandle en direct, style de jeu, plateformes, jeux favoris et accès gratuit à LisLife RP + 150 XP) et personnalisez-le à tout moment."
        ),
        ChangelogSectionItem(
            icon: "text.bubble.fill",
            tint: ChatMePalette.aquaMint,
            title: "Barre de message extensible façon iMessage",
            description: "Dès que vous touchez la zone de saisie, la barre s'agrandit en masquant les icônes autour et au-dessus pour lire confortablement votre texte. Elle s'adapte sur plusieurs lignes jusqu'à une hauteur maximale maîtrisée, puis permet de faire défiler votre texte au doigt."
        ),
        ChangelogSectionItem(
            icon: "bubble.left.and.bubble.right.fill",
            tint: ChatMePalette.electricBlue,
            title: "Bulles colorées distinctes pour les messages reçus",
            description: "Les messages de vos interlocuteurs s'affichent désormais dans une véritable bulle colorée contrastée avec contour subtil et pointe directionnelle, clairement différenciée de vos propres bulles."
        ),
        ChangelogSectionItem(
            icon: "sparkles.rectangle.stack.fill",
            tint: Color(chatMeHex: "#EC4899"),
            title: "Catalogue de GIFs animés intégré sans configuration",
            description: "Recherche instantanée et tendances de GIFs animés prêtes à l'emploi via API publique intégrée (avec aperçus rapides et secours Wikimedia Commons sans clé)."
        ),
        ChangelogSectionItem(
            icon: "speaker.wave.2.bubble.left.fill",
            tint: ChatMePalette.onlineGreen,
            title: "Salons vocaux publics permanents dans les communautés",
            description: "Créez des salons vocaux dans n'importe quelle communauté c/… et rejoignez-les librement en audio temps réel. Les salons restent visibles et ouverts même lorsqu'ils sont vides."
        ),
        ChangelogSectionItem(
            icon: "key.fill",
            tint: ChatMePalette.starAmber,
            title: "Communautés sur invitation par code d'accès",
            description: "Créez des communautés privées accessibles uniquement via un code d'invitation (CM-XXXXXX), incluant publications, Wiki et salons vocaux dédiés aux membres invités."
        ),
        ChangelogSectionItem(
            icon: "ellipsis.circle.fill",
            tint: ChatMePalette.aquaMint,
            title: "Réglages « Réseau Social, Créateur & Communautés » simplifiés",
            description: "Accès direct à Souvenirs & ChatMe Wrapped, Flammes Streaks et Statistiques, avec un menu « Voir + » regroupant proprement les outils complémentaires."
        )
    ]

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Version 2026.12.6 (build 22)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("DERNIÈRE MISE À JOUR")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.brandGradient))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("6 décembre 2026 · Build 22")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("2026.12.6 (build 22) : Menu Plein Écran, Fil d'Actu Multi-Sites, Canal Cenelis Newswire, Thèmes & Studio Gamer")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("• Nouvel onglet Menu plein écran dans la barre du bas avec accès direct aux Réglages en haut à droite (navigation plein écran fluide avec bouton Retour en haut à gauche).\n• Fil d'actualité multi-sites : abonnez-vous à vos sites de news favoris (ou ajoutez vos propres flux RSS) et lisez chaque article en plein écran.\n• Nouveau service officiel Cenelis Newswire : retrouvez dans votre canal ChatMe l'intégralité des actualités et éditions envoyées par e-mail.\n• 10 thèmes d'application globaux (Clairs & Sombres) aux contrastes calibrés pour une lisibilité à 100 %.\n• Assistant de Personnalisation Gamer ultra-animé (carte holographique, auras néon) connecté à une base de données de jeux multi-plateformes (PS5, Switch, Xbox Series, PC, Mobile…).\n• Refonte complète du moteur audio des appels (rééchantillonneur AVAudioConverter, mixage multi-locuteurs, pré-tampon anti-gigue, compatibilité AirPods/Bluetooth HFP et CallKit).")
                        .font(.system(size: 13.5))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // Correctif 2026.12.5 (IntuitivUpdate) (build 21)
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("HISTORIQUE")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Spacer()
                        Text("3 décembre 2026 · Build 21")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("2026.12.5 (IntuitivUpdate) (build 21) : Correctif Appels iOS, Partage d'écran & GIFs")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("• Correction du son lorsqu'un appel entrant est accepté directement depuis l'interface native iOS (écran verrouillé, bannière CallKit ou hors de l'application) : armement synchrone du moteur audio avant l'activation CallKit, session WebSocket VoIP dédiée et préservation stricte de la route matérielle.\n• Correction du crash au lancement du partage d'écran en appel (isolation ReplayKit hors MainActor sous Swift 6) et diffusion fluide de l'écran partagé.\n• Stabilisation complète du sélecteur de GIFs : décodage sous-échantillonné plafonné en mémoire, limitation de concurrence et purge automatique NSCache.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // Version 2026.12.5 (IntuitivUpdate) (build 20)
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("MISE À JOUR MAJEURE")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Spacer()
                        Text("3 décembre 2026 · Build 20")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("2026.12.5 (IntuitivUpdate) (build 20)")
                        .font(.system(size: 23, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("Une expérience repensée pour être plus naturelle, fluide et lisible au quotidien : studio unifié « Personnaliser mon profil » avec recadrage natif, assistant Cenelis Games Hub, barre d'écriture extensible façon iMessage, bulles reçues contrastées, GIFs instantanés, salons vocaux permanents et communautés sur invitation.")
                        .font(.system(size: 14))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(v2026_12_5_items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(item.tint.opacity(0.14)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    Text(item.description)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // Correctif 2026.12.4 (build 19) : Correction de bugs lors des appels
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("CORRECTIF AUDIO")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("3 décembre 2026 · Build 19")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("2026.12.4 (build 19) : Correction de bugs lors des appels")
                        .font(.system(size: 21, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("• Correction du son bidirectionnel pendant les appels vocaux et vidéo (synchronisation stricte AVAudioSession / CallKit, VoiceProcessingIO, haut-parleur, écouteur interne et Bluetooth AirPods).\n• Correction de l'état d'appel restant parfois bloqué sur « Sonnerie en cours… » alors que le correspondant a déjà décroché.\n• Maintien ininterrompu de l'audio lors du passage en bulle flottante Picture-in-Picture ou sur écran verrouillé.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // En-tête majeur 2026.12.4 (Social Network + Reddit)
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("VERSION MAJEURE")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.electricBlue.opacity(0.16)))
                            .foregroundStyle(ChatMePalette.electricBlue)
                        Spacer()
                        Text("Décembre 2026 · Build 18")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("ChatMe 2026.12.4")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("35 nouveautés majeures transformant Viple ChatMe en véritable réseau social nouvelle génération et plateforme communautaire inspirée de Reddit : ChatMe Clips, Instant Live, Communautés c/…, Votes & Karma, Arborescence pliable, Lives Spaces, Vitrine Bento, Flammes Streaks, Avatar 3D et ChatMe Wrapped.")
                        .font(.system(size: 14))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(v2026_12_4_items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(item.tint.opacity(0.14)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    Text(item.description)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // Version précédente 2026.12.3
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("VERSION PRÉCÉDENTE")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(ChatMePalette.subtleFill(for: colorScheme)))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("3 décembre 2026")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }

                    Text("ChatMe 2026.12.3")
                        .font(.system(size: 26, weight: .black, design: .rounded))
                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))

                    Text("Notre plus grande mise à jour à ce jour : 20 nouvelles fonctionnalités majeures inspirées des meilleures messageries modernes, un en-tête de conversation repensé et le contrôle complet de votre expérience au démarrage.")
                        .font(.system(size: 14))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)

                    Divider()

                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(Array(v2026_12_3_items.enumerated()), id: \.offset) { _, item in
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(item.tint)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(item.tint.opacity(0.14)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(ChatMePalette.primaryText(for: colorScheme))
                                    Text(item.description)
                                        .font(.system(size: 12.5))
                                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )

                // Historique précédent : 2026.12.2
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("ChatMe 2026.12.2")
                            .font(.system(size: 18, weight: .black, design: .rounded))
                        Spacer()
                        Text("Décembre 2026")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Text("• Réception des codes OTP Viple Mail chiffrés en .mrte avec logo BIMI, badge certifié, suppression à 10 min et restauration 1-toucher.\n• Envoi silencieux sans notification, rappels sur messages (« Me rappeler ce message ») et mode éphémère après lecture ou 24h.\n• Suivi officiel de colis Viple Delivery en lecture seule et Widget Contacts favoris pour l'écran d'accueil.\n• Envoi programmé, transcription vocale, traduction instantanée, position en direct, Studio Thèmes & PrivateRTE v2 post-quantique.")
                        .font(.system(size: 13))
                        .foregroundStyle(ChatMePalette.secondaryText(for: colorScheme))
                        .lineSpacing(3)
                }
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(ChatMePalette.cardBackground(for: colorScheme))
                )
            }
            .padding(16)
        }
        .background(ChatMePalette.screenBackground(for: colorScheme).ignoresSafeArea())
        .navigationTitle("Mises à jour")
        .navigationBarTitleDisplayMode(.inline)
    }
}
