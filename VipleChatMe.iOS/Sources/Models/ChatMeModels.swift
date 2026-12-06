import Foundation

// MARK: - Modèles Codable & Sendable « Viple ChatMe » (`ChatMeModels.swift` • Swift 6)

public struct ChatMeLivriaBook: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var author: String
    public var genre: String
    public var coverUrl: String
    public var url: String
    public var statusLabel: String
    public var format: String
    public var rating: Int?

    public init(
        id: Int = 0,
        title: String = "",
        author: String = "",
        genre: String = "",
        coverUrl: String = "",
        url: String = "",
        statusLabel: String = "",
        format: String = "",
        rating: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.author = author
        self.genre = genre
        self.coverUrl = coverUrl
        self.url = url
        self.statusLabel = statusLabel
        self.format = format
        self.rating = rating
    }

    enum CodingKeys: String, CodingKey {
        case id, title, author, genre, coverUrl, url, statusLabel, format, rating
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        genre = try c.decodeIfPresent(String.self, forKey: .genre) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        statusLabel = try c.decodeIfPresent(String.self, forKey: .statusLabel) ?? ""
        format = try c.decodeIfPresent(String.self, forKey: .format) ?? ""
        rating = try c.decodeIfPresent(Int.self, forKey: .rating)
    }
}

public struct ChatMeGamerRpCharacter: Codable, Hashable, Sendable {
    public var citizenId: String
    public var characterName: String
    public var age: Int
    public var jobLabel: String
    public var jobGrade: String
    public var playstyle: String
    public var likesToDo: String

    enum CodingKeys: String, CodingKey {
        case citizenId, characterName, age, jobLabel, jobGrade, playstyle, likesToDo
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        citizenId = try c.decodeIfPresent(String.self, forKey: .citizenId) ?? ""
        characterName = try c.decodeIfPresent(String.self, forKey: .characterName) ?? ""
        age = try c.decodeIfPresent(Int.self, forKey: .age) ?? 21
        jobLabel = try c.decodeIfPresent(String.self, forKey: .jobLabel) ?? ""
        jobGrade = try c.decodeIfPresent(String.self, forKey: .jobGrade) ?? ""
        playstyle = try c.decodeIfPresent(String.self, forKey: .playstyle) ?? ""
        likesToDo = try c.decodeIfPresent(String.self, forKey: .likesToDo) ?? ""
    }
}

/// Profil Hub Gaming (Hub + Hub-RP) — utilise strictement l'avatar du Hub (jamais l'avatar du Hub-RP).
public struct ChatMeGamerHubProfile: Codable, Hashable, Sendable {
    public var hasProfile: Bool
    public var gamerHandle: String
    public var displayName: String
    public var avatarUrl: String
    public var bannerColor: String
    public var bio: String
    public var statusText: String
    public var gamerMotto: String
    public var playstyleTag: String
    public var platforms: [String]
    public var favoriteGenres: [String]
    public var favoriteGames: [String]
    public var isOnlineInGame: Bool
    public var xp: Int
    public var level: Int
    public var ownsLisLife: Bool
    public var dlcs: [String]
    public var rpCharacter: ChatMeGamerRpCharacter?
    public var auraTheme: String
    public var cardStyle: String
    public var gamerTitleBadge: String
    public var setupSpecs: String
    public var platformTags: [String: String]
    public var favoriteGamesDetailed: [ChatMeFavoriteGameItem]

    public init(
        hasProfile: Bool = false,
        gamerHandle: String = "",
        displayName: String = "",
        avatarUrl: String = "",
        bannerColor: String = "#00F0FF",
        bio: String = "",
        statusText: String = "Prêt à rejoindre la ville",
        gamerMotto: String = "",
        playstyleTag: String = "Polyvalent",
        platforms: [String] = ["PC", "iOS"],
        favoriteGenres: [String] = ["Roleplay"],
        favoriteGames: [String] = ["LisLife RP"],
        isOnlineInGame: Bool = false,
        xp: Int = 150,
        level: Int = 1,
        ownsLisLife: Bool = false,
        dlcs: [String] = [],
        rpCharacter: ChatMeGamerRpCharacter? = nil,
        auraTheme: String = "cyber_cobalt",
        cardStyle: String = "holographic",
        gamerTitleBadge: String = "Joueur Cenelis",
        setupSpecs: String = "",
        platformTags: [String: String] = [:],
        favoriteGamesDetailed: [ChatMeFavoriteGameItem] = []
    ) {
        self.hasProfile = hasProfile
        self.gamerHandle = gamerHandle
        self.displayName = displayName
        self.avatarUrl = avatarUrl
        self.bannerColor = bannerColor
        self.bio = bio
        self.statusText = statusText
        self.gamerMotto = gamerMotto
        self.playstyleTag = playstyleTag
        self.platforms = platforms
        self.favoriteGenres = favoriteGenres
        self.favoriteGames = favoriteGames
        self.isOnlineInGame = isOnlineInGame
        self.xp = xp
        self.level = level
        self.ownsLisLife = ownsLisLife
        self.dlcs = dlcs
        self.rpCharacter = rpCharacter
        self.auraTheme = auraTheme
        self.cardStyle = cardStyle
        self.gamerTitleBadge = gamerTitleBadge
        self.setupSpecs = setupSpecs
        self.platformTags = platformTags
        self.favoriteGamesDetailed = favoriteGamesDetailed
    }

    enum CodingKeys: String, CodingKey {
        case hasProfile, gamerHandle, displayName, avatarUrl, bannerColor, bio, statusText
        case gamerMotto, playstyleTag, platforms, favoriteGenres, favoriteGames
        case isOnlineInGame, xp, level, ownsLisLife, dlcs, rpCharacter
        case auraTheme, cardStyle, gamerTitleBadge, setupSpecs, platformTags, favoriteGamesDetailed
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hasProfile = try c.decodeIfPresent(Bool.self, forKey: .hasProfile) ?? true
        gamerHandle = try c.decodeIfPresent(String.self, forKey: .gamerHandle) ?? ""
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        bannerColor = try c.decodeIfPresent(String.self, forKey: .bannerColor) ?? "#00F0FF"
        bio = try c.decodeIfPresent(String.self, forKey: .bio) ?? ""
        statusText = try c.decodeIfPresent(String.self, forKey: .statusText) ?? ""
        gamerMotto = try c.decodeIfPresent(String.self, forKey: .gamerMotto) ?? ""
        playstyleTag = try c.decodeIfPresent(String.self, forKey: .playstyleTag) ?? "Polyvalent"
        platforms = try c.decodeIfPresent([String].self, forKey: .platforms) ?? ["PC", "iOS"]
        favoriteGenres = try c.decodeIfPresent([String].self, forKey: .favoriteGenres) ?? ["Roleplay"]
        favoriteGames = try c.decodeIfPresent([String].self, forKey: .favoriteGames) ?? ["LisLife RP"]
        isOnlineInGame = try c.decodeIfPresent(Bool.self, forKey: .isOnlineInGame) ?? false
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 1
        ownsLisLife = try c.decodeIfPresent(Bool.self, forKey: .ownsLisLife) ?? false
        dlcs = try c.decodeIfPresent([String].self, forKey: .dlcs) ?? []
        rpCharacter = try c.decodeIfPresent(ChatMeGamerRpCharacter.self, forKey: .rpCharacter)
        auraTheme = try c.decodeIfPresent(String.self, forKey: .auraTheme) ?? "cyber_cobalt"
        cardStyle = try c.decodeIfPresent(String.self, forKey: .cardStyle) ?? "holographic"
        gamerTitleBadge = try c.decodeIfPresent(String.self, forKey: .gamerTitleBadge) ?? "Joueur Cenelis"
        setupSpecs = try c.decodeIfPresent(String.self, forKey: .setupSpecs) ?? ""
        platformTags = try c.decodeIfPresent([String: String].self, forKey: .platformTags) ?? [:]
        favoriteGamesDetailed = try c.decodeIfPresent([ChatMeFavoriteGameItem].self, forKey: .favoriteGamesDetailed) ?? []
    }
}

public struct ChatMeLivriaBadge: Codable, Identifiable, Hashable, Sendable {
    public var id: String { code }
    public var code: String
    public var name: String
    public var description: String
    public var icon: String

    enum CodingKeys: String, CodingKey {
        case code, name, description, icon
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? ""
    }
}

public struct ChatMeLivriaPublishedList: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var description: String
    public var emoji: String
    public var viewsCount: Int
    public var booksCount: Int
    public var url: String
    public var books: [ChatMeLivriaBook]

    enum CodingKeys: String, CodingKey {
        case id, title, description, emoji, viewsCount, booksCount, url, books
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "📚"
        viewsCount = try c.decodeIfPresent(Int.self, forKey: .viewsCount) ?? 0
        booksCount = try c.decodeIfPresent(Int.self, forKey: .booksCount) ?? 0
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        books = try c.decodeIfPresent([ChatMeLivriaBook].self, forKey: .books) ?? []
    }
}

public struct ChatMeLivriaSocialProfile: Codable, Hashable, Sendable {
    public var hasProfile: Bool
    public var memberId: Int
    public var displayName: String
    public var xp: Int
    public var level: Int
    public var xpInLevel: Int
    public var streakDays: Int
    public var loyaltyPoints: Int
    public var isLivriaPlus: Bool
    public var customTitleBadge: String
    public var badges: [ChatMeLivriaBadge]
    public var publishedLists: [ChatMeLivriaPublishedList]
    public var libraryBooks: [ChatMeLivriaBook]

    enum CodingKeys: String, CodingKey {
        case hasProfile, memberId, displayName, xp, level, xpInLevel, streakDays
        case loyaltyPoints, isLivriaPlus, customTitleBadge, badges, publishedLists, libraryBooks
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        hasProfile = try c.decodeIfPresent(Bool.self, forKey: .hasProfile) ?? true
        memberId = try c.decodeIfPresent(Int.self, forKey: .memberId) ?? 0
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        level = try c.decodeIfPresent(Int.self, forKey: .level) ?? 1
        xpInLevel = try c.decodeIfPresent(Int.self, forKey: .xpInLevel) ?? 0
        streakDays = try c.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        loyaltyPoints = try c.decodeIfPresent(Int.self, forKey: .loyaltyPoints) ?? 0
        isLivriaPlus = try c.decodeIfPresent(Bool.self, forKey: .isLivriaPlus) ?? false
        customTitleBadge = try c.decodeIfPresent(String.self, forKey: .customTitleBadge) ?? ""
        badges = try c.decodeIfPresent([ChatMeLivriaBadge].self, forKey: .badges) ?? []
        publishedLists = try c.decodeIfPresent([ChatMeLivriaPublishedList].self, forKey: .publishedLists) ?? []
        libraryBooks = try c.decodeIfPresent([ChatMeLivriaBook].self, forKey: .libraryBooks) ?? []
    }
}

public struct ChatMeUserBadge: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var label: String
    public var icon: String
    public var colorHex: String

    public init(id: String = "level", label: String = "Membre", icon: String = "sparkles", colorHex: String = "#1A66FF") {
        self.id = id
        self.label = label
        self.icon = icon
        self.colorHex = colorHex
    }

    enum CodingKeys: String, CodingKey {
        case id, label, icon, colorHex
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "sparkles"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#1A66FF"
    }
}

public struct ChatMeAvatar3DConfig: Codable, Hashable, Sendable {
    public var skinHex: String
    public var hairStyle: String
    public var hairHex: String
    public var outfitHex: String
    public var accessory: String
    public var expressionEmoji: String
    public var bgHex: String

    public init(
        skinHex: String = "#F4C29F",
        hairStyle: String = "modern",
        hairHex: String = "#2C1D18",
        outfitHex: String = "#1A66FF",
        accessory: String = "none",
        expressionEmoji: String = "😎",
        bgHex: String = "#0F1E3A"
    ) {
        self.skinHex = skinHex
        self.hairStyle = hairStyle
        self.hairHex = hairHex
        self.outfitHex = outfitHex
        self.accessory = accessory
        self.expressionEmoji = expressionEmoji
        self.bgHex = bgHex
    }

