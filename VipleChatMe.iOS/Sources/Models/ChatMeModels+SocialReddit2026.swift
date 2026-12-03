import Foundation

// MARK: - Modèles Wave 6 (`ChatMe 2026.12.4`) : 20 Nouveautés Réseau Social + 15 Nouveautés Reddit (`ChatMeModels+SocialReddit2026.swift`)

public struct ChatMeStreakOrbit: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { peer.id }
    public var rank: Int
    public var peer: ChatMeUser
    public var streakDays: Int
    public var shieldsLeft: Int
    public var interactionScore: Int
    public var planetLabel: String
    public var lastDayKey: String

    enum CodingKeys: String, CodingKey {
        case rank, peer, streakDays, shieldsLeft, interactionScore, planetLabel, lastDayKey
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rank = try c.decodeIfPresent(Int.self, forKey: .rank) ?? 1
        peer = try c.decodeIfPresent(ChatMeUser.self, forKey: .peer) ?? ChatMeUser()
        streakDays = try c.decodeIfPresent(Int.self, forKey: .streakDays) ?? 1
        shieldsLeft = try c.decodeIfPresent(Int.self, forKey: .shieldsLeft) ?? 2
        interactionScore = try c.decodeIfPresent(Int.self, forKey: .interactionScore) ?? 1
        planetLabel = try c.decodeIfPresent(String.self, forKey: .planetLabel) ?? "✨ Orbite"
        lastDayKey = try c.decodeIfPresent(String.self, forKey: .lastDayKey) ?? ""
    }
}

public struct ChatMeStreaksPlanetResponse: Codable, Hashable, Sendable {
    public var ok: Bool
    public var bestStreakDays: Int
    public var activeFlamesCount: Int
    public var orbits: [ChatMeStreakOrbit]

    public init(ok: Bool = true, bestStreakDays: Int = 0, activeFlamesCount: Int = 0, orbits: [ChatMeStreakOrbit] = []) {
        self.ok = ok
        self.bestStreakDays = bestStreakDays
        self.activeFlamesCount = activeFlamesCount
        self.orbits = orbits
    }

    enum CodingKeys: String, CodingKey {
        case ok, bestStreakDays, activeFlamesCount, orbits
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? true
        bestStreakDays = try c.decodeIfPresent(Int.self, forKey: .bestStreakDays) ?? 0
        activeFlamesCount = try c.decodeIfPresent(Int.self, forKey: .activeFlamesCount) ?? 0
        orbits = try c.decodeIfPresent([ChatMeStreakOrbit].self, forKey: .orbits) ?? []
    }
}

public struct ChatMeClipComment: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var author: ChatMeUser?
    public var body: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, author, body, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeClipItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var author: ChatMeUser?
    public var videoUrl: String
    public var thumbUrl: String
    public var caption: String
    public var soundTitle: String
    public var soundArtist: String
    public var filterPreset: String
    public var speedRate: Double
    public var remixOfClipId: Int
    public var remixVideoUrl: String
    public var remixAuthorHandle: String
    public var tags: [ChatMeProductTag]
    public var placeLabel: String
    public var latitude: Double?
    public var longitude: Double?
    public var likesCount: Int
    public var likedByMe: Bool
    public var commentsCount: Int
    public var comments: [ChatMeClipComment]
    public var viewsCount: Int
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, author, videoUrl, thumbUrl, caption, soundTitle, soundArtist
        case filterPreset, speedRate, remixOfClipId, remixVideoUrl, remixAuthorHandle
        case tags, placeLabel, latitude, longitude
        case likesCount, likedByMe, commentsCount, comments, viewsCount, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        videoUrl = try c.decodeIfPresent(String.self, forKey: .videoUrl) ?? ""
        thumbUrl = try c.decodeIfPresent(String.self, forKey: .thumbUrl) ?? ""
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        soundTitle = try c.decodeIfPresent(String.self, forKey: .soundTitle) ?? "Son original"
        soundArtist = try c.decodeIfPresent(String.self, forKey: .soundArtist) ?? ""
        filterPreset = try c.decodeIfPresent(String.self, forKey: .filterPreset) ?? "none"
        speedRate = try c.decodeIfPresent(Double.self, forKey: .speedRate) ?? 1.0
        remixOfClipId = try c.decodeIfPresent(Int.self, forKey: .remixOfClipId) ?? 0
        remixVideoUrl = try c.decodeIfPresent(String.self, forKey: .remixVideoUrl) ?? ""
        remixAuthorHandle = try c.decodeIfPresent(String.self, forKey: .remixAuthorHandle) ?? ""
        tags = try c.decodeIfPresent([ChatMeProductTag].self, forKey: .tags) ?? []
        placeLabel = try c.decodeIfPresent(String.self, forKey: .placeLabel) ?? ""
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        likesCount = try c.decodeIfPresent(Int.self, forKey: .likesCount) ?? 0
        likedByMe = try c.decodeIfPresent(Bool.self, forKey: .likedByMe) ?? false
        commentsCount = try c.decodeIfPresent(Int.self, forKey: .commentsCount) ?? 0
        comments = try c.decodeIfPresent([ChatMeClipComment].self, forKey: .comments) ?? []
        viewsCount = try c.decodeIfPresent(Int.self, forKey: .viewsCount) ?? 1
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeClipsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var clip: ChatMeClipItem?
    public var clips: [ChatMeClipItem]?
}

