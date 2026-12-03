import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins
#endif

// MARK: -Filtres Caméra Temps Réel & Studio Couleur (`ChatMeCoreImageFilters`)

public enum ChatMeCameraFilterPreset: String, CaseIterable, Identifiable, Sendable {
    case none = "none"
    case film = "film"
    case vhs = "vhs"
    case neon = "neon"
    case cinema = "cinema"
    case mono = "mono"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "Naturel"
        case .film: return "Argentique"
        case .vhs: return "VHS 90s"
        case .neon: return "Néon"
        case .cinema: return "Cinéma"
        case .mono: return "Noir & Blanc"
        }
    }

    public var icon: String {
        switch self {
        case .none: return "camera.aperture"
        case .film: return "film"
        case .vhs: return "sparkles.tv"
        case .neon: return "bolt.fill"
        case .cinema: return "theatermasks.fill"
        case .mono: return "circle.lefthalf.filled"
        }
    }

    public var tintOverlay: Color {
        switch self {
        case .none: return .clear
        case .film: return Color(chatMeHex: "#F59E0B").opacity(0.14)
        case .vhs: return Color(chatMeHex: "#EC4899").opacity(0.16)
        case .neon: return Color(chatMeHex: "#00C9B1").opacity(0.18)
        case .cinema: return Color(chatMeHex: "#0EA5E9").opacity(0.15)
        case .mono: return Color.black.opacity(0.24)
        }
    }

    #if canImport(UIKit)
    public func apply(to image: UIImage) -> UIImage {
        guard self != .none, let cg = image.cgImage else { return image }
        let ciInput = CIImage(cgImage: cg)
        let context = CIContext(options: nil)
        let output: CIImage?

        switch self {
        case .none:
            return image
        case .film:
            let f = CIFilter.photoEffectTransfer()
            f.inputImage = ciInput
            output = f.outputImage
        case .vhs:
            let f = CIFilter.photoEffectInstant()
            f.inputImage = ciInput
            output = f.outputImage
        case .neon:
            let f = CIFilter.colorControls()
            f.inputImage = ciInput
            f.saturation = 1.45
            f.contrast = 1.15
            output = f.outputImage
        case .cinema:
            let f = CIFilter.photoEffectChrome()
            f.inputImage = ciInput
            output = f.outputImage
        case .mono:
            let f = CIFilter.photoEffectNoir()
            f.inputImage = ciInput
            output = f.outputImage
        }

        guard let out = output, let outCG = context.createCGImage(out, from: out.extent) else {
            return image
        }
        return UIImage(cgImage: outCG, scale: image.scale, orientation: image.imageOrientation)
    }
    #endif
}

// MARK: - Actions ViewModel Wave 6 (`ChatMe 2026.12.4` — 20 Fonctions Social + 15 Reddit)

extension ChatMeViewModel {

    // MARK: 1. Profil Vitrine Bento, Abonnements Suivre/Abonnés, Amis proches, Cadres & Note 24h musicale

    public func updateBentoProfile(
        bannerUrl: String? = nil,
        bannerTheme: String? = nil,
        websiteUrl: String? = nil,
        avatarFrame: String? = nil,
        avatar3d: ChatMeAvatar3DConfig? = nil,
        pinnedPostIds: [Int]? = nil,
        noteText: String? = nil,
        noteMusicTitle: String? = nil,
        noteMusicArtist: String? = nil,
        noteCity: String? = nil,
        noteAudience: String? = nil
    ) async {
        var body: [String: Any] = [:]
        if let bannerUrl { body["bannerUrl"] = bannerUrl }
        if let bannerTheme { body["bannerTheme"] = bannerTheme }
        if let websiteUrl { body["websiteUrl"] = websiteUrl }
        if let avatarFrame { body["avatarFrame"] = avatarFrame }
        if let pinnedPostIds { body["pinnedPostIds"] = pinnedPostIds }
        if let noteText { body["noteText"] = noteText }
        if let noteMusicTitle { body["noteMusicTitle"] = noteMusicTitle }
        if let noteMusicArtist { body["noteMusicArtist"] = noteMusicArtist }
        if let noteCity { body["noteCity"] = noteCity }
        if let noteAudience { body["noteAudience"] = noteAudience }
        if let avatar3d {
            body["avatar3d"] = [
                "skinHex": avatar3d.skinHex,
                "hairStyle": avatar3d.hairStyle,
                "hairHex": avatar3d.hairHex,
                "outfitHex": avatar3d.outfitHex,
                "accessory": avatar3d.accessory,
                "expressionEmoji": avatar3d.expressionEmoji,
                "bgHex": avatar3d.bgHex
            ]
        }

        if let res: ChatMeBentoProfileResponse = try? await api.postJSON("/profile/bento", body: body),
           let updatedMe = res.me {
            self.me = updatedMe
            ChatMeHaptics.success()
            showToast("Vitrine & profil mis à jour")
        }
    }