    enum CodingKeys: String, CodingKey {
        case skinHex, hairStyle, hairHex, outfitHex, accessory, expressionEmoji, bgHex
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        skinHex = try c.decodeIfPresent(String.self, forKey: .skinHex) ?? "#F4C29F"
        hairStyle = try c.decodeIfPresent(String.self, forKey: .hairStyle) ?? "modern"
        hairHex = try c.decodeIfPresent(String.self, forKey: .hairHex) ?? "#2C1D18"
        outfitHex = try c.decodeIfPresent(String.self, forKey: .outfitHex) ?? "#1A66FF"
        accessory = try c.decodeIfPresent(String.self, forKey: .accessory) ?? "none"
        expressionEmoji = try c.decodeIfPresent(String.self, forKey: .expressionEmoji) ?? "😎"
        bgHex = try c.decodeIfPresent(String.self, forKey: .bgHex) ?? "#0F1E3A"
    }
}

public struct ChatMeUser: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var cid: String
    public var email: String
    public var vipleMail: String
    public var handle: String
    public var displayName: String
    public var firstName: String
    public var lastName: String
    public var avatarUrl: String
    public var avatarColor: String
    public var aboutBio: String
    public var moodEmoji: String
    public var moodText: String
    public var noteText: String
    public var noteUpdatedUtc: String
    public var readReceiptsEnabled: Bool
    public var onlineVisible: Bool
    public var isVerified: Bool
    public var isOnline: Bool
    public var usesChatMe: Bool
    public var isBlockedByMe: Bool
    public var hobbies: String
    public var availability: String
    public var joinReason: String
    public var favoriteMusic: String
    public var favoriteBook: ChatMeLivriaBook?
    public var locationSharingEnabled: Bool
    public var gamerHub: ChatMeGamerHubProfile?
    public var livriaSocial: ChatMeLivriaSocialProfile?
    public var lastSeenUtc: String
    public var isFavorite: Bool
    public var nickname: String
    public var relationshipStatus: String
    // Wave 6 Social & Reddit (2026.12.4)
    public var bannerUrl: String
    public var bannerTheme: String
    public var websiteUrl: String
    public var avatarFrame: String
    public var avatar3d: ChatMeAvatar3DConfig?
    public var pinnedPostIds: [Int]
    public var noteMusicTitle: String
    public var noteMusicArtist: String
    public var noteCity: String
    public var noteAudience: String
    public var followersCount: Int
    public var followingCount: Int
    public var isFollowedByMe: Bool
    public var isInMyCloseFriends: Bool
    public var postKarma: Int
    public var commentKarma: Int
    public var totalKarma: Int
    public var socialLevel: Int
    public var xpScore: Int
    public var badges: [ChatMeUserBadge]
    public var recentPosts: [ChatMeFeedPost]

    public init(
        id: Int = 0,
        cid: String = "",
        email: String = "",
        vipleMail: String = "",
        handle: String = "",
        displayName: String = "",
        firstName: String = "",
        lastName: String = "",
        avatarUrl: String = "",
        avatarColor: String = "#1A66FF",
        aboutBio: String = "Disponible sur ChatMe",
        moodEmoji: String = "⚡",
        moodText: String = "En ligne",
        noteText: String = "",
        noteUpdatedUtc: String = "",
        readReceiptsEnabled: Bool = true,
        onlineVisible: Bool = true,
        isVerified: Bool = false,
        isOnline: Bool = false,
        usesChatMe: Bool = false,
        isBlockedByMe: Bool = false,
        hobbies: String = "",
        availability: String = "",
        joinReason: String = "",
        favoriteMusic: String = "",
        favoriteBook: ChatMeLivriaBook? = nil,
        locationSharingEnabled: Bool = false,
        gamerHub: ChatMeGamerHubProfile? = nil,
        livriaSocial: ChatMeLivriaSocialProfile? = nil,
        lastSeenUtc: String = "",
        isFavorite: Bool = false,
        nickname: String = "",
        relationshipStatus: String = "none",
        bannerUrl: String = "",
        bannerTheme: String = "cobalt_aurora",
        websiteUrl: String = "",
        avatarFrame: String = "none",
        avatar3d: ChatMeAvatar3DConfig? = nil,
        pinnedPostIds: [Int] = [],
        noteMusicTitle: String = "",
        noteMusicArtist: String = "",
        noteCity: String = "",
        noteAudience: String = "everyone",
        followersCount: Int = 0,
        followingCount: Int = 0,
        isFollowedByMe: Bool = false,
        isInMyCloseFriends: Bool = false,
        postKarma: Int = 0,
        commentKarma: Int = 0,
        totalKarma: Int = 0,
        socialLevel: Int = 1,
        xpScore: Int = 0,
        badges: [ChatMeUserBadge] = [],
        recentPosts: [ChatMeFeedPost] = []
    ) {
        self.id = id
        self.cid = cid
        self.email = email
        self.vipleMail = vipleMail
        self.handle = handle
        self.displayName = displayName
        self.firstName = firstName
        self.lastName = lastName
        self.avatarUrl = avatarUrl
        self.avatarColor = avatarColor
        self.aboutBio = aboutBio
        self.moodEmoji = moodEmoji
        self.moodText = moodText
        self.noteText = noteText
        self.noteUpdatedUtc = noteUpdatedUtc
        self.readReceiptsEnabled = readReceiptsEnabled
        self.onlineVisible = onlineVisible
        self.isVerified = isVerified
        self.isOnline = isOnline
        self.usesChatMe = usesChatMe
        self.isBlockedByMe = isBlockedByMe
        self.hobbies = hobbies
        self.availability = availability
        self.joinReason = joinReason
        self.favoriteMusic = favoriteMusic
        self.favoriteBook = favoriteBook
        self.locationSharingEnabled = locationSharingEnabled
        self.gamerHub = gamerHub
        self.livriaSocial = livriaSocial
        self.lastSeenUtc = lastSeenUtc
        self.isFavorite = isFavorite
        self.nickname = nickname
        self.relationshipStatus = relationshipStatus
        self.bannerUrl = bannerUrl
        self.bannerTheme = bannerTheme
        self.websiteUrl = websiteUrl
        self.avatarFrame = avatarFrame
        self.avatar3d = avatar3d
        self.pinnedPostIds = pinnedPostIds
        self.noteMusicTitle = noteMusicTitle
        self.noteMusicArtist = noteMusicArtist
        self.noteCity = noteCity
        self.noteAudience = noteAudience
        self.followersCount = followersCount
        self.followingCount = followingCount
        self.isFollowedByMe = isFollowedByMe
        self.isInMyCloseFriends = isInMyCloseFriends
        self.postKarma = postKarma
        self.commentKarma = commentKarma
        self.totalKarma = totalKarma
        self.socialLevel = socialLevel
        self.xpScore = xpScore
        self.badges = badges
        self.recentPosts = recentPosts
    }

    enum CodingKeys: String, CodingKey {
        case id, cid, email, vipleMail, handle, displayName, firstName, lastName
        case avatarUrl, avatarColor, aboutBio, moodEmoji, moodText, noteText, noteUpdatedUtc
        case readReceiptsEnabled, onlineVisible, isVerified, isOnline, usesChatMe, isBlockedByMe
        case hobbies, availability, joinReason, favoriteMusic, favoriteBook, locationSharingEnabled
        case gamerHub, livriaSocial, lastSeenUtc, isFavorite, nickname, relationshipStatus
        case bannerUrl, bannerTheme, websiteUrl, avatarFrame, avatar3d, pinnedPostIds
        case noteMusicTitle, noteMusicArtist, noteCity, noteAudience
        case followersCount, followingCount, isFollowedByMe, isInMyCloseFriends
        case postKarma, commentKarma, totalKarma, socialLevel, xpScore, badges, recentPosts
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        cid = try c.decodeIfPresent(String.self, forKey: .cid) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        vipleMail = try c.decodeIfPresent(String.self, forKey: .vipleMail) ?? email
        handle = try c.decodeIfPresent(String.self, forKey: .handle) ?? ""
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? ""
        firstName = try c.decodeIfPresent(String.self, forKey: .firstName) ?? ""
        lastName = try c.decodeIfPresent(String.self, forKey: .lastName) ?? ""
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        avatarColor = try c.decodeIfPresent(String.self, forKey: .avatarColor) ?? "#1A66FF"
        aboutBio = try c.decodeIfPresent(String.self, forKey: .aboutBio) ?? ""
        moodEmoji = try c.decodeIfPresent(String.self, forKey: .moodEmoji) ?? "⚡"
        moodText = try c.decodeIfPresent(String.self, forKey: .moodText) ?? ""
        noteText = try c.decodeIfPresent(String.self, forKey: .noteText) ?? ""
        noteUpdatedUtc = try c.decodeIfPresent(String.self, forKey: .noteUpdatedUtc) ?? ""
        readReceiptsEnabled = try c.decodeIfPresent(Bool.self, forKey: .readReceiptsEnabled) ?? true
        onlineVisible = try c.decodeIfPresent(Bool.self, forKey: .onlineVisible) ?? true
        isVerified = try c.decodeIfPresent(Bool.self, forKey: .isVerified) ?? false
        isOnline = try c.decodeIfPresent(Bool.self, forKey: .isOnline) ?? false
        usesChatMe = try c.decodeIfPresent(Bool.self, forKey: .usesChatMe) ?? false
        isBlockedByMe = try c.decodeIfPresent(Bool.self, forKey: .isBlockedByMe) ?? false
        hobbies = try c.decodeIfPresent(String.self, forKey: .hobbies) ?? ""
        availability = try c.decodeIfPresent(String.self, forKey: .availability) ?? ""
        joinReason = try c.decodeIfPresent(String.self, forKey: .joinReason) ?? ""
        favoriteMusic = try c.decodeIfPresent(String.self, forKey: .favoriteMusic) ?? ""
        favoriteBook = try c.decodeIfPresent(ChatMeLivriaBook.self, forKey: .favoriteBook)
        locationSharingEnabled = try c.decodeIfPresent(Bool.self, forKey: .locationSharingEnabled) ?? false
        gamerHub = try c.decodeIfPresent(ChatMeGamerHubProfile.self, forKey: .gamerHub)
        livriaSocial = try c.decodeIfPresent(ChatMeLivriaSocialProfile.self, forKey: .livriaSocial)
        lastSeenUtc = try c.decodeIfPresent(String.self, forKey: .lastSeenUtc) ?? ""
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        relationshipStatus = try c.decodeIfPresent(String.self, forKey: .relationshipStatus) ?? "none"
        bannerUrl = try c.decodeIfPresent(String.self, forKey: .bannerUrl) ?? ""
        bannerTheme = try c.decodeIfPresent(String.self, forKey: .bannerTheme) ?? "cobalt_aurora"
        websiteUrl = try c.decodeIfPresent(String.self, forKey: .websiteUrl) ?? ""
        avatarFrame = try c.decodeIfPresent(String.self, forKey: .avatarFrame) ?? "none"
        avatar3d = try c.decodeIfPresent(ChatMeAvatar3DConfig.self, forKey: .avatar3d)
        pinnedPostIds = try c.decodeIfPresent([Int].self, forKey: .pinnedPostIds) ?? []
        noteMusicTitle = try c.decodeIfPresent(String.self, forKey: .noteMusicTitle) ?? ""
        noteMusicArtist = try c.decodeIfPresent(String.self, forKey: .noteMusicArtist) ?? ""
        noteCity = try c.decodeIfPresent(String.self, forKey: .noteCity) ?? ""
        noteAudience = try c.decodeIfPresent(String.self, forKey: .noteAudience) ?? "everyone"
        followersCount = try c.decodeIfPresent(Int.self, forKey: .followersCount) ?? 0
        followingCount = try c.decodeIfPresent(Int.self, forKey: .followingCount) ?? 0
        isFollowedByMe = try c.decodeIfPresent(Bool.self, forKey: .isFollowedByMe) ?? false
        isInMyCloseFriends = try c.decodeIfPresent(Bool.self, forKey: .isInMyCloseFriends) ?? false
        postKarma = try c.decodeIfPresent(Int.self, forKey: .postKarma) ?? 0
        commentKarma = try c.decodeIfPresent(Int.self, forKey: .commentKarma) ?? 0
        totalKarma = try c.decodeIfPresent(Int.self, forKey: .totalKarma) ?? (postKarma + commentKarma)
        socialLevel = try c.decodeIfPresent(Int.self, forKey: .socialLevel) ?? 1
        xpScore = try c.decodeIfPresent(Int.self, forKey: .xpScore) ?? 0
        badges = try c.decodeIfPresent([ChatMeUserBadge].self, forKey: .badges) ?? []
        recentPosts = try c.decodeIfPresent([ChatMeFeedPost].self, forKey: .recentPosts) ?? []
    }
}