public struct ChatMeInstantLiveReaction: Codable, Hashable, Sendable {
    public var user: ChatMeUser?
    public var emoji: String
    public var selfieUrl: String

    enum CodingKeys: String, CodingKey {
        case user, emoji, selfieUrl
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decodeIfPresent(ChatMeUser.self, forKey: .user)
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "🔥"
        selfieUrl = try c.decodeIfPresent(String.self, forKey: .selfieUrl) ?? ""
    }
}

public struct ChatMeInstantLiveItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var author: ChatMeUser?
    public var backMediaUrl: String
    public var frontMediaUrl: String
    public var isLockedUntilPost: Bool
    public var caption: String
    public var cityLabel: String
    public var lateMinutes: Int
    public var reactions: [ChatMeInstantLiveReaction]
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, author, backMediaUrl, frontMediaUrl, isLockedUntilPost
        case caption, cityLabel, lateMinutes, reactions, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        backMediaUrl = try c.decodeIfPresent(String.self, forKey: .backMediaUrl) ?? ""
        frontMediaUrl = try c.decodeIfPresent(String.self, forKey: .frontMediaUrl) ?? ""
        isLockedUntilPost = try c.decodeIfPresent(Bool.self, forKey: .isLockedUntilPost) ?? false
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        cityLabel = try c.decodeIfPresent(String.self, forKey: .cityLabel) ?? ""
        lateMinutes = try c.decodeIfPresent(Int.self, forKey: .lateMinutes) ?? 0
        reactions = try c.decodeIfPresent([ChatMeInstantLiveReaction].self, forKey: .reactions) ?? []
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeInstantLiveState: Codable, Hashable, Sendable {
    public var ok: Bool
    public var error: String?
    public var dayKey: String
    public var promptTriggeredAtUtc: String
    public var hasPostedToday: Bool
    public var items: [ChatMeInstantLiveItem]

    public init(
        ok: Bool = true,
        error: String? = nil,
        dayKey: String = "",
        promptTriggeredAtUtc: String = "",
        hasPostedToday: Bool = false,
        items: [ChatMeInstantLiveItem] = []
    ) {
        self.ok = ok
        self.error = error
        self.dayKey = dayKey
        self.promptTriggeredAtUtc = promptTriggeredAtUtc
        self.hasPostedToday = hasPostedToday
        self.items = items
    }

    enum CodingKeys: String, CodingKey {
        case ok, error, dayKey, promptTriggeredAtUtc, hasPostedToday, items
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? true
        error = try c.decodeIfPresent(String.self, forKey: .error)
        dayKey = try c.decodeIfPresent(String.self, forKey: .dayKey) ?? ""
        promptTriggeredAtUtc = try c.decodeIfPresent(String.self, forKey: .promptTriggeredAtUtc) ?? ""
        hasPostedToday = try c.decodeIfPresent(Bool.self, forKey: .hasPostedToday) ?? false
        items = try c.decodeIfPresent([ChatMeInstantLiveItem].self, forKey: .items) ?? []
    }
}

public struct ChatMeStoryQuestionItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var storyId: Int
    public var isAnonymous: Bool
    public var asker: ChatMeUser?
    public var questionText: String
    public var answerText: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, storyId, isAnonymous, asker, questionText, answerText, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        storyId = try c.decodeIfPresent(Int.self, forKey: .storyId) ?? 0
        isAnonymous = try c.decodeIfPresent(Bool.self, forKey: .isAnonymous) ?? true
        asker = try c.decodeIfPresent(ChatMeUser.self, forKey: .asker)
        questionText = try c.decodeIfPresent(String.self, forKey: .questionText) ?? ""
        answerText = try c.decodeIfPresent(String.self, forKey: .answerText) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeStoryQuestionsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var questions: [ChatMeStoryQuestionItem]?
    public var stories: [ChatMeStoryGroup]?
}

public struct ChatMeCollabAlbumItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var uploader: ChatMeUser?
    public var mediaUrl: String
    public var mediaKind: String
    public var caption: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, uploader, mediaUrl, mediaKind, caption, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        uploader = try c.decodeIfPresent(ChatMeUser.self, forKey: .uploader)
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        mediaKind = try c.decodeIfPresent(String.self, forKey: .mediaKind) ?? "image"
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCollabAlbum: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var owner: ChatMeUser?
    public var title: String
    public var description: String
    public var coverEmoji: String
    public var memberIds: [Int]
    public var items: [ChatMeCollabAlbumItem]
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, owner, title, description, coverEmoji, memberIds, items, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        owner = try c.decodeIfPresent(ChatMeUser.self, forKey: .owner)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Photodump"
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        coverEmoji = try c.decodeIfPresent(String.self, forKey: .coverEmoji) ?? "📸"
        memberIds = try c.decodeIfPresent([Int].self, forKey: .memberIds) ?? []
        items = try c.decodeIfPresent([ChatMeCollabAlbumItem].self, forKey: .items) ?? []
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCollabAlbumsResponse: Codable, Sendable {
    public var ok: Bool
    public var albums: [ChatMeCollabAlbum]?
}

public struct ChatMeLiveChatMessage: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var sender: ChatMeUser?
    public var body: String
    public var giftEmoji: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, sender, body, giftEmoji, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        sender = try c.decodeIfPresent(ChatMeUser.self, forKey: .sender)
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        giftEmoji = try c.decodeIfPresent(String.self, forKey: .giftEmoji) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeLiveRoom: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var host: ChatMeUser?
    public var title: String
    public var topicTag: String
    public var mode: String // "audio" | "video"
    public var visioRoomCode: String
    public var visioRelayWsUrl: String
    public var speakers: [ChatMeUser]
    public var raisedHands: [ChatMeUser]
    public var viewerCount: Int
    public var isHost: Bool
    public var isSpeaker: Bool
    public var messages: [ChatMeLiveChatMessage]
    public var startedAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, host, title, topicTag, mode, visioRoomCode, visioRelayWsUrl
        case speakers, raisedHands, viewerCount, isHost, isSpeaker, messages, startedAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        host = try c.decodeIfPresent(ChatMeUser.self, forKey: .host)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Salon Live"
        topicTag = try c.decodeIfPresent(String.self, forKey: .topicTag) ?? "En direct"
        mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "audio"
        visioRoomCode = try c.decodeIfPresent(String.self, forKey: .visioRoomCode) ?? ""
        visioRelayWsUrl = try c.decodeIfPresent(String.self, forKey: .visioRelayWsUrl) ?? ""
        speakers = try c.decodeIfPresent([ChatMeUser].self, forKey: .speakers) ?? []
        raisedHands = try c.decodeIfPresent([ChatMeUser].self, forKey: .raisedHands) ?? []
        viewerCount = try c.decodeIfPresent(Int.self, forKey: .viewerCount) ?? 1
        isHost = try c.decodeIfPresent(Bool.self, forKey: .isHost) ?? false
        isSpeaker = try c.decodeIfPresent(Bool.self, forKey: .isSpeaker) ?? false
        messages = try c.decodeIfPresent([ChatMeLiveChatMessage].self, forKey: .messages) ?? []
        startedAtUtc = try c.decodeIfPresent(String.self, forKey: .startedAtUtc) ?? ""
    }
}

public struct ChatMeLiveRoomsResponse: Codable, Sendable {
    public var ok: Bool
    public var room: ChatMeLiveRoom?
    public var rooms: [ChatMeLiveRoom]?
}

public struct ChatMeMapMoment: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var kind: String // "clip" | "story"
    public var author: ChatMeUser?
    public var mediaUrl: String
    public var caption: String
    public var placeLabel: String
    public var latitude: Double
    public var longitude: Double
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, kind, author, mediaUrl, caption, placeLabel, latitude, longitude, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "story"
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        placeLabel = try c.decodeIfPresent(String.self, forKey: .placeLabel) ?? "Autour d'ici"
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude) ?? 48.8566
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude) ?? 2.3522
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeMapMomentsResponse: Codable, Sendable {
    public var ok: Bool
    public var moments: [ChatMeMapMoment]?
}