    public func uploadProfileBanner(imageData: Data) async {
        do {
            let up = try await api.uploadMediaMultipart(
                fileData: imageData,
                fileName: "banner_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            if let url = up.mediaUrl, !url.isEmpty {
                await updateBentoProfile(bannerUrl: url)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func toggleFollowUser(userId: Int) async -> ChatMeUser? {
        guard userId > 0, userId != me.id else { return nil }
        ChatMeHaptics.light()
        if let res: ChatMeFollowResponse = try? await api.postJSON("/users/\(userId)/follow", body: [:]),
           res.ok {
            let nowFollowing = res.following ?? false
            for idx in feedPosts.indices where feedPosts[idx].author?.id == userId {
                feedPosts[idx].author?.isFollowedByMe = nowFollowing
            }
            for idx in contacts.indices where contacts[idx].id == userId {
                contacts[idx].isFollowedByMe = nowFollowing
            }
            showToast(nowFollowing ? "Abonnement activé" : "Abonnement retiré")
            return res.profile
        }
        return nil
    }

    public func reloadCloseFriends() async {
        if let res: ChatMeCloseFriendsResponse = try? await api.getJSON("/social/close-friends"),
           let list = res.closeFriends {
            self.closeFriends = list
        }
    }

    public func toggleCloseFriend(userId: Int) async {
        ChatMeHaptics.light()
        if let res: ChatMeCloseFriendsResponse = try? await api.postJSON("/social/close-friends/\(userId)/toggle", body: [:]),
           let list = res.closeFriends {
            self.closeFriends = list
            showToast("Cercle Amis proches mis à jour")
        }
    }

    // MARK: 2. Flammes Streaks, Planète d'Amitié, Souvenirs / Wrapped & Statistiques Créateur

    public func reloadStreaksPlanet() async {
        if let res: ChatMeStreaksPlanetResponse = try? await api.getJSON("/social/streaks-planet") {
            self.streaksPlanet = res
        }
    }

    public func fetchMemoriesAndWrapped() async -> ChatMeMemoriesWrapped? {
        try? await api.getJSON("/social/memories-wrapped")
    }

    public func fetchCreatorAnalytics() async -> ChatMeCreatorAnalytics? {
        try? await api.getJSON("/social/creator-analytics")
    }

    // MARK: 3. « ChatMe Clips » (Reels / TikTok vertical + Duo / Remix)

    public func reloadClips() async {
        if let res: ChatMeClipsResponse = try? await api.getJSON("/clips"),
           let list = res.clips {
            self.clips = list
        }
    }

    public func publishClip(
        videoData: Data,
        fileExtension: String = "mp4",
        mimeType: String = "video/mp4",
        caption: String,
        soundTitle: String,
        soundArtist: String,
        filterPreset: String,
        speedRate: Double,
        remixOfClipId: Int = 0,
        tags: [ChatMeProductTag] = [],
        placeLabel: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        isPublicMap: Bool = false
    ) async -> Bool {
        do {
            let uploaded = try await api.uploadMediaMultipart(
                fileData: videoData,
                fileName: "clip_\(Int(Date().timeIntervalSince1970)).\(fileExtension)",
                mimeType: mimeType
            )
            guard let videoUrl = uploaded.mediaUrl, !videoUrl.isEmpty else { return false }

            let tagsDicts: [[String: Any]] = tags.map { t in
                [
                    "id": t.id,
                    "kind": t.kind,
                    "label": t.label,
                    "subtitle": t.subtitle,
                    "priceText": t.priceText,
                    "url": t.url,
                    "xPercent": t.xPercent,
                    "yPercent": t.yPercent
                ]
            }

            var body: [String: Any] = [
                "videoUrl": videoUrl,
                "caption": caption,
                "soundTitle": soundTitle,
                "soundArtist": soundArtist,
                "filterPreset": filterPreset,
                "speedRate": speedRate,
                "remixOfClipId": remixOfClipId,
                "tags": tagsDicts,
                "placeLabel": placeLabel,
                "isPublicMap": isPublicMap
            ]
            if let latitude { body["latitude"] = latitude }
            if let longitude { body["longitude"] = longitude }

            let res: ChatMeClipsResponse = try await api.postJSON("/clips", body: body)
            if res.ok {
                if let list = res.clips {
                    self.clips = list
                }
                if isPublicMap { await reloadMapMoments() }
                ChatMeHaptics.success()
                showToast("Clip publié dans ChatMe Clips !")
                return true
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func toggleClipLike(clipId: Int) async {
        ChatMeHaptics.light()
        if let idx = clips.firstIndex(where: { $0.id == clipId }) {
            let wasLiked = clips[idx].likedByMe
            clips[idx].likedByMe = !wasLiked
            clips[idx].likesCount = max(0, clips[idx].likesCount + (wasLiked ? -1 : 1))
        }
        if let res: ChatMeClipsResponse = try? await api.postJSON("/clips/\(clipId)/like", body: [:]),
           let updated = res.clip,
           let idx = clips.firstIndex(where: { $0.id == clipId }) {
            clips[idx] = updated
        }
    }

    public func addClipComment(clipId: Int, text: String) async {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        if let res: ChatMeClipsResponse = try? await api.postJSON("/clips/\(clipId)/comments", body: ["body": clean]),
           let updated = res.clip,
           let idx = clips.firstIndex(where: { $0.id == clipId }) {
            clips[idx] = updated
            ChatMeHaptics.light()
        }
    }

    // MARK: 4. Défi Quotidien « Instant Live » (BeReal Double Caméra)

    public func reloadInstantLive() async {
        if let st: ChatMeInstantLiveState = try? await api.getJSON("/instant-live") {
            self.instantLiveState = st
        }
    }

    public func publishInstantLive(
        backImageData: Data,
        frontImageData: Data?,
        caption: String,
        cityLabel: String
    ) async -> Bool {
        do {
            let upBack = try await api.uploadMediaMultipart(
                fileData: backImageData,
                fileName: "instant_back_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            guard let backUrl = upBack.mediaUrl, !backUrl.isEmpty else { return false }

            var frontUrl = ""
            if let frontImageData {
                let upFront = try await api.uploadMediaMultipart(
                    fileData: frontImageData,
                    fileName: "instant_front_\(Int(Date().timeIntervalSince1970)).jpg",
                    mimeType: "image/jpeg"
                )
                frontUrl = upFront.mediaUrl ?? ""
            }

            let st: ChatMeInstantLiveState = try await api.postJSON("/instant-live", body: [
                "backMediaUrl": backUrl,
                "frontMediaUrl": frontUrl,
                "caption": caption,
                "cityLabel": cityLabel
            ])
            if st.ok {
                self.instantLiveState = st
                ChatMeHaptics.success()
                showToast("Instant Live publié — les Instants de vos amis sont déverrouillés !")
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func reactInstantLive(instantId: Int, emoji: String, selfieImageData: Data? = nil) async {
        var selfieUrl = ""
        if let selfieImageData,
           let up = try? await api.uploadMediaMultipart(
               fileData: selfieImageData,
               fileName: "instant_react_\(Int(Date().timeIntervalSince1970)).jpg",
               mimeType: "image/jpeg"
           ) {
            selfieUrl = up.mediaUrl ?? ""
        }
        if let st: ChatMeInstantLiveState = try? await api.postJSON("/instant-live/\(instantId)/react", body: [
            "emoji": emoji,
            "selfieUrl": selfieUrl
        ]) {
            self.instantLiveState = st
            ChatMeHaptics.light()
        }
    }

    // MARK: 5. Boîtes à Questions Anonymes Story, Albums Photodump, Lives Spaces, Moments Carte & Selfie Réactions

    public func submitStoryQuestion(storyId: Int, questionText: String, isAnonymous: Bool) async -> Bool {
        let clean = questionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        if let res: ChatMeStoryQuestionsResponse = try? await api.postJSON("/stories/\(storyId)/questions", body: [
            "questionText": clean,
            "isAnonymous": isAnonymous
        ]), res.ok {
            ChatMeHaptics.success()
            showToast(isAnonymous ? "Question envoyée anonymement !" : "Question envoyée !")
            return true
        }
        return false
    }

    public func reloadStoryQuestionsInbox() async {
        if let res: ChatMeStoryQuestionsResponse = try? await api.getJSON("/stories/questions/inbox"),
           let q = res.questions {
            self.storyQuestionsInbox = q
        }
    }

    public func answerAndShareStoryQuestion(questionId: Int, answerText: String) async {
        if let res: ChatMeStoryQuestionsResponse = try? await api.postJSON("/stories/questions/\(questionId)/answer", body: [
            "answerText": answerText
        ]), res.ok {
            if let q = res.questions { self.storyQuestionsInbox = q }
            if let st = res.stories { self.stories = st }
            ChatMeHaptics.success()
            showToast("Réponse partagée en Story !")
        }
    }

    public func reloadCollabAlbums() async {
        if let res: ChatMeCollabAlbumsResponse = try? await api.getJSON("/collab-albums"),
           let al = res.albums {
            self.collabAlbums = al
        }
    }

    public func createCollabAlbum(title: String, description: String, coverEmoji: String, memberIds: [Int]) async {
        if let res: ChatMeCollabAlbumsResponse = try? await api.postJSON("/collab-albums", body: [
            "title": title,
            "description": description,
            "coverEmoji": coverEmoji,
            "memberIds": memberIds
        ]), let al = res.albums {
            self.collabAlbums = al
            ChatMeHaptics.success()
            showToast("Album collaboratif créé")
        }
    }

    public func addPhotoToCollabAlbum(albumId: Int, imageData: Data, caption: String) async {
        do {
            let up = try await api.uploadMediaMultipart(
                fileData: imageData,
                fileName: "photodump_\(albumId)_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            guard let url = up.mediaUrl, !url.isEmpty else { return }
            if let res: ChatMeCollabAlbumsResponse = try? await api.postJSON("/collab-albums/\(albumId)/items", body: [
                "mediaUrl": url,
                "mediaKind": "image",
                "caption": caption
            ]), let al = res.albums {
                self.collabAlbums = al
                ChatMeHaptics.success()
                showToast("Photo ajoutée au Photodump")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func reloadLiveRooms() async {
        if let res: ChatMeLiveRoomsResponse = try? await api.getJSON("/live-rooms"),
           let rms = res.rooms {
            self.liveRooms = rms
        }
    }

    public func startLiveRoom(title: String, topicTag: String, mode: String) async -> ChatMeLiveRoom? {
        if let res: ChatMeLiveRoomsResponse = try? await api.postJSON("/live-rooms/start", body: [
            "title": title,
            "topicTag": topicTag,
            "mode": mode
        ]) {
            if let rms = res.rooms { self.liveRooms = rms }
            ChatMeHaptics.success()
            return res.room
        }
        return nil
    }

    public func interactLiveRoom(
        roomId: String,
        action: String,
        targetUserId: Int? = nil,
        messageBody: String? = nil,
        giftEmoji: String? = nil
    ) async -> ChatMeLiveRoom? {
        var body: [String: Any] = ["action": action]
        if let targetUserId { body["targetUserId"] = targetUserId }
        if let messageBody { body["messageBody"] = messageBody }
        if let giftEmoji { body["giftEmoji"] = giftEmoji }
        if let res: ChatMeLiveRoomsResponse = try? await api.postJSON("/live-rooms/\(roomId)/interact", body: body) {
            if let rms = res.rooms { self.liveRooms = rms }
            return res.room
        }
        return nil
    }

    public func reloadMapMoments() async {
        if let res: ChatMeMapMomentsResponse = try? await api.getJSON("/social/map-moments"),
           let mm = res.moments {
            self.mapMoments = mm
        }
    }

    public func sendCameraSelfieReaction(targetType: String, targetId: Int, imageData: Data, caption: String) async -> [ChatMeCameraSelfieReaction] {
        do {
            let up = try await api.uploadMediaMultipart(
                fileData: imageData,
                fileName: "camreact_\(targetId)_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            guard let url = up.mediaUrl, !url.isEmpty else { return [] }
            let res: ChatMeCameraReactionsResponse = try await api.postJSON("/social/camera-reactions", body: [
                "targetType": targetType,
                "targetId": targetId,
                "mediaUrl": url,
                "isVideo": false,
                "caption": caption
            ])
            ChatMeHaptics.success()
            showToast("Réaction selfie envoyée !")
            return res.reactions ?? []
        } catch {
            showToast(error.localizedDescription)
            return []
        }
    }

    public func fetchCameraSelfieReactions(targetType: String, targetId: Int) async -> [ChatMeCameraSelfieReaction] {
        if let res: ChatMeCameraReactionsResponse = try? await api.getJSON("/social/camera-reactions/\(targetType)/\(targetId)") {
            return res.reactions ?? []
        }
        return []
    }

    // MARK: 6. Communautés Reddit (`c/...`), Votes, Karma, Arborescence, Awards, AutoMod, Wiki & Custom Feeds

    public func reloadCommunities(query: String = "") async {
        var qi: [URLQueryItem] = []
        if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            qi.append(URLQueryItem(name: "q", value: query))
        }
        if let res: ChatMeCommunitiesResponse = try? await api.getJSON("/communities", queryItems: qi),
           let list = res.communities {
            self.communities = list
        }
    }

    public func createCommunity(
        slug: String,
        title: String,
        description: String,
        iconEmoji: String,
        bannerHex: String,
        rules: [String],
        flairs: [String],
        allowAnonymous: Bool,
        isPrivate: Bool = false
    ) async -> ChatMeCommunity? {
        do {
            let res: ChatMeCommunitiesResponse = try await api.postJSON("/communities", body: [
                "slug": slug,
                "title": title,
                "description": description,
                "iconEmoji": iconEmoji,
                "bannerHex": bannerHex,
                "rules": rules,
                "flairs": flairs,
                "allowAnonymous": allowAnonymous,
                "isPrivate": isPrivate
            ])
            if res.ok {
                if let list = res.communities { self.communities = list }
                ChatMeHaptics.success()
                showToast(isPrivate ? "Communauté sur invitation créée !" : "Communauté créée avec succès !")
                return res.community
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func joinCommunityByInviteCode(_ rawCode: String) async -> ChatMeCommunity? {
        let clean = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return nil }
        do {
            let res: ChatMeCommunitiesResponse = try await api.postJSON("/communities/join-by-code", body: [
                "inviteCode": clean
            ])
            if res.ok {
                if let list = res.communities { self.communities = list }
                ChatMeHaptics.success()
                showToast("Communauté débloquée et rejointe !")
                return res.community
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func regenerateCommunityInviteCode(communityId: Int, isPrivate: Bool = true) async -> ChatMeCommunity? {
        if let res: ChatMeCommunitiesResponse = try? await api.postJSON("/communities/\(communityId)/invite-code", body: [
            "isPrivate": isPrivate
        ]), res.ok {
            if let list = res.communities { self.communities = list }
            ChatMeHaptics.success()
            showToast(isPrivate ? "Nouveau code d'invitation généré" : "Communauté rendue publique")
            return res.community
        }
        return nil
    }

    // MARK: Salons Vocaux Publics Persistants des Communautés & Profil Cenelis Games Hub

    public func createCommunityVoiceChannel(
        communityId: Int,
        name: String,
        topic: String,
        iconEmoji: String
    ) async -> ChatMeCommunityVoiceChannel? {
        do {
            let res: ChatMeCommunityVoiceChannelResponse = try await api.postJSON("/communities/\(communityId)/voice-channels", body: [
                "name": name,
                "topic": topic,
                "iconEmoji": iconEmoji
            ])
            if res.ok {
                if let list = res.communities { self.communities = list }
                ChatMeHaptics.success()
                showToast("Salon vocal créé !")
                return res.channel
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func joinCommunityVoiceChannel(communityId: Int, channel: ChatMeCommunityVoiceChannel) async {
        guard activeCall == nil else {
            showToast("Terminez d'abord votre appel téléphonique en cours.")
            return
        }

        if let prev = activeCommunityVoiceChannel, prev.id != channel.id {
            await api.postFireAndForget("/communities/\(prev.communityId)/voice-channels/\(prev.id)/leave", body: [:])
        }

        do {
            let res: ChatMeCommunityVoiceChannelResponse = try await api.postJSON("/communities/\(communityId)/voice-channels/\(channel.id)/join", body: [:])
            if res.ok {
                if let list = res.communities { self.communities = list }
                let joined = res.channel ?? channel
                self.activeCommunityVoiceChannel = joined

                let roomCall = ChatMeCallRecord(
                    id: "cmcvc-\(joined.id)",
                    conversationId: 0,
                    peer: ChatMeUser(displayName: joined.name),
                    caller: nil,
                    callee: nil,
                    isOutgoing: true,
                    isVideo: false,
                    status: "connected",
                    visioRoomCode: joined.visioRoomCode,
                    visioRelayWsUrl: joined.visioRelayWsUrl,
                    startedAtUtc: ISO8601DateFormatter().string(from: Date()),
                    durationSeconds: 0
                )
                ChatMeVisioCallEngine.shared.connectIfNeeded(
                    for: roomCall,
                    muted: false,
                    speakerOn: true,
                    videoEnabled: false,
                    frontCamera: true
                )
                ChatMeHaptics.medium()
                showToast("Connecté au salon \(joined.iconEmoji) \(joined.name)")
            } else if let err = res.error {
                showToast(err)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func leaveActiveCommunityVoiceChannel() async {
        guard let cur = activeCommunityVoiceChannel else { return }
        self.activeCommunityVoiceChannel = nil
        if activeCall == nil {
            ChatMeVisioCallEngine.shared.disconnect()
        }
        if let res: ChatMeCommunityVoiceChannelResponse = try? await api.postJSON("/communities/\(cur.communityId)/voice-channels/\(cur.id)/leave", body: [:]),
           let list = res.communities {
            self.communities = list
        }
        ChatMeHaptics.light()
    }

    public func deleteCommunityVoiceChannel(communityId: Int, channelId: Int) async {
        if activeCommunityVoiceChannel?.id == channelId {
            await leaveActiveCommunityVoiceChannel()
        }
        if let res: ChatMeCommunityVoiceChannelResponse = try? await api.deleteJSON("/communities/\(communityId)/voice-channels/\(channelId)"),
           res.ok, let list = res.communities {
            self.communities = list
            ChatMeHaptics.light()
            showToast("Salon vocal supprimé")
        }
    }

    public func checkGamerHandleAvailability(_ handle: String) async -> (available: Bool, cleanHandle: String, error: String?) {
        let clean = handle.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "@", with: "")
        guard clean.count >= 3 else {
            return (false, clean, "Choisissez au moins 3 caractères.")
        }
        if let res: ChatMeGamerHandleCheckResponse = try? await api.getJSON("/gamer-hub/check-handle", queryItems: [
            URLQueryItem(name: "handle", value: clean)
        ]), res.ok {
            return (res.available, res.cleanHandle ?? clean, res.error)
        }
        return (true, clean, nil)
    }

    public func upsertGamerHubProfile(
        gamerHandle: String,
        displayName: String,
        bannerColor: String,
        bio: String,
        statusText: String,
        gamerMotto: String,
        playstyleTag: String,
        platforms: [String],
        favoriteGenres: [String],
        favoriteGames: [String],
        claimFreeLisLife: Bool = true
    ) async -> Bool {
        do {
            let res: ChatMeGamerHubUpsertResponse = try await api.postJSON("/gamer-hub/upsert", body: [
                "gamerHandle": gamerHandle,
                "displayName": displayName,
                "bannerColor": bannerColor,
                "bio": bio,
                "statusText": statusText,
                "gamerMotto": gamerMotto,
                "playstyleTag": playstyleTag,
                "platforms": platforms,
                "favoriteGenres": favoriteGenres,
                "favoriteGames": favoriteGames,
                "claimFreeLisLife": claimFreeLisLife
            ])
            if res.ok {
                if let updatedMe = res.me {
                    self.me = updatedMe
                }
                ChatMeHaptics.success()
                showToast("Profil Cenelis Games Hub enregistré !")
                return true
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func toggleJoinCommunity(communityId: Int, memberFlair: String? = nil, flairColor: String? = nil) async -> ChatMeCommunity? {
        var body: [String: Any] = [:]
        if let memberFlair { body["memberFlair"] = memberFlair }
        if let flairColor { body["flairColor"] = flairColor }
        if let res: ChatMeCommunitiesResponse = try? await api.postJSON("/communities/\(communityId)/join", body: body) {
            if let list = res.communities { self.communities = list }
            ChatMeHaptics.light()
            return res.community
        }
        return nil
    }

    public func updateCommunitySettingsAndWiki(
        communityId: Int,
        automodKeywords: [String]? = nil,
        minKarmaToPost: Int? = nil,
        allowAnonymous: Bool? = nil,
        wikiTitle: String? = nil,
        wikiMarkdown: String? = nil
    ) async -> ChatMeCommunity? {
        var body: [String: Any] = [:]
        if let automodKeywords { body["automodKeywords"] = automodKeywords }
        if let minKarmaToPost { body["minKarmaToPost"] = minKarmaToPost }
        if let allowAnonymous { body["allowAnonymous"] = allowAnonymous }
        if let wikiTitle { body["wikiTitle"] = wikiTitle }
        if let wikiMarkdown { body["wikiMarkdown"] = wikiMarkdown }
        if let res: ChatMeCommunitiesResponse = try? await api.postJSON("/communities/\(communityId)/settings", body: body),
           res.ok {
            if let list = res.communities { self.communities = list }
            ChatMeHaptics.success()
            showToast("Paramètres & Wiki mis à jour")
            return res.community
        }
        return nil
    }

    public func reloadCustomFeeds() async {
        if let res: ChatMeCustomFeedsResponse = try? await api.getJSON("/custom-feeds"),
           let cf = res.customFeeds {
            self.customFeeds = cf
        }
    }

    public func createCustomFeed(name: String, iconEmoji: String, communityIds: [Int], isPublic: Bool) async {
        if let res: ChatMeCustomFeedsResponse = try? await api.postJSON("/custom-feeds", body: [
            "name": name,
            "iconEmoji": iconEmoji,
            "communityIds": communityIds,
            "isPublic": isPublic
        ]), let cf = res.customFeeds {
            self.customFeeds = cf
            ChatMeHaptics.success()
            showToast("Flux personnalisé enregistré")
        }
    }

    public func reloadDiscoverFeed(
        mode: String? = nil,
        sort: String? = nil,
        topWindow: String? = nil,
        communityId: Int? = nil,
        customFeedId: Int? = nil,
        flair: String? = nil,
        hashtag: String? = nil,
        modQueueOnly: Bool = false
    ) async -> [ChatMeFeedPost] {
        let resolvedMode = mode ?? activeDiscoverMode
        let resolvedSort = sort ?? activeRedditSort
        let resolvedTop = topWindow ?? activeTopWindow
        let resolvedTag = hashtag ?? activeHashtagFilter

        var qi: [URLQueryItem] = [
            URLQueryItem(name: "mode", value: resolvedMode),
            URLQueryItem(name: "sort", value: resolvedSort),
            URLQueryItem(name: "topWindow", value: resolvedTop)
        ]
        if let communityId, communityId > 0 {
            qi.append(URLQueryItem(name: "communityId", value: "\(communityId)"))
        }
        if let customFeedId, customFeedId > 0 {
            qi.append(URLQueryItem(name: "customFeedId", value: "\(customFeedId)"))
        }
        if let flair, !flair.isEmpty {
            qi.append(URLQueryItem(name: "flair", value: flair))
        }
        if let resolvedTag, !resolvedTag.isEmpty {
            qi.append(URLQueryItem(name: "hashtag", value: resolvedTag))
        }
        if modQueueOnly {
            qi.append(URLQueryItem(name: "modQueueOnly", value: "1"))
        }

        if let res: ChatMeDiscoverFeedResponse = try? await api.getJSON("/feed/discover", queryItems: qi),
           let posts = res.posts {
            if let tags = res.trendingHashtags {
                self.trendingHashtags = tags
            }
            if communityId == nil && customFeedId == nil && !modQueueOnly {
                self.feedPosts = posts
            }
            return posts
        }
        return []
    }

    public func publishAdvancedSocialOrRedditPost(
        title: String = "",
        bodyText: String,
        imageData: Data? = nil,
        visibility: String = "everyone",
        communityId: Int = 0,
        postFlair: String = "",
        postFlairColor: String = "#1A66FF",
        isSpoiler: Bool = false,
        isAma: Bool = false,
        amaRole: String = "",
        isMegathread: Bool = false,
        isAnonymous: Bool = false,
        repostOfPostId: Int = 0,
        crosspostOfPostId: Int = 0,
        threadContinuationBodies: [String] = [],
        tags: [ChatMeProductTag] = [],
        filterPreset: String = "none"
    ) async -> ChatMeFeedPost? {
        do {
            var mediaUrl = ""
            var mediaMime = ""
            if let imageData {
                let up = try await api.uploadMediaMultipart(
                    fileData: imageData,
                    fileName: "socialpost_\(Int(Date().timeIntervalSince1970)).jpg",
                    mimeType: "image/jpeg"
                )
                mediaUrl = up.mediaUrl ?? ""
                mediaMime = "image/jpeg"
            }

            let tagsDicts: [[String: Any]] = tags.map { t in
                [
                    "id": t.id,
                    "kind": t.kind,
                    "label": t.label,
                    "subtitle": t.subtitle,
                    "priceText": t.priceText,
                    "url": t.url,
                    "xPercent": t.xPercent,
                    "yPercent": t.yPercent
                ]
            }

            let payload: [String: Any] = [
                "title": title,
                "body": bodyText,
                "mediaUrl": mediaUrl,
                "mediaMime": mediaMime,
                "visibility": visibility,
                "communityId": communityId,
                "postFlair": postFlair,
                "postFlairColor": postFlairColor,
                "isSpoiler": isSpoiler,
                "isAma": isAma,
                "amaRole": amaRole,
                "isMegathread": isMegathread,
                "isAnonymous": isAnonymous,
                "repostOfPostId": repostOfPostId,
                "crosspostOfPostId": crosspostOfPostId,
                "threadContinuationBodies": threadContinuationBodies,
                "tags": tagsDicts,
                "filterPreset": filterPreset
            ]

            let res: ChatMeFeedResponse = try await api.postJSON("/feed/advanced", body: payload)
            if res.ok {
                if communityId == 0, let posts = res.posts {
                    self.feedPosts = posts
                } else if let created = res.post, !feedPosts.contains(where: { $0.id == created.id }) {
                    feedPosts.insert(created, at: 0)
                }
                ChatMeHaptics.success()
                showToast(res.notice ?? "Publication envoyée !")
                return res.post
            }
            if let err = res.error { showToast(err) }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func voteFeedPost(postId: Int, vote: Int) async -> ChatMeFeedPost? {
        ChatMeHaptics.light()
        if let idx = feedPosts.firstIndex(where: { $0.id == postId }) {
            let prev = feedPosts[idx].myVote
            let next = (prev == vote) ? 0 : vote
            feedPosts[idx].myVote = next
            feedPosts[idx].voteScore += (next - prev)
        }
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/\(postId)/vote", body: ["vote": vote]),
           let updated = res.post {
            replacePostInMemory(updated)
            return updated
        }
        return nil
    }

    public func addNestedComment(postId: Int, bodyText: String, parentCommentId: Int = 0, isAnonymous: Bool = false) async -> ChatMeFeedPost? {
        let clean = bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/\(postId)/comments/nested", body: [
            "body": clean,
            "parentCommentId": parentCommentId,
            "isAnonymous": isAnonymous
        ]), let updated = res.post {
            replacePostInMemory(updated)
            ChatMeHaptics.light()
            return updated
        }
        return nil
    }

    public func voteFeedComment(commentId: Int, vote: Int) async -> ChatMeFeedPost? {
        ChatMeHaptics.light()
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/comments/\(commentId)/vote", body: ["vote": vote]),
           let updated = res.post {
            replacePostInMemory(updated)
            return updated
        }
        return nil
    }

    public func givePostOrCommentAward(targetType: String, targetId: Int, awardCode: String) async -> ChatMeFeedPost? {
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/awards", body: [
            "targetType": targetType,
            "targetId": targetId,
            "awardCode": awardCode
        ]), let updated = res.post {
            replacePostInMemory(updated)
            ChatMeHaptics.success()
            showToast("Récompense (Award) attribuée !")
            return updated
        }
        return nil
    }

    public func moderateCommunityPost(postId: Int, action: String, acceptedCommentId: Int? = nil) async -> ChatMeFeedPost? {
        var body: [String: Any] = ["action": action]
        if let acceptedCommentId { body["acceptedCommentId"] = acceptedCommentId }
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/\(postId)/moderate", body: body),
           let updated = res.post {
            if action == "remove" {
                feedPosts.removeAll { $0.id == postId }
            } else {
                replacePostInMemory(updated)
            }
            ChatMeHaptics.success()
            return updated
        }
        return nil
    }

    public func sharePostToConversation(postId: Int, conversationId: Int) async {
        if let res: ChatMeSharePostResponse = try? await api.postJSON("/feed/\(postId)/share-to-chat", body: [
            "conversationId": conversationId
        ]), res.ok {
            ChatMeHaptics.success()
            showToast("Partagé dans la discussion !")
        }
    }

    private func replacePostInMemory(_ updated: ChatMeFeedPost) {
        if let idx = feedPosts.firstIndex(where: { $0.id == updated.id }) {
            feedPosts[idx] = updated
        }
    }
}