public struct ChatMeCrossAppAccount: Codable, Hashable, Sendable {
    public var userId: Int
    public var email: String
    public var displayName: String
    public var cid: String
    public var avatarUrl: String
    public var sourceApp: String
    public var vipleToken: String

    public init(
        userId: Int = 0,
        email: String = "",
        displayName: String = "",
        cid: String = "",
        avatarUrl: String = "",
        sourceApp: String = "Viple ID",
        vipleToken: String = ""
    ) {
        self.userId = userId
        self.email = email
        self.displayName = displayName
        self.cid = cid
        self.avatarUrl = avatarUrl
        self.sourceApp = sourceApp
        self.vipleToken = vipleToken
    }

    enum CodingKeys: String, CodingKey {
        case userId, email, displayName, cid, avatarUrl, sourceApp, vipleToken
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        userId = try c.decodeIfPresent(Int.self, forKey: .userId) ?? 0
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        displayName = try c.decodeIfPresent(String.self, forKey: .displayName) ?? email
        cid = try c.decodeIfPresent(String.self, forKey: .cid) ?? ""
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        sourceApp = try c.decodeIfPresent(String.self, forKey: .sourceApp) ?? "Viple ID"
        vipleToken = try c.decodeIfPresent(String.self, forKey: .vipleToken) ?? ""
    }
}

public struct ChatMeTypingIndicator: Codable, Hashable, Sendable {
    public var userId: Int
    public var kind: String

    public init(userId: Int, kind: String = "typing") {
        self.userId = userId
        self.kind = kind
    }
}

public struct ChatMePinnedMessageSummary: Codable, Hashable, Sendable {
    public var id: Int
    public var kind: String
    public var body: String
    public var senderId: Int
}

public struct ChatMeConversation: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var kind: String // "direct" | "group" | "channel"
    public var title: String
    public var description: String
    public var avatarUrl: String
    public var avatarColor: String
    public var themeId: String
    public var streakDays: Int
    public var wallpaperUrl: String
    public var bubbleStyle: String
    public var wallpaperPattern: String
    public var customPrimaryHex: String
    public var customSecondaryHex: String
    public var quickReactionEmoji: String
    public var wallpaperDimming: Double
    public var wallpaperBlur: Double
    public var fontScale: String
    public var disappearingSeconds: Int
    public var ephemeralMode: String // "off" | "after_read" | "24h"
    public var isReadOnly: Bool
    public var isVerified: Bool
    public var serviceBrandDomain: String
    public var mailRteEnabled: Bool
    public var privateRteEnabled: Bool
    public var pinnedMessageId: Int?
    public var pinnedMessage: ChatMePinnedMessageSummary?
    public var createdById: Int
    public var lastMessageAtUtc: String
    public var lastMessagePreview: String
    public var lastSenderId: Int?
    public var myRole: String
    public var isPinned: Bool
    public var isMuted: Bool
    public var isArchived: Bool
    public var isLocked: Bool
    public var slowModeSeconds: Int
    public var approvalRequired: Bool
    public var inviteCode: String
    public var pendingJoinRequestsCount: Int
    public var activeGroupCallRoom: String
    public var activeGroupCallIsVideo: Bool
    public var nicknames: [String: String]
    public var topics: [ChatMeTopic]
    public var watchSession: ChatMeWatchSession?
    public var unreadCount: Int
    public var isOnline: Bool
    public var peer: ChatMeUser?
    public var members: [ChatMeUser]
    public var typingUsers: [ChatMeTypingIndicator]

    public var isGroup: Bool { kind == "group" || kind == "channel" }
    public var isChannel: Bool { kind == "channel" }
    public var isOtpService: Bool { kind == "service_otp" }
    public var isDeliveryService: Bool { kind == "service_delivery" }
    public var isNewswireService: Bool { kind == "service_newswire" }
    public var hasActiveEphemeralMode: Bool { ephemeralMode == "after_read" || ephemeralMode == "24h" }
    public var hasActiveGroupCall: Bool { !activeGroupCallRoom.isEmpty }
    public var canModerateGroup: Bool { myRole == "admin" || myRole == "owner" || myRole == "moderator" }

    enum CodingKeys: String, CodingKey {
        case id, kind, title, description, avatarUrl, avatarColor, themeId, streakDays, wallpaperUrl
        case bubbleStyle, wallpaperPattern, customPrimaryHex, customSecondaryHex, quickReactionEmoji
        case wallpaperDimming, wallpaperBlur, fontScale
        case disappearingSeconds, ephemeralMode, isReadOnly, isVerified, serviceBrandDomain
        case mailRteEnabled, privateRteEnabled, pinnedMessageId, pinnedMessage, createdById
        case lastMessageAtUtc, lastMessagePreview, lastSenderId
        case myRole, isPinned, isMuted, isArchived, isLocked
        case slowModeSeconds, approvalRequired, inviteCode, pendingJoinRequestsCount
        case activeGroupCallRoom, activeGroupCallIsVideo, nicknames, topics, watchSession
        case unreadCount, isOnline
        case peer, members, typingUsers
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        let decodedKind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "direct"
        kind = decodedKind
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Discussion"
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        avatarColor = try c.decodeIfPresent(String.self, forKey: .avatarColor) ?? "#1A66FF"
        themeId = try c.decodeIfPresent(String.self, forKey: .themeId) ?? "viple_cobalt"
        streakDays = try c.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        wallpaperUrl = try c.decodeIfPresent(String.self, forKey: .wallpaperUrl) ?? ""
        bubbleStyle = try c.decodeIfPresent(String.self, forKey: .bubbleStyle) ?? "modern"
        wallpaperPattern = try c.decodeIfPresent(String.self, forKey: .wallpaperPattern) ?? "none"
        customPrimaryHex = try c.decodeIfPresent(String.self, forKey: .customPrimaryHex) ?? ""
        customSecondaryHex = try c.decodeIfPresent(String.self, forKey: .customSecondaryHex) ?? ""
        quickReactionEmoji = try c.decodeIfPresent(String.self, forKey: .quickReactionEmoji) ?? "❤️"
        wallpaperDimming = try c.decodeIfPresent(Double.self, forKey: .wallpaperDimming) ?? 0.32
        wallpaperBlur = try c.decodeIfPresent(Double.self, forKey: .wallpaperBlur) ?? 0
        fontScale = try c.decodeIfPresent(String.self, forKey: .fontScale) ?? "normal"
        let disSec = try c.decodeIfPresent(Int.self, forKey: .disappearingSeconds) ?? 0
        disappearingSeconds = disSec
        ephemeralMode = try c.decodeIfPresent(String.self, forKey: .ephemeralMode)
            ?? (disSec == 86400 ? "24h" : (disSec > 0 && decodedKind != "service_otp" ? "after_read" : "off"))
        isReadOnly = try c.decodeIfPresent(Bool.self, forKey: .isReadOnly) ?? (decodedKind == "service_otp" || decodedKind == "service_delivery" || decodedKind == "service_newswire")
        let decodedPeer = try c.decodeIfPresent(ChatMeUser.self, forKey: .peer)
        isVerified = try c.decodeIfPresent(Bool.self, forKey: .isVerified) ?? (decodedPeer?.isVerified ?? false)
        serviceBrandDomain = try c.decodeIfPresent(String.self, forKey: .serviceBrandDomain) ?? ""
        mailRteEnabled = try c.decodeIfPresent(Bool.self, forKey: .mailRteEnabled) ?? false
        privateRteEnabled = try c.decodeIfPresent(Bool.self, forKey: .privateRteEnabled) ?? false
        pinnedMessageId = try c.decodeIfPresent(Int.self, forKey: .pinnedMessageId)
        pinnedMessage = try c.decodeIfPresent(ChatMePinnedMessageSummary.self, forKey: .pinnedMessage)
        createdById = try c.decodeIfPresent(Int.self, forKey: .createdById) ?? 0
        lastMessageAtUtc = try c.decodeIfPresent(String.self, forKey: .lastMessageAtUtc) ?? ""
        lastMessagePreview = try c.decodeIfPresent(String.self, forKey: .lastMessagePreview) ?? ""
        lastSenderId = try c.decodeIfPresent(Int.self, forKey: .lastSenderId)
        myRole = try c.decodeIfPresent(String.self, forKey: .myRole) ?? "member"
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        isMuted = try c.decodeIfPresent(Bool.self, forKey: .isMuted) ?? false
        isArchived = try c.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        isLocked = try c.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        slowModeSeconds = try c.decodeIfPresent(Int.self, forKey: .slowModeSeconds) ?? 0
        approvalRequired = try c.decodeIfPresent(Bool.self, forKey: .approvalRequired) ?? false
        inviteCode = try c.decodeIfPresent(String.self, forKey: .inviteCode) ?? ""
        pendingJoinRequestsCount = try c.decodeIfPresent(Int.self, forKey: .pendingJoinRequestsCount) ?? 0
        activeGroupCallRoom = try c.decodeIfPresent(String.self, forKey: .activeGroupCallRoom) ?? ""
        activeGroupCallIsVideo = try c.decodeIfPresent(Bool.self, forKey: .activeGroupCallIsVideo) ?? false
        nicknames = try c.decodeIfPresent([String: String].self, forKey: .nicknames) ?? [:]
        topics = try c.decodeIfPresent([ChatMeTopic].self, forKey: .topics) ?? []
        watchSession = try c.decodeIfPresent(ChatMeWatchSession.self, forKey: .watchSession)
        unreadCount = try c.decodeIfPresent(Int.self, forKey: .unreadCount) ?? 0
        isOnline = try c.decodeIfPresent(Bool.self, forKey: .isOnline) ?? false
        peer = decodedPeer
        members = try c.decodeIfPresent([ChatMeUser].self, forKey: .members) ?? []
        typingUsers = try c.decodeIfPresent([ChatMeTypingIndicator].self, forKey: .typingUsers) ?? []
    }
}

public struct ChatMeReactionSummary: Codable, Hashable, Sendable {
    public var emoji: String
    public var count: Int
    public var reactedByMe: Bool
    public var userNames: [String]
}

public struct ChatMeReplyQuote: Codable, Hashable, Sendable {
    public var id: Int
    public var kind: String
    public var snippet: String
    public var senderName: String
}

public struct ChatMePollOption: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var text: String
    public var votes: Int
    public var votedByMe: Bool
}

public struct ChatMePollData: Codable, Hashable, Sendable {
    public var question: String
    public var allowMultiple: Bool
    public var totalVotes: Int
    public var options: [ChatMePollOption]
}

public struct ChatMeSharedContact: Codable, Hashable, Sendable {
    public var userId: Int
    public var displayName: String
    public var handle: String
    public var vipleMail: String
    public var avatarUrl: String

    public init(userId: Int, displayName: String, handle: String, vipleMail: String, avatarUrl: String) {
        self.userId = userId
        self.displayName = displayName
        self.handle = handle
        self.vipleMail = vipleMail
        self.avatarUrl = avatarUrl
    }
}