public struct ChatMeArchivedStoryMemory: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var kind: String
    public var caption: String
    public var mediaUrl: String
    public var musicTitle: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, kind, caption, mediaUrl, musicTitle, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "image"
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        musicTitle = try c.decodeIfPresent(String.self, forKey: .musicTitle) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeMemoriesWrapped: Codable, Hashable, Sendable {
    public var ok: Bool
    public var year: Int
    public var messagesSent: Int
    public var storiesPublished: Int
    public var postsPublished: Int
    public var clipsPublished: Int
    public var totalKarma: Int
    public var bestStreakDays: Int
    public var favoriteMusic: String
    public var topFriend: ChatMeUser?
    public var memories: [ChatMeArchivedStoryMemory]

    enum CodingKeys: String, CodingKey {
        case ok, year, messagesSent, storiesPublished, postsPublished, clipsPublished
        case totalKarma, bestStreakDays, favoriteMusic, topFriend, memories
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? true
        year = try c.decodeIfPresent(Int.self, forKey: .year) ?? 2026
        messagesSent = try c.decodeIfPresent(Int.self, forKey: .messagesSent) ?? 0
        storiesPublished = try c.decodeIfPresent(Int.self, forKey: .storiesPublished) ?? 0
        postsPublished = try c.decodeIfPresent(Int.self, forKey: .postsPublished) ?? 0
        clipsPublished = try c.decodeIfPresent(Int.self, forKey: .clipsPublished) ?? 0
        totalKarma = try c.decodeIfPresent(Int.self, forKey: .totalKarma) ?? 0
        bestStreakDays = try c.decodeIfPresent(Int.self, forKey: .bestStreakDays) ?? 0
        favoriteMusic = try c.decodeIfPresent(String.self, forKey: .favoriteMusic) ?? ""
        topFriend = try c.decodeIfPresent(ChatMeUser.self, forKey: .topFriend)
        memories = try c.decodeIfPresent([ChatMeArchivedStoryMemory].self, forKey: .memories) ?? []
    }
}

public struct ChatMePeakHourStat: Codable, Identifiable, Hashable, Sendable {
    public var id: String { hourLabel }
    public var hourLabel: String
    public var score: Int

    enum CodingKeys: String, CodingKey {
        case hourLabel, score
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hourLabel = try c.decodeIfPresent(String.self, forKey: .hourLabel) ?? "20h"
        score = try c.decodeIfPresent(Int.self, forKey: .score) ?? 50
    }
}

public struct ChatMeCreatorAnalytics: Codable, Hashable, Sendable {
    public var ok: Bool
    public var totalReach: Int
    public var postViews: Int
    public var clipViews: Int
    public var storyViews: Int
    public var followersTotal: Int
    public var newFollowers7d: Int
    public var newFollowers30d: Int
    public var totalReactions: Int
    public var postKarma: Int
    public var commentKarma: Int
    public var peakHours: [ChatMePeakHourStat]

    enum CodingKeys: String, CodingKey {
        case ok, totalReach, postViews, clipViews, storyViews
        case followersTotal, newFollowers7d, newFollowers30d
        case totalReactions, postKarma, commentKarma, peakHours
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok) ?? true
        totalReach = try c.decodeIfPresent(Int.self, forKey: .totalReach) ?? 0
        postViews = try c.decodeIfPresent(Int.self, forKey: .postViews) ?? 0
        clipViews = try c.decodeIfPresent(Int.self, forKey: .clipViews) ?? 0
        storyViews = try c.decodeIfPresent(Int.self, forKey: .storyViews) ?? 0
        followersTotal = try c.decodeIfPresent(Int.self, forKey: .followersTotal) ?? 0
        newFollowers7d = try c.decodeIfPresent(Int.self, forKey: .newFollowers7d) ?? 0
        newFollowers30d = try c.decodeIfPresent(Int.self, forKey: .newFollowers30d) ?? 0
        totalReactions = try c.decodeIfPresent(Int.self, forKey: .totalReactions) ?? 0
        postKarma = try c.decodeIfPresent(Int.self, forKey: .postKarma) ?? 0
        commentKarma = try c.decodeIfPresent(Int.self, forKey: .commentKarma) ?? 0
        peakHours = try c.decodeIfPresent([ChatMePeakHourStat].self, forKey: .peakHours) ?? []
    }
}