public struct ChatMeMessage: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var conversationId: Int
    public var senderId: Int
    public var senderName: String
    public var senderHandle: String
    public var senderAvatarUrl: String
    public var senderAvatarColor: String
    public var clientMsgId: String
    public var kind: String
    public var body: String
    public var mediaUrl: String
    public var mediaName: String
    public var mediaMime: String
    public var mediaSize: Int64
    public var durationSeconds: Double
    public var waveform: [Double]
    public var transcript: String
    public var latitude: Double?
    public var longitude: Double?
    public var locationLabel: String
    public var addressText: String
    public var liveUntilUtc: String
    public var isLiveLocationActive: Bool
    public var speedMps: Double
    public var heading: Double
    public var poll: ChatMePollData?
    public var sharedContact: ChatMeSharedContact?
    public var replyTo: ChatMeReplyQuote?
    public var forwardedFromName: String
    public var isMailRteEncrypted: Bool
    public var isPrivateRte: Bool
    public var privateRteEnvelopeJson: String?
    public var mrteId: String
    public var mrteVerified: Bool
    public var mrteContainerUrl: String
    public var editedAtUtc: String
    public var deletedForEveryone: Bool
    public var isStarred: Bool
    public var isSilent: Bool
    public var expiresAtUtc: String
    public var ephemeralPolicy: String
    public var otpCode: String
    public var otpInterceptId: String
    public var isViewOnce: Bool
    public var isViewOnceConsumed: Bool
    public var sendEffect: String
    public var isHdMedia: Bool
    public var topicId: Int?
    public var threadRootId: Int?
    public var threadRepliesCount: Int
    public var eventPayload: ChatMeEventPayload?
    public var gamePayload: ChatMeMiniGamePayload?
    public var musicPayload: ChatMeMusicPayload?
    public var taskPayload: ChatMeTaskPayload?
    public var bookPayload: ChatMeBookPayload?
    public var newswirePayload: ChatMeNewswireMessagePayload?
    public var receiptState: String
    public var reactions: [ChatMeReactionSummary]
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, conversationId, senderId, senderName, senderHandle, senderAvatarUrl, senderAvatarColor
        case clientMsgId, kind, body, mediaUrl, mediaName, mediaMime, mediaSize
        case durationSeconds, waveform, transcript
        case latitude, longitude, locationLabel, addressText, liveUntilUtc, isLiveLocationActive, speedMps, heading
        case poll, sharedContact, replyTo, forwardedFromName
        case isMailRteEncrypted, isPrivateRte, privateRteEnvelopeJson, mrteId, mrteVerified, mrteContainerUrl
        case editedAtUtc, deletedForEveryone, isStarred
        case isSilent, expiresAtUtc, ephemeralPolicy, otpCode, otpInterceptId
        case isViewOnce, isViewOnceConsumed, sendEffect, isHdMedia, topicId, threadRootId, threadRepliesCount, extraPayload
        case receiptState, reactions, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        senderId = try c.decodeIfPresent(Int.self, forKey: .senderId) ?? 0
        senderName = try c.decodeIfPresent(String.self, forKey: .senderName) ?? ""
        senderHandle = try c.decodeIfPresent(String.self, forKey: .senderHandle) ?? ""
        senderAvatarUrl = try c.decodeIfPresent(String.self, forKey: .senderAvatarUrl) ?? ""
        senderAvatarColor = try c.decodeIfPresent(String.self, forKey: .senderAvatarColor) ?? "#1A66FF"
        clientMsgId = try c.decodeIfPresent(String.self, forKey: .clientMsgId) ?? ""
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "text"
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        mediaName = try c.decodeIfPresent(String.self, forKey: .mediaName) ?? ""
        mediaMime = try c.decodeIfPresent(String.self, forKey: .mediaMime) ?? ""
        mediaSize = try c.decodeIfPresent(Int64.self, forKey: .mediaSize) ?? 0
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds) ?? 0
        waveform = try c.decodeIfPresent([Double].self, forKey: .waveform) ?? []
        transcript = try c.decodeIfPresent(String.self, forKey: .transcript) ?? ""
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        locationLabel = try c.decodeIfPresent(String.self, forKey: .locationLabel) ?? ""
        addressText = try c.decodeIfPresent(String.self, forKey: .addressText) ?? ""
        liveUntilUtc = try c.decodeIfPresent(String.self, forKey: .liveUntilUtc) ?? ""
        isLiveLocationActive = try c.decodeIfPresent(Bool.self, forKey: .isLiveLocationActive) ?? false
        speedMps = try c.decodeIfPresent(Double.self, forKey: .speedMps) ?? 0
        heading = try c.decodeIfPresent(Double.self, forKey: .heading) ?? -1
        poll = try c.decodeIfPresent(ChatMePollData.self, forKey: .poll)
        sharedContact = try c.decodeIfPresent(ChatMeSharedContact.self, forKey: .sharedContact)
        replyTo = try c.decodeIfPresent(ChatMeReplyQuote.self, forKey: .replyTo)
        forwardedFromName = try c.decodeIfPresent(String.self, forKey: .forwardedFromName) ?? ""
        isMailRteEncrypted = try c.decodeIfPresent(Bool.self, forKey: .isMailRteEncrypted) ?? false
        isPrivateRte = try c.decodeIfPresent(Bool.self, forKey: .isPrivateRte) ?? false
        privateRteEnvelopeJson = try c.decodeIfPresent(String.self, forKey: .privateRteEnvelopeJson)
        mrteId = try c.decodeIfPresent(String.self, forKey: .mrteId) ?? ""
        mrteVerified = try c.decodeIfPresent(Bool.self, forKey: .mrteVerified) ?? false
        mrteContainerUrl = try c.decodeIfPresent(String.self, forKey: .mrteContainerUrl) ?? ""
        editedAtUtc = try c.decodeIfPresent(String.self, forKey: .editedAtUtc) ?? ""
        deletedForEveryone = try c.decodeIfPresent(Bool.self, forKey: .deletedForEveryone) ?? false
        isStarred = try c.decodeIfPresent(Bool.self, forKey: .isStarred) ?? false
        isSilent = try c.decodeIfPresent(Bool.self, forKey: .isSilent) ?? false
        expiresAtUtc = try c.decodeIfPresent(String.self, forKey: .expiresAtUtc) ?? ""
        ephemeralPolicy = try c.decodeIfPresent(String.self, forKey: .ephemeralPolicy) ?? ""
        otpCode = try c.decodeIfPresent(String.self, forKey: .otpCode) ?? ""
        otpInterceptId = try c.decodeIfPresent(String.self, forKey: .otpInterceptId) ?? ""
        isViewOnce = try c.decodeIfPresent(Bool.self, forKey: .isViewOnce) ?? false
        isViewOnceConsumed = try c.decodeIfPresent(Bool.self, forKey: .isViewOnceConsumed) ?? false
        sendEffect = try c.decodeIfPresent(String.self, forKey: .sendEffect) ?? ""
        isHdMedia = try c.decodeIfPresent(Bool.self, forKey: .isHdMedia) ?? false
        topicId = try c.decodeIfPresent(Int.self, forKey: .topicId)
        threadRootId = try c.decodeIfPresent(Int.self, forKey: .threadRootId)
        threadRepliesCount = try c.decodeIfPresent(Int.self, forKey: .threadRepliesCount) ?? 0
        let decodedKindLower = kind.lowercased()
        if decodedKindLower == "event" {
            eventPayload = try? c.decodeIfPresent(ChatMeEventPayload.self, forKey: .extraPayload)
        } else {
            eventPayload = nil
        }
        if decodedKindLower == "game" {
            gamePayload = try? c.decodeIfPresent(ChatMeMiniGamePayload.self, forKey: .extraPayload)
        } else {
            gamePayload = nil
        }
        if decodedKindLower == "music" {
            musicPayload = try? c.decodeIfPresent(ChatMeMusicPayload.self, forKey: .extraPayload)
        } else {
            musicPayload = nil
        }
        if decodedKindLower == "task" {
            taskPayload = try? c.decodeIfPresent(ChatMeTaskPayload.self, forKey: .extraPayload)
        } else {
            taskPayload = nil
        }
        if decodedKindLower == "book" {
            bookPayload = try? c.decodeIfPresent(ChatMeBookPayload.self, forKey: .extraPayload)
        } else {
            bookPayload = nil
        }
        if decodedKindLower == "newswire" {
            newswirePayload = try? c.decodeIfPresent(ChatMeNewswireMessagePayload.self, forKey: .extraPayload)
        } else {
            newswirePayload = nil
        }
        receiptState = try c.decodeIfPresent(String.self, forKey: .receiptState) ?? "delivered"
        reactions = try c.decodeIfPresent([ChatMeReactionSummary].self, forKey: .reactions) ?? []
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(conversationId, forKey: .conversationId)
        try c.encode(senderId, forKey: .senderId)
        try c.encode(senderName, forKey: .senderName)
        try c.encode(senderHandle, forKey: .senderHandle)
        try c.encode(senderAvatarUrl, forKey: .senderAvatarUrl)
        try c.encode(senderAvatarColor, forKey: .senderAvatarColor)
        try c.encode(clientMsgId, forKey: .clientMsgId)
        try c.encode(kind, forKey: .kind)
        try c.encode(body, forKey: .body)
        try c.encode(mediaUrl, forKey: .mediaUrl)
        try c.encode(mediaName, forKey: .mediaName)
        try c.encode(mediaMime, forKey: .mediaMime)
        try c.encode(mediaSize, forKey: .mediaSize)
        try c.encode(durationSeconds, forKey: .durationSeconds)
        try c.encode(waveform, forKey: .waveform)
        try c.encode(transcript, forKey: .transcript)
        try c.encodeIfPresent(latitude, forKey: .latitude)
        try c.encodeIfPresent(longitude, forKey: .longitude)
        try c.encode(locationLabel, forKey: .locationLabel)
        try c.encode(addressText, forKey: .addressText)
        try c.encode(liveUntilUtc, forKey: .liveUntilUtc)
        try c.encode(isLiveLocationActive, forKey: .isLiveLocationActive)
        try c.encode(speedMps, forKey: .speedMps)
        try c.encode(heading, forKey: .heading)
        try c.encodeIfPresent(poll, forKey: .poll)
        try c.encodeIfPresent(sharedContact, forKey: .sharedContact)
        try c.encodeIfPresent(replyTo, forKey: .replyTo)
        try c.encode(forwardedFromName, forKey: .forwardedFromName)
        try c.encode(isMailRteEncrypted, forKey: .isMailRteEncrypted)
        try c.encode(isPrivateRte, forKey: .isPrivateRte)
        try c.encodeIfPresent(privateRteEnvelopeJson, forKey: .privateRteEnvelopeJson)
        try c.encode(mrteId, forKey: .mrteId)
        try c.encode(mrteVerified, forKey: .mrteVerified)
        try c.encode(mrteContainerUrl, forKey: .mrteContainerUrl)
        try c.encode(editedAtUtc, forKey: .editedAtUtc)
        try c.encode(deletedForEveryone, forKey: .deletedForEveryone)
        try c.encode(isStarred, forKey: .isStarred)
        try c.encode(isSilent, forKey: .isSilent)
        try c.encode(expiresAtUtc, forKey: .expiresAtUtc)
        try c.encode(ephemeralPolicy, forKey: .ephemeralPolicy)
        try c.encode(otpCode, forKey: .otpCode)
        try c.encode(otpInterceptId, forKey: .otpInterceptId)
        try c.encode(isViewOnce, forKey: .isViewOnce)
        try c.encode(isViewOnceConsumed, forKey: .isViewOnceConsumed)
        try c.encode(sendEffect, forKey: .sendEffect)
        try c.encode(isHdMedia, forKey: .isHdMedia)
        try c.encodeIfPresent(topicId, forKey: .topicId)
        try c.encodeIfPresent(threadRootId, forKey: .threadRootId)
        try c.encode(threadRepliesCount, forKey: .threadRepliesCount)
        if let eventPayload {
            try c.encode(eventPayload, forKey: .extraPayload)
        } else if let gamePayload {
            try c.encode(gamePayload, forKey: .extraPayload)
        } else if let musicPayload {
            try c.encode(musicPayload, forKey: .extraPayload)
        } else if let taskPayload {
            try c.encode(taskPayload, forKey: .extraPayload)
        } else if let bookPayload {
            try c.encode(bookPayload, forKey: .extraPayload)
        } else if let newswirePayload {
            try c.encode(newswirePayload, forKey: .extraPayload)
        }
        try c.encode(receiptState, forKey: .receiptState)
        try c.encode(reactions, forKey: .reactions)
        try c.encode(createdAtUtc, forKey: .createdAtUtc)
    }
}

public struct ChatMeStoryItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var authorId: Int
    public var kind: String
    public var caption: String
    public var backgroundGradient: String
    public var mediaUrl: String
    public var musicTitle: String
    public var musicArtist: String
    public var musicPreviewUrl: String
    public var musicCoverUrl: String
    public var locationLabel: String
    public var audience: String
    public var hasQuestionBox: Bool
    public var questionPrompt: String
    public var filterPreset: String
    public var createdAtUtc: String
    public var expiresAtUtc: String
    public var viewedByMe: Bool
    public var myReaction: String
    public var viewCount: Int
    public var likeCount: Int
    public var likedByMe: Bool
    public var canDelete: Bool

    enum CodingKeys: String, CodingKey {
        case id, authorId, kind, caption, backgroundGradient, mediaUrl
        case musicTitle, musicArtist, musicPreviewUrl, musicCoverUrl, locationLabel
        case audience, hasQuestionBox, questionPrompt, filterPreset
        case createdAtUtc, expiresAtUtc, viewedByMe, myReaction, viewCount
        case likeCount, likedByMe, canDelete
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        authorId = try c.decodeIfPresent(Int.self, forKey: .authorId) ?? 0
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "image"
        caption = try c.decodeIfPresent(String.self, forKey: .caption) ?? ""
        backgroundGradient = try c.decodeIfPresent(String.self, forKey: .backgroundGradient) ?? "viple_cobalt"
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        musicTitle = try c.decodeIfPresent(String.self, forKey: .musicTitle) ?? ""
        musicArtist = try c.decodeIfPresent(String.self, forKey: .musicArtist) ?? ""
        musicPreviewUrl = try c.decodeIfPresent(String.self, forKey: .musicPreviewUrl) ?? ""
        musicCoverUrl = try c.decodeIfPresent(String.self, forKey: .musicCoverUrl) ?? ""
        locationLabel = try c.decodeIfPresent(String.self, forKey: .locationLabel) ?? ""
        audience = try c.decodeIfPresent(String.self, forKey: .audience) ?? "everyone"
        hasQuestionBox = try c.decodeIfPresent(Bool.self, forKey: .hasQuestionBox) ?? false
        questionPrompt = try c.decodeIfPresent(String.self, forKey: .questionPrompt) ?? "Posez-moi une question !"
        filterPreset = try c.decodeIfPresent(String.self, forKey: .filterPreset) ?? "none"
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        expiresAtUtc = try c.decodeIfPresent(String.self, forKey: .expiresAtUtc) ?? ""
        viewedByMe = try c.decodeIfPresent(Bool.self, forKey: .viewedByMe) ?? false
        myReaction = try c.decodeIfPresent(String.self, forKey: .myReaction) ?? ""
        viewCount = try c.decodeIfPresent(Int.self, forKey: .viewCount) ?? 0
        likeCount = try c.decodeIfPresent(Int.self, forKey: .likeCount) ?? 0
        likedByMe = try c.decodeIfPresent(Bool.self, forKey: .likedByMe) ?? false
        canDelete = try c.decodeIfPresent(Bool.self, forKey: .canDelete) ?? false
    }
}

public struct ChatMeStoryMusicTrack: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var artist: String
    public var album: String
    public var coverUrl: String
    public var previewUrl: String
    public var durationMs: Int

    enum CodingKeys: String, CodingKey {
        case id, title, artist, album, coverUrl, previewUrl, durationMs
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? ""
        album = try c.decodeIfPresent(String.self, forKey: .album) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        previewUrl = try c.decodeIfPresent(String.self, forKey: .previewUrl) ?? ""
        durationMs = try c.decodeIfPresent(Int.self, forKey: .durationMs) ?? 30000
    }
}

public struct ChatMeStoryMusicSearchResponse: Codable, Sendable {
    public var ok: Bool
    public var tracks: [ChatMeStoryMusicTrack]
}

public struct ChatMeStoryLikeResponse: Codable, Sendable {
    public var ok: Bool
    public var storyId: Int?
    public var liked: Bool?
    public var likeCount: Int?
}

public struct ChatMeStoryGroup: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { author.id }
    public var author: ChatMeUser
    public var hasUnseen: Bool
    public var hasCloseFriendsStory: Bool
    public var items: [ChatMeStoryItem]

    enum CodingKeys: String, CodingKey {
        case author, hasUnseen, hasCloseFriendsStory, items
    }

    public init(author: ChatMeUser, hasUnseen: Bool, hasCloseFriendsStory: Bool = false, items: [ChatMeStoryItem]) {
        self.author = author
        self.hasUnseen = hasUnseen
        self.hasCloseFriendsStory = hasCloseFriendsStory
        self.items = items
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author) ?? ChatMeUser()
        hasUnseen = try c.decodeIfPresent(Bool.self, forKey: .hasUnseen) ?? false
        hasCloseFriendsStory = try c.decodeIfPresent(Bool.self, forKey: .hasCloseFriendsStory) ?? false
        items = try c.decodeIfPresent([ChatMeStoryItem].self, forKey: .items) ?? []
    }
}

public struct ChatMeCallRecord: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var conversationId: Int
    public var peer: ChatMeUser?
    public var caller: ChatMeUser?
    public var callee: ChatMeUser?
    public var isOutgoing: Bool
    public var isVideo: Bool
    public var status: String
    public var visioRoomCode: String
    public var visioRelayWsUrl: String
    public var startedAtUtc: String
    public var durationSeconds: Int

    enum CodingKeys: String, CodingKey {
        case id, conversationId, peer, caller, callee, isOutgoing, isVideo, status
        case visioRoomCode, visioRelayWsUrl, startedAtUtc, durationSeconds
    }

    public init(
        id: String,
        conversationId: Int,
        peer: ChatMeUser?,
        caller: ChatMeUser? = nil,
        callee: ChatMeUser? = nil,
        isOutgoing: Bool,
        isVideo: Bool,
        status: String,
        visioRoomCode: String = "",
        visioRelayWsUrl: String = "",
        startedAtUtc: String,
        durationSeconds: Int = 0
    ) {
        self.id = id
        self.conversationId = conversationId
        self.peer = peer
        self.caller = caller
        self.callee = callee
        self.isOutgoing = isOutgoing
        self.isVideo = isVideo
        self.status = status
        self.visioRoomCode = visioRoomCode
        self.visioRelayWsUrl = visioRelayWsUrl
        self.startedAtUtc = startedAtUtc
        self.durationSeconds = durationSeconds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        peer = try c.decodeIfPresent(ChatMeUser.self, forKey: .peer)
        caller = try c.decodeIfPresent(ChatMeUser.self, forKey: .caller)
        callee = try c.decodeIfPresent(ChatMeUser.self, forKey: .callee)
        isOutgoing = try c.decodeIfPresent(Bool.self, forKey: .isOutgoing) ?? false
        isVideo = try c.decodeIfPresent(Bool.self, forKey: .isVideo) ?? false
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "ended"
        visioRoomCode = try c.decodeIfPresent(String.self, forKey: .visioRoomCode) ?? ""
        visioRelayWsUrl = try c.decodeIfPresent(String.self, forKey: .visioRelayWsUrl) ?? ""
        startedAtUtc = try c.decodeIfPresent(String.self, forKey: .startedAtUtc) ?? ""
        durationSeconds = try c.decodeIfPresent(Int.self, forKey: .durationSeconds) ?? 0
    }
}

public struct ChatMeConnectedDevice: Codable, Identifiable, Hashable, Sendable {
    public var id: String { deviceId }
    public var deviceId: String
    public var deviceName: String
    public var hardwareModel: String
    public var osVersion: String
    public var appVersion: String
    public var lastActiveUtc: String
    public var isCurrentDevice: Bool
}

public struct ChatMeFriendLocationPin: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { user.id }
    public var user: ChatMeUser
    public var latitude: Double
    public var longitude: Double
    public var accuracy: Double
    public var label: String
    public var updatedAtUtc: String
    public var liveUntilUtc: String
    public var speedMps: Double
    public var heading: Double
    public var addressText: String

    enum CodingKeys: String, CodingKey {
        case user, latitude, longitude, accuracy, label, updatedAtUtc
        case liveUntilUtc, speedMps, heading, addressText
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        user = try c.decodeIfPresent(ChatMeUser.self, forKey: .user) ?? ChatMeUser()
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude) ?? 48.8566
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude) ?? 2.3522
        accuracy = try c.decodeIfPresent(Double.self, forKey: .accuracy) ?? 20
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
        liveUntilUtc = try c.decodeIfPresent(String.self, forKey: .liveUntilUtc) ?? ""
        speedMps = try c.decodeIfPresent(Double.self, forKey: .speedMps) ?? 0
        heading = try c.decodeIfPresent(Double.self, forKey: .heading) ?? -1
        addressText = try c.decodeIfPresent(String.self, forKey: .addressText) ?? ""
    }
}

public struct ChatMeConversationDraft: Codable, Hashable, Sendable {
    public var text: String
    public var replyToMessageId: Int?
    public var updatedAt: Date

    public init(text: String, replyToMessageId: Int? = nil, updatedAt: Date = Date()) {
        self.text = text
        self.replyToMessageId = replyToMessageId
        self.updatedAt = updatedAt
    }
}

public struct ChatMeInlineTranslation: Codable, Hashable, Sendable {
    public var translatedText: String
    public var detectedSourceLang: String
    public var targetLang: String

    public init(translatedText: String, detectedSourceLang: String, targetLang: String) {
        self.translatedText = translatedText
        self.detectedSourceLang = detectedSourceLang
        self.targetLang = targetLang
    }
}

public struct ChatMeTranslateResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var translatedText: String?
    public var detectedSourceLang: String?
    public var targetLang: String?
}

public struct ChatMeGifItem: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var category: String
    public var tags: [String]
    public var url: String
    public var previewUrl: String
    public var width: Int
    public var height: Int

    enum CodingKeys: String, CodingKey {
        case id, title, category, tags, url, previewUrl, width, height
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "GIF"
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Tendances"
        tags = try c.decodeIfPresent([String].self, forKey: .tags) ?? []
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        previewUrl = try c.decodeIfPresent(String.self, forKey: .previewUrl) ?? ""
        width = try c.decodeIfPresent(Int.self, forKey: .width) ?? 320
        height = try c.decodeIfPresent(Int.self, forKey: .height) ?? 240
    }
}

public struct ChatMeSupportMessage: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var senderRole: String
    public var senderName: String
    public var body: String
    public var createdAtUtc: String
}

public struct ChatMeSupportTicket: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var subject: String
    public var category: String
    public var status: String
    public var createdAtUtc: String
    public var updatedAtUtc: String
    public var messages: [ChatMeSupportMessage]
}

public struct ChatMeNewsArticle: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var summary: String
    public var body: String
    public var category: String
    public var coverUrl: String
    public var authorEmail: String
    public var broadcastedCount: Int
    public var createdAtUtc: String
}

// MARK: - Enveloppes Réponses API

public struct ChatMeAuthResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var needsOnboarding: Bool?
    public var requiresOidcConsent: Bool?
    public var consentHandoffTicket: String?
    public var consentAuthorizeUrl: String?
    public var email: String?
    public var token: String?
    public var vipleToken: String?
    public var isAdmin: Bool?
    public var user: ChatMeUser?
    public var appleUserId: String?
    public var appleEmail: String?
    public var suggestedFirstName: String?
    public var suggestedLastName: String?
}

public struct ChatMeSSODiscoverResponse: Codable, Sendable {
    public var ok: Bool
    public var hasDetectedAccount: Bool
    public var account: ChatMeCrossAppAccount?
}

public struct ChatMeScheduledMessage: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var conversationId: Int
    public var senderId: Int
    public var clientMsgId: String
    public var kind: String
    public var body: String
    public var mediaUrl: String
    public var mediaName: String
    public var mediaMime: String
    public var mediaSize: Int64
    public var durationSeconds: Double
    public var replyToId: Int?
    public var replyTo: ChatMeReplyQuote?
    public var isPrivateRte: Bool
    public var privateRteEnvelopeJson: String?
    public var scheduledForUtc: String
    public var status: String
    public var createdAtUtc: String
    public var updatedAtUtc: String

    public var scheduledDate: Date? {
        ChatMeDateFormatter.parseISO(scheduledForUtc)
    }

    enum CodingKeys: String, CodingKey {
        case id, conversationId, senderId, clientMsgId, kind, body
        case mediaUrl, mediaName, mediaMime, mediaSize, durationSeconds
        case replyToId, replyTo, isPrivateRte, privateRteEnvelopeJson
        case scheduledForUtc, status, createdAtUtc, updatedAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        senderId = try c.decodeIfPresent(Int.self, forKey: .senderId) ?? 0
        clientMsgId = try c.decodeIfPresent(String.self, forKey: .clientMsgId) ?? ""
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "text"
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        mediaName = try c.decodeIfPresent(String.self, forKey: .mediaName) ?? ""
        mediaMime = try c.decodeIfPresent(String.self, forKey: .mediaMime) ?? ""
        mediaSize = try c.decodeIfPresent(Int64.self, forKey: .mediaSize) ?? 0
        durationSeconds = try c.decodeIfPresent(Double.self, forKey: .durationSeconds) ?? 0
        replyToId = try c.decodeIfPresent(Int.self, forKey: .replyToId)
        replyTo = try c.decodeIfPresent(ChatMeReplyQuote.self, forKey: .replyTo)
        isPrivateRte = try c.decodeIfPresent(Bool.self, forKey: .isPrivateRte) ?? false
        privateRteEnvelopeJson = try c.decodeIfPresent(String.self, forKey: .privateRteEnvelopeJson)
        scheduledForUtc = try c.decodeIfPresent(String.self, forKey: .scheduledForUtc) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "pending"
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
    }
}

public struct ChatMeScheduledMessagesResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var scheduled: Bool?
    public var scheduledMessage: ChatMeScheduledMessage?
    public var scheduledMessages: [ChatMeScheduledMessage]?
    public var message: ChatMeMessage?
    public var deletedId: Int?
}

public struct ChatMeBootstrapResponse: Codable, Sendable {
    public var ok: Bool
    public var me: ChatMeUser?
    public var isAdmin: Bool?
    public var isAdminMode: Bool?
    public var adminActorEmail: String?
    public var canUsePrivateRte: Bool?
    public var conversations: [ChatMeConversation]
    public var contacts: [ChatMeUser]
    public var incomingRequests: [ChatMeUser]
    public var outgoingRequests: [ChatMeUser]
    public var blockedUsers: [ChatMeUser]?
    public var friendsLocations: [ChatMeFriendLocationPin]?
    public var stories: [ChatMeStoryGroup]
    public var feed: [ChatMeFeedPost]?
    public var calls: [ChatMeCallRecord]
    public var news: [ChatMeNewsArticle]?
    public var starredMessageIds: [Int]
    public var scheduledMessages: [ChatMeScheduledMessage]?
    public var reminders: [ChatMeMessageReminder]?
    public var otpRoutingDecision: String?
    public var otpInterceptedMails: [ChatMeOtpInterceptedMail]?
    public var deliverySubscriptions: [ChatMeDeliverySubscription]?
    public var chatFolders: [ChatMeFolder]?
    public var customStickers: [ChatMeCustomSticker]?
    public var themes: [ChatMeThemePreset]
    public var communities: [ChatMeCommunity]?
    public var clips: [ChatMeClipItem]?
    public var instantLive: ChatMeInstantLiveState?
    public var liveRooms: [ChatMeLiveRoom]?
    public var customFeeds: [ChatMeCustomFeed]?
    public var trendingHashtags: [ChatMeTrendingHashtag]?
    public var streaksPlanet: ChatMeStreaksPlanetResponse?
    public var collabAlbums: [ChatMeCollabAlbum]?
    public var mapMoments: [ChatMeMapMoment]?
    public var closeFriends: [ChatMeUser]?
    public var storyQuestionsInbox: [ChatMeStoryQuestionItem]?
    public var serverTimeUtc: String?
}

public struct ChatMeOtpInterceptedMail: Codable, Identifiable, Hashable, Sendable {
    public var id: String { interceptId }
    public var interceptId: String
    public var conversationId: Int
    public var messageId: Int
    public var mailboxEmail: String
    public var senderEmail: String
    public var senderBrand: String
    public var senderDomain: String
    public var isCertified: Bool
    public var bimiAvatarUrl: String
    public var subject: String
    public var otpCode: String
    public var isExpired: Bool
    public var snippet: String
    public var receivedAtUtc: String
    public var expiresAtUtc: String
    public var restoredToMail: Bool
    public var restoredAtUtc: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case interceptId, conversationId, messageId, mailboxEmail
        case senderEmail, senderBrand, senderDomain, isCertified, bimiAvatarUrl
        case subject, otpCode, isExpired, snippet, receivedAtUtc, expiresAtUtc
        case restoredToMail, restoredAtUtc, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        interceptId = try c.decodeIfPresent(String.self, forKey: .interceptId) ?? UUID().uuidString
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        messageId = try c.decodeIfPresent(Int.self, forKey: .messageId) ?? 0
        mailboxEmail = try c.decodeIfPresent(String.self, forKey: .mailboxEmail) ?? ""
        senderEmail = try c.decodeIfPresent(String.self, forKey: .senderEmail) ?? ""
        senderBrand = try c.decodeIfPresent(String.self, forKey: .senderBrand) ?? "Entreprise"
        senderDomain = try c.decodeIfPresent(String.self, forKey: .senderDomain) ?? ""
        isCertified = try c.decodeIfPresent(Bool.self, forKey: .isCertified) ?? false
        bimiAvatarUrl = try c.decodeIfPresent(String.self, forKey: .bimiAvatarUrl) ?? ""
        subject = try c.decodeIfPresent(String.self, forKey: .subject) ?? ""
        otpCode = try c.decodeIfPresent(String.self, forKey: .otpCode) ?? ""
        isExpired = try c.decodeIfPresent(Bool.self, forKey: .isExpired) ?? false
        snippet = try c.decodeIfPresent(String.self, forKey: .snippet) ?? ""
        receivedAtUtc = try c.decodeIfPresent(String.self, forKey: .receivedAtUtc) ?? ""
        expiresAtUtc = try c.decodeIfPresent(String.self, forKey: .expiresAtUtc) ?? ""
        restoredToMail = try c.decodeIfPresent(Bool.self, forKey: .restoredToMail) ?? false
        restoredAtUtc = try c.decodeIfPresent(String.self, forKey: .restoredAtUtc) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeOtpStatusResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var otpRoutingDecision: String?
    public var interceptedMails: [ChatMeOtpInterceptedMail]?
    public var conversations: [ChatMeConversation]?
}

public struct ChatMeMessageReminder: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var conversationId: Int
    public var conversationTitle: String
    public var messageId: Int
    public var senderName: String
    public var messageSnippet: String
    public var remindAtUtc: String
    public var label: String
    public var status: String // "pending" | "fired"
    public var firedAtUtc: String
    public var createdAtUtc: String

    public var isFired: Bool { status == "fired" }

    enum CodingKeys: String, CodingKey {
        case id, conversationId, conversationTitle, messageId, senderName, messageSnippet
        case remindAtUtc, label, status, firedAtUtc, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        conversationTitle = try c.decodeIfPresent(String.self, forKey: .conversationTitle) ?? "Discussion"
        messageId = try c.decodeIfPresent(Int.self, forKey: .messageId) ?? 0
        senderName = try c.decodeIfPresent(String.self, forKey: .senderName) ?? "Contact"
        messageSnippet = try c.decodeIfPresent(String.self, forKey: .messageSnippet) ?? ""
        remindAtUtc = try c.decodeIfPresent(String.self, forKey: .remindAtUtc) ?? ""
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "pending"
        firedAtUtc = try c.decodeIfPresent(String.self, forKey: .firedAtUtc) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeRemindersResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var reminder: ChatMeMessageReminder?
    public var reminders: [ChatMeMessageReminder]?
}

public struct ChatMeDeliverySubscription: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var trackingKey: String
    public var orderId: Int?
    public var accessCode: String
    public var trackingNumber: String
    public var carrier: String
    public var label: String
    public var lastStatus: String
    public var lastLocation: String
    public var deliveryUrl: String
    public var updatedAtUtc: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, trackingKey, orderId, accessCode, trackingNumber, carrier, label
        case lastStatus, lastLocation, deliveryUrl, updatedAtUtc, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        trackingKey = try c.decodeIfPresent(String.self, forKey: .trackingKey) ?? ""
        orderId = try c.decodeIfPresent(Int.self, forKey: .orderId)
        accessCode = try c.decodeIfPresent(String.self, forKey: .accessCode) ?? ""
        trackingNumber = try c.decodeIfPresent(String.self, forKey: .trackingNumber) ?? ""
        carrier = try c.decodeIfPresent(String.self, forKey: .carrier) ?? "Viple Delivery"
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        lastStatus = try c.decodeIfPresent(String.self, forKey: .lastStatus) ?? ""
        lastLocation = try c.decodeIfPresent(String.self, forKey: .lastLocation) ?? ""
        deliveryUrl = try c.decodeIfPresent(String.self, forKey: .deliveryUrl) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeDeliveryResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var conversationId: Int?
    public var conversation: ChatMeConversation?
    public var subscription: ChatMeDeliverySubscription?
    public var subscriptions: [ChatMeDeliverySubscription]?
}

public struct ChatMeWidgetFavoriteItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { userId }
    public var userId: Int
    public var conversationId: Int
    public var displayName: String
    public var shortName: String
    public var handle: String
    public var avatarColor: String
    public var initials: String
    public var isFavorite: Bool
    public var isOnline: Bool
    public var unreadCount: Int

    public init(
        userId: Int,
        conversationId: Int,
        displayName: String,
        shortName: String,
        handle: String,
        avatarColor: String,
        initials: String,
        isFavorite: Bool,
        isOnline: Bool,
        unreadCount: Int
    ) {
        self.userId = userId
        self.conversationId = conversationId
        self.displayName = displayName
        self.shortName = shortName
        self.handle = handle
        self.avatarColor = avatarColor
        self.initials = initials
        self.isFavorite = isFavorite
        self.isOnline = isOnline
        self.unreadCount = unreadCount
    }
}

public struct ChatMeAdminReportItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var reporter: ChatMeUser?
    public var reportedUser: ChatMeUser?
    public var conversationId: Int?
    public var messageId: Int?
    public var messagePreview: String
    public var category: String
    public var details: String
    public var status: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, reporter, reportedUser, conversationId, messageId, messagePreview, category, details, status, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        reporter = try c.decodeIfPresent(ChatMeUser.self, forKey: .reporter)
        reportedUser = try c.decodeIfPresent(ChatMeUser.self, forKey: .reportedUser)
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId)
        messageId = try c.decodeIfPresent(Int.self, forKey: .messageId)
        messagePreview = try c.decodeIfPresent(String.self, forKey: .messagePreview) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Signalement"
        details = try c.decodeIfPresent(String.self, forKey: .details) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "open"
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeAdminLogItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var actorUserId: Int
    public var actorEmail: String
    public var actorName: String
    public var action: String
    public var targetType: String
    public var targetLabel: String
    public var details: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, actorUserId, actorEmail, actorName, action, targetType, targetLabel, details, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        actorUserId = try c.decodeIfPresent(Int.self, forKey: .actorUserId) ?? 0
        actorEmail = try c.decodeIfPresent(String.self, forKey: .actorEmail) ?? ""
        actorName = try c.decodeIfPresent(String.self, forKey: .actorName) ?? ""
        action = try c.decodeIfPresent(String.self, forKey: .action) ?? ""
        targetType = try c.decodeIfPresent(String.self, forKey: .targetType) ?? ""
        targetLabel = try c.decodeIfPresent(String.self, forKey: .targetLabel) ?? ""
        details = try c.decodeIfPresent(String.self, forKey: .details) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeAdminTicketItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var user: ChatMeUser?
    public var subject: String
    public var category: String
    public var status: String
    public var createdAtUtc: String
    public var updatedAtUtc: String
    public var messages: [ChatMeSupportMessage]

    enum CodingKeys: String, CodingKey {
        case id, user, subject, category, status, createdAtUtc, updatedAtUtc, messages
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        user = try c.decodeIfPresent(ChatMeUser.self, forKey: .user)
        subject = try c.decodeIfPresent(String.self, forKey: .subject) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? ""
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "open"
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
        messages = try c.decodeIfPresent([ChatMeSupportMessage].self, forKey: .messages) ?? []
    }
}

public struct ChatMeAdminOverviewResponse: Codable, Sendable {
    public var ok: Bool
    public var reports: [ChatMeAdminReportItem]?
    public var logs: [ChatMeAdminLogItem]?
    public var tickets: [ChatMeAdminTicketItem]?
    public var articles: [ChatMeNewsArticle]?
}

public struct ChatMeAdminPinStatusResponse: Codable, Sendable {
    public var ok: Bool
    public var verified: Bool
    public var nonce: String?
    public var proof: String?
    public var expired: Bool?
}

public struct ChatMeAdminActivateResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var adminToken: String?
    public var bootstrap: ChatMeBootstrapResponse?
}

public struct ChatMeMessagesResponse: Codable, Sendable {
    public var ok: Bool
    public var messages: [ChatMeMessage]
}

public struct ChatMeSingleMessageResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var mediaUrl: String?
    public var kind: String?
    public var message: ChatMeMessage?
}