public struct ChatMeCameraSelfieReaction: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var sender: ChatMeUser?
    public var mediaUrl: String
    public var isVideo: Bool
    public var caption: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, sender, mediaUrl, isVideo, caption, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        sender = try c.decodeIfPresent(ChatMeUser.self, forKey: .sender)
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        isVideo = try c.decodeIfPresent(Bool.self, forKey: .isVideo) ?? false
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCameraReactionsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var reactions: [ChatMeCameraSelfieReaction]?
}

// MARK: - Communautés Reddit (`c/...`), Wiki, Custom Feeds & Hashtags

public struct ChatMeCommunityWikiPage: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var slug: String
    public var title: String
    public var bodyMarkdown: String
    public var updatedAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, slug, title, bodyMarkdown, updatedAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? "accueil"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Wiki"
        bodyMarkdown = try c.decodeIfPresent(String.self, forKey: .bodyMarkdown) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
    }
}

public struct ChatMeCommunityTopContributor: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { user.id }
    public var user: ChatMeUser
    public var postsCount: Int

    enum CodingKeys: String, CodingKey {
        case user, postsCount
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decodeIfPresent(ChatMeUser.self, forKey: .user) ?? ChatMeUser()
        postsCount = try c.decodeIfPresent(Int.self, forKey: .postsCount) ?? 1
    }
}

public struct ChatMeCommunityVoiceChannel: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var communityId: Int
    public var name: String
    public var topic: String
    public var iconEmoji: String
    public var visioRoomCode: String
    public var visioRelayWsUrl: String
    public var participants: [ChatMeUser]
    public var participantsCount: Int
    public var isJoinedByMe: Bool
    public var createdById: Int
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, communityId, name, topic, iconEmoji, visioRoomCode, visioRelayWsUrl
        case participants, participantsCount, isJoinedByMe, createdById, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        communityId = try c.decodeIfPresent(Int.self, forKey: .communityId) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Salon vocal"
        topic = try c.decodeIfPresent(String.self, forKey: .topic) ?? ""
        iconEmoji = try c.decodeIfPresent(String.self, forKey: .iconEmoji) ?? "🔊"
        visioRoomCode = try c.decodeIfPresent(String.self, forKey: .visioRoomCode) ?? ""
        visioRelayWsUrl = try c.decodeIfPresent(String.self, forKey: .visioRelayWsUrl) ?? ""
        participants = try c.decodeIfPresent([ChatMeUser].self, forKey: .participants) ?? []
        participantsCount = try c.decodeIfPresent(Int.self, forKey: .participantsCount) ?? participants.count
        isJoinedByMe = try c.decodeIfPresent(Bool.self, forKey: .isJoinedByMe) ?? false
        createdById = try c.decodeIfPresent(Int.self, forKey: .createdById) ?? 0
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCommunityVoiceChannelResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var channel: ChatMeCommunityVoiceChannel?
    public var community: ChatMeCommunity?
    public var communities: [ChatMeCommunity]?
}

public struct ChatMeGamerHandleCheckResponse: Codable, Sendable {
    public var ok: Bool
    public var available: Bool
    public var cleanHandle: String?
    public var error: String?
}

public struct ChatMeGamerHubUpsertResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var me: ChatMeUser?
}