public struct ChatMeConversationEnvelope: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var conversation: ChatMeConversation?
}

public struct ChatMeConversationSearchOverviewResponse: Codable, Sendable {
    public var ok: Bool
    public var query: String?
    public var sharedMedia: [ChatMeMessage]
    public var sharedVoices: [ChatMeMessage]
    public var messages: [ChatMeMessage]
}

public struct ChatMeUsersSearchResponse: Codable, Sendable {
    public var ok: Bool
    public var users: [ChatMeUser]
}

public struct ChatMeUserProfileEnvelope: Codable, Sendable {
    public var ok: Bool
    public var profile: ChatMeUser?
}

public struct ChatMeContactsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var contacts: [ChatMeUser]
    public var incomingRequests: [ChatMeUser]
    public var outgoingRequests: [ChatMeUser]
    public var blockedUsers: [ChatMeUser]?
}

public struct ChatMeFriendsMapResponse: Codable, Sendable {
    public var ok: Bool
    public var friends: [ChatMeFriendLocationPin]
}

public struct ChatMeGifsResponse: Codable, Sendable {
    public var ok: Bool
    public var gifs: [ChatMeGifItem]
}

public struct ChatMeLivriaBooksResponse: Codable, Sendable {
    public var ok: Bool
    public var books: [ChatMeLivriaBook]
}

public struct ChatMeStoriesResponse: Codable, Sendable {
    public var ok: Bool
    public var stories: [ChatMeStoryGroup]
}

public struct ChatMeCallsResponse: Codable, Sendable {
    public var ok: Bool
    public var calls: [ChatMeCallRecord]
}

public struct ChatMeStartCallResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var call: ChatMeCallRecord?
}

public struct ChatMeDevicesResponse: Codable, Sendable {
    public var ok: Bool
    public var devices: [ChatMeConnectedDevice]
}

public struct ChatMeSupportTicketsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var ticket: ChatMeSupportTicket?
    public var tickets: [ChatMeSupportTicket]?
}

public struct ChatMeNewsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var article: ChatMeNewsArticle?
    public var articles: [ChatMeNewsArticle]?
}

// MARK: - Modèles du « Fil » (Publications texte, photos, réactions, commentaires & actualités)

public struct ChatMeFeedReaction: Codable, Hashable, Sendable {
    public var emoji: String
    public var count: Int
    public var reactedByMe: Bool
}

public struct ChatMeAwardSummary: Codable, Identifiable, Hashable, Sendable {
    public var id: String { code }
    public var code: String
    public var count: Int
    public var emoji: String

    enum CodingKeys: String, CodingKey {
        case code, count, emoji
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? "gold_star"
        count = try c.decodeIfPresent(Int.self, forKey: .count) ?? 1
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "🌟"
    }
}

public struct ChatMeProductTag: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var kind: String // "livria_book" | "product" | "place"
    public var label: String
    public var subtitle: String
    public var priceText: String
    public var url: String
    public var xPercent: Double
    public var yPercent: Double

    public init(
        id: String = UUID().uuidString,
        kind: String = "livria_book",
        label: String,
        subtitle: String = "",
        priceText: String = "",
        url: String = "",
        xPercent: Double = 0.5,
        yPercent: Double = 0.72
    ) {
        self.id = id
        self.kind = kind
        self.label = label
        self.subtitle = subtitle
        self.priceText = priceText
        self.url = url
        self.xPercent = xPercent
        self.yPercent = yPercent
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, label, subtitle, priceText, url, xPercent, yPercent
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "product"
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        priceText = try c.decodeIfPresent(String.self, forKey: .priceText) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        xPercent = try c.decodeIfPresent(Double.self, forKey: .xPercent) ?? 0.5
        yPercent = try c.decodeIfPresent(Double.self, forKey: .yPercent) ?? 0.72
    }
}

public struct ChatMeQuotedPostSummary: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var authorName: String
    public var authorHandle: String
    public var title: String
    public var body: String
    public var mediaUrl: String
    public var communityId: Int
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, authorName, authorHandle, title, body, mediaUrl, communityId, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        authorName = try c.decodeIfPresent(String.self, forKey: .authorName) ?? ""
        authorHandle = try c.decodeIfPresent(String.self, forKey: .authorHandle) ?? ""
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        communityId = try c.decodeIfPresent(Int.self, forKey: .communityId) ?? 0
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeFeedComment: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var postId: Int
    public var author: ChatMeUser?
    public var body: String
    public var createdAtUtc: String
    public var canDelete: Bool
    public var parentCommentId: Int
    public var score: Int
    public var myVote: Int
    public var isOp: Bool
    public var isAcceptedAnswer: Bool

    enum CodingKeys: String, CodingKey {
        case id, postId, author, body, createdAtUtc, canDelete
        case parentCommentId, score, myVote, isOp, isAcceptedAnswer
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        postId = try c.decodeIfPresent(Int.self, forKey: .postId) ?? 0
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        canDelete = try c.decodeIfPresent(Bool.self, forKey: .canDelete) ?? false
        parentCommentId = try c.decodeIfPresent(Int.self, forKey: .parentCommentId) ?? 0
        score = try c.decodeIfPresent(Int.self, forKey: .score) ?? 1
        myVote = try c.decodeIfPresent(Int.self, forKey: .myVote) ?? 0
        isOp = try c.decodeIfPresent(Bool.self, forKey: .isOp) ?? false
        isAcceptedAnswer = try c.decodeIfPresent(Bool.self, forKey: .isAcceptedAnswer) ?? false
    }
}

public struct ChatMeFeedPost: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var kind: String
    public var isOfficialNews: Bool
    public var visibility: String
    public var title: String
    public var summary: String
    public var body: String
    public var mediaUrl: String
    public var mediaMime: String
    public var category: String
    public var newsArticleId: Int
    public var author: ChatMeUser?
    public var likesCount: Int
    public var likedByMe: Bool
    public var myReactionEmoji: String
    public var reactions: [ChatMeFeedReaction]
    public var commentsCount: Int
    public var comments: [ChatMeFeedComment]
    public var canDelete: Bool
    public var createdAtUtc: String
    // Wave 6 Social & Reddit (2026.12.4)
    public var communityId: Int
    public var communitySlug: String
    public var communityTitle: String
    public var communityEmoji: String
    public var authorMemberFlair: String
    public var authorMemberFlairColor: String
    public var postFlair: String
    public var postFlairColor: String
    public var isSpoiler: Bool
    public var isAma: Bool
    public var amaRole: String
    public var isMegathread: Bool
    public var isPinnedInCommunity: Bool
    public var isLocked: Bool
    public var isAnonymous: Bool
    public var moderationState: String
    public var isResolved: Bool
    public var acceptedCommentId: Int
    public var upvotes: Int
    public var downvotes: Int
    public var voteScore: Int
    public var myVote: Int
    public var awards: [ChatMeAwardSummary]
    public var repostOfPostId: Int
    public var crosspostOfPostId: Int
    public var quotedPost: ChatMeQuotedPostSummary?
    public var repostsCount: Int
    public var threadGroupId: String
    public var threadIndex: Int
    public var tags: [ChatMeProductTag]
    public var viewsCount: Int
    public var filterPreset: String
    public var canModerate: Bool

    enum CodingKeys: String, CodingKey {
        case id, kind, isOfficialNews, visibility, title, summary, body
        case mediaUrl, mediaMime, category, newsArticleId, author
        case likesCount, likedByMe, myReactionEmoji, reactions
        case commentsCount, comments, canDelete, createdAtUtc
        case communityId, communitySlug, communityTitle, communityEmoji
        case authorMemberFlair, authorMemberFlairColor, postFlair, postFlairColor
        case isSpoiler, isAma, amaRole, isMegathread, isPinnedInCommunity, isLocked
        case isAnonymous, moderationState, isResolved, acceptedCommentId
        case upvotes, downvotes, voteScore, myVote, awards
        case repostOfPostId, crosspostOfPostId, quotedPost, repostsCount
        case threadGroupId, threadIndex, tags, viewsCount, filterPreset, canModerate
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "post"
        isOfficialNews = try c.decodeIfPresent(Bool.self, forKey: .isOfficialNews) ?? (kind == "news")
        visibility = try c.decodeIfPresent(String.self, forKey: .visibility) ?? "everyone"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        body = try c.decodeIfPresent(String.self, forKey: .body) ?? ""
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        mediaMime = try c.decodeIfPresent(String.self, forKey: .mediaMime) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Publication"
        newsArticleId = try c.decodeIfPresent(Int.self, forKey: .newsArticleId) ?? 0
        author = try c.decodeIfPresent(ChatMeUser.self, forKey: .author)
        likesCount = try c.decodeIfPresent(Int.self, forKey: .likesCount) ?? 0
        likedByMe = try c.decodeIfPresent(Bool.self, forKey: .likedByMe) ?? false
        myReactionEmoji = try c.decodeIfPresent(String.self, forKey: .myReactionEmoji) ?? ""
        reactions = try c.decodeIfPresent([ChatMeFeedReaction].self, forKey: .reactions) ?? []
        commentsCount = try c.decodeIfPresent(Int.self, forKey: .commentsCount) ?? 0
        comments = try c.decodeIfPresent([ChatMeFeedComment].self, forKey: .comments) ?? []
        canDelete = try c.decodeIfPresent(Bool.self, forKey: .canDelete) ?? false
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        communityId = try c.decodeIfPresent(Int.self, forKey: .communityId) ?? 0
        communitySlug = try c.decodeIfPresent(String.self, forKey: .communitySlug) ?? ""
        communityTitle = try c.decodeIfPresent(String.self, forKey: .communityTitle) ?? ""
        communityEmoji = try c.decodeIfPresent(String.self, forKey: .communityEmoji) ?? ""
        authorMemberFlair = try c.decodeIfPresent(String.self, forKey: .authorMemberFlair) ?? ""
        authorMemberFlairColor = try c.decodeIfPresent(String.self, forKey: .authorMemberFlairColor) ?? "#00C9B1"
        postFlair = try c.decodeIfPresent(String.self, forKey: .postFlair) ?? ""
        postFlairColor = try c.decodeIfPresent(String.self, forKey: .postFlairColor) ?? "#1A66FF"
        isSpoiler = try c.decodeIfPresent(Bool.self, forKey: .isSpoiler) ?? false
        isAma = try c.decodeIfPresent(Bool.self, forKey: .isAma) ?? false
        amaRole = try c.decodeIfPresent(String.self, forKey: .amaRole) ?? ""
        isMegathread = try c.decodeIfPresent(Bool.self, forKey: .isMegathread) ?? false
        isPinnedInCommunity = try c.decodeIfPresent(Bool.self, forKey: .isPinnedInCommunity) ?? false
        isLocked = try c.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
        isAnonymous = try c.decodeIfPresent(Bool.self, forKey: .isAnonymous) ?? false
        moderationState = try c.decodeIfPresent(String.self, forKey: .moderationState) ?? "approved"
        isResolved = try c.decodeIfPresent(Bool.self, forKey: .isResolved) ?? false
        acceptedCommentId = try c.decodeIfPresent(Int.self, forKey: .acceptedCommentId) ?? 0
        upvotes = try c.decodeIfPresent(Int.self, forKey: .upvotes) ?? 0
        downvotes = try c.decodeIfPresent(Int.self, forKey: .downvotes) ?? 0
        voteScore = try c.decodeIfPresent(Int.self, forKey: .voteScore) ?? (likesCount + upvotes - downvotes)
        myVote = try c.decodeIfPresent(Int.self, forKey: .myVote) ?? 0
        awards = try c.decodeIfPresent([ChatMeAwardSummary].self, forKey: .awards) ?? []
        repostOfPostId = try c.decodeIfPresent(Int.self, forKey: .repostOfPostId) ?? 0
        crosspostOfPostId = try c.decodeIfPresent(Int.self, forKey: .crosspostOfPostId) ?? 0
        quotedPost = try c.decodeIfPresent(ChatMeQuotedPostSummary.self, forKey: .quotedPost)
        repostsCount = try c.decodeIfPresent(Int.self, forKey: .repostsCount) ?? 0
        threadGroupId = try c.decodeIfPresent(String.self, forKey: .threadGroupId) ?? ""
        threadIndex = try c.decodeIfPresent(Int.self, forKey: .threadIndex) ?? 0
        tags = try c.decodeIfPresent([ChatMeProductTag].self, forKey: .tags) ?? []
        viewsCount = try c.decodeIfPresent(Int.self, forKey: .viewsCount) ?? 1
        filterPreset = try c.decodeIfPresent(String.self, forKey: .filterPreset) ?? "none"
        canModerate = try c.decodeIfPresent(Bool.self, forKey: .canModerate) ?? canDelete
    }
}

public struct ChatMeFeedResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var notice: String?
    public var post: ChatMeFeedPost?
    public var posts: [ChatMeFeedPost]?
}

// MARK: - Modèles Wave 5 (`ChatMe 2026.12.3`) : Dossiers, Sujets, Stickers détourés, Événements RSVP, Mini-jeux, Écoute synchronisée, Multi-comptes, Stockage & IA

public struct ChatMeFolder: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var name: String
    public var icon: String
    public var colorHex: String
    public var includeGroups: Bool
    public var includeUnreadOnly: Bool
    public var conversationIds: [Int]
    public var sortOrder: Int

    public init(
        id: Int = 0,
        name: String,
        icon: String = "folder.fill",
        colorHex: String = "#1A66FF",
        includeGroups: Bool = false,
        includeUnreadOnly: Bool = false,
        conversationIds: [Int] = [],
        sortOrder: Int = 0
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.includeGroups = includeGroups
        self.includeUnreadOnly = includeUnreadOnly
        self.conversationIds = conversationIds
        self.sortOrder = sortOrder
    }

    enum CodingKeys: String, CodingKey {
        case id, name, icon, colorHex, includeGroups, includeUnreadOnly, conversationIds, sortOrder
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Dossier"
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "folder.fill"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#1A66FF"
        includeGroups = try c.decodeIfPresent(Bool.self, forKey: .includeGroups) ?? false
        includeUnreadOnly = try c.decodeIfPresent(Bool.self, forKey: .includeUnreadOnly) ?? false
        conversationIds = try c.decodeIfPresent([Int].self, forKey: .conversationIds) ?? []
        sortOrder = try c.decodeIfPresent(Int.self, forKey: .sortOrder) ?? 0
    }
}

public struct ChatMeFoldersResponse: Codable, Sendable {
    public var ok: Bool
    public var folders: [ChatMeFolder]?
}

public struct ChatMeTopic: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var title: String
    public var emoji: String
    public var colorHex: String
    public var createdById: Int
    public var createdAtUtc: String
    public var messagesCount: Int

    enum CodingKeys: String, CodingKey {
        case id, title, emoji, colorHex, createdById, createdAtUtc, messagesCount
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Sujet"
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji) ?? "💬"
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#1A66FF"
        createdById = try c.decodeIfPresent(Int.self, forKey: .createdById) ?? 0
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
        messagesCount = try c.decodeIfPresent(Int.self, forKey: .messagesCount) ?? 0
    }
}

public struct ChatMeTopicsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var topics: [ChatMeTopic]?
    public var conversation: ChatMeConversation?
}

public struct ChatMeThreadResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var rootMessage: ChatMeMessage?
    public var replies: [ChatMeMessage]?
}

public struct ChatMeCustomSticker: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var mediaUrl: String
    public var label: String
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, mediaUrl, label, createdAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        mediaUrl = try c.decodeIfPresent(String.self, forKey: .mediaUrl) ?? ""
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeCustomStickersResponse: Codable, Sendable {
    public var ok: Bool
    public var stickers: [ChatMeCustomSticker]?
}

public struct ChatMeWatchSession: Codable, Hashable, Sendable {
    public var conversationId: Int
    public var mediaTitle: String
    public var artistSubtitle: String
    public var streamUrl: String
    public var coverUrl: String
    public var isPlaying: Bool
    public var positionSec: Double
    public var updatedById: Int
    public var updatedByName: String
    public var updatedAtUtc: String

    enum CodingKeys: String, CodingKey {
        case conversationId, mediaTitle, artistSubtitle, streamUrl, coverUrl
        case isPlaying, positionSec, updatedById, updatedByName, updatedAtUtc
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        conversationId = try c.decodeIfPresent(Int.self, forKey: .conversationId) ?? 0
        mediaTitle = try c.decodeIfPresent(String.self, forKey: .mediaTitle) ?? ""
        artistSubtitle = try c.decodeIfPresent(String.self, forKey: .artistSubtitle) ?? ""
        streamUrl = try c.decodeIfPresent(String.self, forKey: .streamUrl) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        isPlaying = try c.decodeIfPresent(Bool.self, forKey: .isPlaying) ?? false
        positionSec = try c.decodeIfPresent(Double.self, forKey: .positionSec) ?? 0
        updatedById = try c.decodeIfPresent(Int.self, forKey: .updatedById) ?? 0
        updatedByName = try c.decodeIfPresent(String.self, forKey: .updatedByName) ?? ""
        updatedAtUtc = try c.decodeIfPresent(String.self, forKey: .updatedAtUtc) ?? ""
    }
}

public struct ChatMeWatchSyncResponse: Codable, Sendable {
    public var ok: Bool?
    public var conversationId: Int?
    public var active: Bool
    public var session: ChatMeWatchSession?
}

public struct ChatMeJoinRequestItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var conversationId: Int
    public var user: ChatMeUser?
    public var createdAtUtc: String
}

public struct ChatMeJoinRequestsResponse: Codable, Sendable {
    public var ok: Bool
    public var requests: [ChatMeJoinRequestItem]?
    public var conversation: ChatMeConversation?
}

public struct ChatMeJoinByInviteResponse: Codable, Sendable {
    public var ok: Bool
    public var pendingApproval: Bool?
    public var message: String?
    public var error: String?
    public var conversation: ChatMeConversation?
}

public struct ChatMeEventPayload: Codable, Hashable, Sendable {
    public var title: String
    public var startsAtUtc: String
    public var locationLabel: String
    public var description: String
    public var goingIds: [Int]
    public var maybeIds: [Int]
    public var declinedIds: [Int]

    enum CodingKeys: String, CodingKey {
        case title, startsAtUtc, locationLabel, description, goingIds, maybeIds, declinedIds
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Événement"
        startsAtUtc = try c.decodeIfPresent(String.self, forKey: .startsAtUtc) ?? ""
        locationLabel = try c.decodeIfPresent(String.self, forKey: .locationLabel) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        goingIds = try c.decodeIfPresent([Int].self, forKey: .goingIds) ?? []
        maybeIds = try c.decodeIfPresent([Int].self, forKey: .maybeIds) ?? []
        declinedIds = try c.decodeIfPresent([Int].self, forKey: .declinedIds) ?? []
    }
}

public struct ChatMeMiniGamePayload: Codable, Hashable, Sendable {
    public var gameType: String
    public var title: String
    public var question: String
    public var options: [String]
    public var correctIndex: Int
    public var player1Id: Int
    public var player1Name: String
    public var player2Id: Int
    public var player2Name: String
    public var nextTurnPlayer: Int
    public var status: String
    public var winnerPlayer: Int
    public var winnerName: String
    public var cells: [String]
    public var shotsOnP1: [Int]
    public var shotsOnP2: [Int]
    public var p1Ships: [Int]
    public var p2Ships: [Int]
    public var answers: [String: Int]

    enum CodingKeys: String, CodingKey {
        case gameType, title, question, options, correctIndex
        case player1Id, player1Name, player2Id, player2Name
        case nextTurnPlayer, status, winnerPlayer, winnerName
        case cells, shotsOnP1, shotsOnP2, p1Ships, p2Ships, answers
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gameType = try c.decodeIfPresent(String.self, forKey: .gameType) ?? "tictactoe"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Mini-jeu"
        question = try c.decodeIfPresent(String.self, forKey: .question) ?? ""
        options = try c.decodeIfPresent([String].self, forKey: .options) ?? []
        correctIndex = try c.decodeIfPresent(Int.self, forKey: .correctIndex) ?? 0
        player1Id = try c.decodeIfPresent(Int.self, forKey: .player1Id) ?? 0
        player1Name = try c.decodeIfPresent(String.self, forKey: .player1Name) ?? "Joueur 1"
        player2Id = try c.decodeIfPresent(Int.self, forKey: .player2Id) ?? 0
        player2Name = try c.decodeIfPresent(String.self, forKey: .player2Name) ?? ""
        nextTurnPlayer = try c.decodeIfPresent(Int.self, forKey: .nextTurnPlayer) ?? 1
        status = try c.decodeIfPresent(String.self, forKey: .status) ?? "active"
        winnerPlayer = try c.decodeIfPresent(Int.self, forKey: .winnerPlayer) ?? 0
        winnerName = try c.decodeIfPresent(String.self, forKey: .winnerName) ?? ""
        cells = try c.decodeIfPresent([String].self, forKey: .cells) ?? []
        shotsOnP1 = try c.decodeIfPresent([Int].self, forKey: .shotsOnP1) ?? []
        shotsOnP2 = try c.decodeIfPresent([Int].self, forKey: .shotsOnP2) ?? []
        p1Ships = try c.decodeIfPresent([Int].self, forKey: .p1Ships) ?? []
        p2Ships = try c.decodeIfPresent([Int].self, forKey: .p2Ships) ?? []
        answers = try c.decodeIfPresent([String: Int].self, forKey: .answers) ?? [:]
    }
}

public struct ChatMeMusicPayload: Codable, Hashable, Sendable {
    public var title: String
    public var artist: String
    public var previewUrl: String
    public var coverUrl: String

    enum CodingKeys: String, CodingKey {
        case title, artist, previewUrl, coverUrl
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Musique"
        artist = try c.decodeIfPresent(String.self, forKey: .artist) ?? ""
        previewUrl = try c.decodeIfPresent(String.self, forKey: .previewUrl) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
    }
}

public struct ChatMeTaskPayload: Codable, Hashable, Sendable {
    public var done: Bool
    public var completedBy: String

    enum CodingKeys: String, CodingKey {
        case done, completedBy
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        done = try c.decodeIfPresent(Bool.self, forKey: .done) ?? false
        completedBy = try c.decodeIfPresent(String.self, forKey: .completedBy) ?? ""
    }
}

public struct ChatMeBookPayload: Codable, Hashable, Sendable {
    public var title: String
    public var author: String
    public var coverUrl: String
    public var url: String

    enum CodingKeys: String, CodingKey {
        case title, author, coverUrl, url
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
    }
}

public struct ChatMeViewOnceOpenResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var mediaUrl: String?
    public var mediaMime: String?
    public var kind: String?
    public var message: ChatMeMessage?
}

public struct ChatMeSavedAccountSession: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { userId }
    public var userId: Int
    public var email: String
    public var vipleMail: String
    public var displayName: String
    public var handle: String
    public var avatarUrl: String
    public var avatarColor: String
    public var bearerToken: String
    public var vipleToken: String

    public init(
        userId: Int,
        email: String,
        vipleMail: String,
        displayName: String,
        handle: String,
        avatarUrl: String,
        avatarColor: String,
        bearerToken: String,
        vipleToken: String
    ) {
        self.userId = userId
        self.email = email
        self.vipleMail = vipleMail
        self.displayName = displayName
        self.handle = handle
        self.avatarUrl = avatarUrl
        self.avatarColor = avatarColor
        self.bearerToken = bearerToken
        self.vipleToken = vipleToken
    }
}

public struct ChatMeStorageConversationStat: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { conversationId }
    public var conversationId: Int
    public var title: String
    public var avatarUrl: String
    public var avatarColor: String
    public var mediaCount: Int
    public var photosBytes: Int64
    public var videosBytes: Int64
    public var voicesBytes: Int64
    public var filesBytes: Int64
    public var totalBytes: Int64
}

public struct ChatMeStorageOverviewResponse: Codable, Sendable {
    public var ok: Bool
    public var totalBytes: Int64
    public var photosBytes: Int64
    public var videosBytes: Int64
    public var voicesBytes: Int64
    public var filesBytes: Int64
    public var conversations: [ChatMeStorageConversationStat]
}

public struct ChatMeAiSummaryResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var analyzedCount: Int?
    public var summary: String?
    public var bullets: [String]?
}

public struct ChatMeAiWritingAssistResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var mode: String?
    public var original: String?
    public var rewritten: String?
}

public struct ChatMeGroupCallResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var call: ChatMeCallRecord?
    public var conversation: ChatMeConversation?
}