public struct ChatMeCommunity: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var slug: String
    public var prefixedSlug: String
    public var title: String
    public var description: String
    public var iconEmoji: String
    public var bannerHex: String
    public var rules: [String]
    public var flairs: [String]
    public var automodKeywords: [String]
    public var minKarmaToPost: Int
    public var allowAnonymous: Bool
    public var isPrivate: Bool
    public var inviteCode: String
    public var membersCount: Int
    public var postsCount: Int
    public var modQueueCount: Int
    public var isJoined: Bool
    public var myRole: String
    public var isModerator: Bool
    public var myMemberFlair: String
    public var myMemberFlairColor: String
    public var wikiPages: [ChatMeCommunityWikiPage]
    public var topContributors: [ChatMeCommunityTopContributor]
    public var voiceChannels: [ChatMeCommunityVoiceChannel]
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, slug, prefixedSlug, title, description, iconEmoji, bannerHex
        case rules, flairs, automodKeywords, minKarmaToPost, allowAnonymous, isPrivate, inviteCode
        case membersCount, postsCount, modQueueCount, isJoined, myRole, isModerator
        case myMemberFlair, myMemberFlairColor, wikiPages, topContributors, voiceChannels, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? "general"
        prefixedSlug = try c.decodeIfPresent(String.self, forKey: .prefixedSlug) ?? "c/\(slug)"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Communauté"
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        iconEmoji = try c.decodeIfPresent(String.self, forKey: .iconEmoji) ?? "🌐"
        bannerHex = try c.decodeIfPresent(String.self, forKey: .bannerHex) ?? "#1A66FF"
        rules = try c.decodeIfPresent([String].self, forKey: .rules) ?? []
        flairs = try c.decodeIfPresent([String].self, forKey: .flairs) ?? ["Discussion", "Question", "Partage"]
        automodKeywords = try c.decodeIfPresent([String].self, forKey: .automodKeywords) ?? []
        minKarmaToPost = try c.decodeIfPresent(Int.self, forKey: .minKarmaToPost) ?? 0
        allowAnonymous = try c.decodeIfPresent(Bool.self, forKey: .allowAnonymous) ?? true
        isPrivate = try c.decodeIfPresent(Bool.self, forKey: .isPrivate) ?? false
        inviteCode = try c.decodeIfPresent(String.self, forKey: .inviteCode) ?? ""
        membersCount = try c.decodeIfPresent(Int.self, forKey: .membersCount) ?? 1
        postsCount = try c.decodeIfPresent(Int.self, forKey: .postsCount) ?? 0
        modQueueCount = try c.decodeIfPresent(Int.self, forKey: .modQueueCount) ?? 0
        isJoined = try c.decodeIfPresent(Bool.self, forKey: .isJoined) ?? false
        myRole = try c.decodeIfPresent(String.self, forKey: .myRole) ?? "none"
        isModerator = try c.decodeIfPresent(Bool.self, forKey: .isModerator) ?? false
        myMemberFlair = try c.decodeIfPresent(String.self, forKey: .myMemberFlair) ?? ""
        myMemberFlairColor = try c.decodeIfPresent(String.self, forKey: .myMemberFlairColor) ?? "#00C9B1"
        wikiPages = try c.decodeIfPresent([ChatMeCommunityWikiPage].self, forKey: .wikiPages) ?? []
        topContributors = try c.decodeIfPresent([ChatMeCommunityTopContributor].self, forKey: .topContributors) ?? []
        voiceChannels = try c.decodeIfPresent([ChatMeCommunityVoiceChannel].self, forKey: .voiceChannels) ?? []
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCommunitiesResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var community: ChatMeCommunity?
    public var communities: [ChatMeCommunity]?
}

public struct ChatMeCustomFeed: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var iconEmoji: String
    public var communityIds: [Int]
    public var isPublic: Bool
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, name, iconEmoji, communityIds, isPublic, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Mon Flux"
        iconEmoji = try c.decodeIfPresent(String.self, forKey: .iconEmoji) ?? "⚡"
        communityIds = try c.decodeIfPresent([Int].self, forKey: .communityIds) ?? []
        isPublic = try c.decodeIfPresent(Bool.self, forKey: .isPublic) ?? false
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCustomFeedsResponse: Codable, Sendable {
    public var ok: Bool
    public var customFeeds: [ChatMeCustomFeed]?
}

public struct ChatMeTrendingHashtag: Codable, Identifiable, Hashable, Sendable {
    public var id: String { tag }
    public var tag: String
    public var postsCount: Int

    enum CodingKeys: String, CodingKey {
        case tag, postsCount
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tag = try c.decodeIfPresent(String.self, forKey: .tag) ?? "#chatme"
        postsCount = try c.decodeIfPresent(Int.self, forKey: .postsCount) ?? 1
    }
}

public struct ChatMeDiscoverFeedResponse: Codable, Sendable {
    public var ok: Bool
    public var mode: String?
    public var sort: String?
    public var posts: [ChatMeFeedPost]?
    public var trendingHashtags: [ChatMeTrendingHashtag]?
}

public struct ChatMeFollowResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var following: Bool?
    public var profile: ChatMeUser?
}

public struct ChatMeCloseFriendsResponse: Codable, Sendable {
    public var ok: Bool
    public var closeFriends: [ChatMeUser]?
}

public struct ChatMeBentoProfileResponse: Codable, Sendable {
    public var ok: Bool
    public var me: ChatMeUser?
}

public struct ChatMeSharePostResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var message: ChatMeMessage?
}
