import Foundation

// MARK: - Modèles Wave 7 : Fil d'Actualité Multi-Sites, Service Cenelis Newswire & DB Jeux Multi-Plateformes

public struct ChatMeExternalNewsSource: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var siteUrl: String
    public var feedUrl: String
    public var category: String
    public var accentHex: String
    public var iconEmoji: String
    public var logoUrl: String
    public var description: String
    public var isOfficial: Bool
    public var articleCount: Int
    public var subscriberCount: Int
    public var isSubscribed: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, siteUrl, feedUrl, category, accentHex, iconEmoji, logoUrl
        case description, isOfficial, articleCount, subscriberCount, isSubscribed
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Média"
        siteUrl = try c.decodeIfPresent(String.self, forKey: .siteUrl) ?? ""
        feedUrl = try c.decodeIfPresent(String.self, forKey: .feedUrl) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Actualités"
        accentHex = try c.decodeIfPresent(String.self, forKey: .accentHex) ?? "#1A66FF"
        iconEmoji = try c.decodeIfPresent(String.self, forKey: .iconEmoji) ?? "📰"
        logoUrl = try c.decodeIfPresent(String.self, forKey: .logoUrl) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        isOfficial = try c.decodeIfPresent(Bool.self, forKey: .isOfficial) ?? false
        articleCount = try c.decodeIfPresent(Int.self, forKey: .articleCount) ?? 0
        subscriberCount = try c.decodeIfPresent(Int.self, forKey: .subscriberCount) ?? 0
        isSubscribed = try c.decodeIfPresent(Bool.self, forKey: .isSubscribed) ?? false
    }
}

public struct ChatMeExternalNewsArticle: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var sourceId: String
    public var sourceName: String
    public var sourceSiteUrl: String
    public var sourceAccentHex: String
    public var sourceIconEmoji: String
    public var sourceLogoUrl: String
    public var isOfficialSource: Bool
    public var isSourceSubscribed: Bool
    public var title: String
    public var summary: String
    public var paragraphs: [String]
    public var articleUrl: String
    public var imageUrl: String
    public var author: String
    public var category: String
    public var publishedAtUtc: String
    public var readMinutes: Int
    public var isBookmarked: Bool

    enum CodingKeys: String, CodingKey {
        case id, sourceId, sourceName, sourceSiteUrl, sourceAccentHex, sourceIconEmoji, sourceLogoUrl
        case isOfficialSource, isSourceSubscribed, title, summary, paragraphs, articleUrl, imageUrl
        case author, category, publishedAtUtc, readMinutes, isBookmarked
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        sourceId = try c.decodeIfPresent(String.self, forKey: .sourceId) ?? ""
        sourceName = try c.decodeIfPresent(String.self, forKey: .sourceName) ?? "Actualités"
        sourceSiteUrl = try c.decodeIfPresent(String.self, forKey: .sourceSiteUrl) ?? ""
        sourceAccentHex = try c.decodeIfPresent(String.self, forKey: .sourceAccentHex) ?? "#1A66FF"
        sourceIconEmoji = try c.decodeIfPresent(String.self, forKey: .sourceIconEmoji) ?? "📰"
        sourceLogoUrl = try c.decodeIfPresent(String.self, forKey: .sourceLogoUrl) ?? ""
        isOfficialSource = try c.decodeIfPresent(Bool.self, forKey: .isOfficialSource) ?? false
        isSourceSubscribed = try c.decodeIfPresent(Bool.self, forKey: .isSourceSubscribed) ?? false
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        paragraphs = try c.decodeIfPresent([String].self, forKey: .paragraphs) ?? []
        articleUrl = try c.decodeIfPresent(String.self, forKey: .articleUrl) ?? ""
        imageUrl = try c.decodeIfPresent(String.self, forKey: .imageUrl) ?? ""
        author = try c.decodeIfPresent(String.self, forKey: .author) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Actualités"
        publishedAtUtc = try c.decodeIfPresent(String.self, forKey: .publishedAtUtc) ?? ""
        readMinutes = try c.decodeIfPresent(Int.self, forKey: .readMinutes) ?? 2
        isBookmarked = try c.decodeIfPresent(Bool.self, forKey: .isBookmarked) ?? false
    }
}

public struct ChatMeNewsHubFeedResponse: Codable, Sendable {
    public var ok: Bool
    public var categories: [String]?
    public var sources: [ChatMeExternalNewsSource]?
    public var articles: [ChatMeExternalNewsArticle]?
    public var subscribedCount: Int?
}

public struct ChatMeNewsToggleSourceResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var sourceId: String?
    public var isSubscribed: Bool?
    public var sources: [ChatMeExternalNewsSource]?
}

public struct ChatMeNewsReaderResponse: Codable, Sendable {
    public var ok: Bool
    public var article: ChatMeExternalNewsArticle?
}

public struct ChatMeNewsBookmarkResponse: Codable, Sendable {
    public var ok: Bool
    public var articleId: Int?
    public var isBookmarked: Bool?
}

public struct ChatMeNewswireServiceOpenResponse: Codable, Sendable {
    public var ok: Bool
    public var conversationId: Int?
    public var conversation: ChatMeConversation?
}

public struct ChatMeNewswireMessagePayload: Codable, Hashable, Sendable {
    public var title: String
    public var subtitle: String
    public var summary: String
    public var category: String
    public var ctaLabel: String
    public var url: String
    public var coverImageUrl: String
    public var publishedAtUtc: String
    public var readMinutes: Int
    public var slug: String
    public var isMailEdition: Bool

    enum CodingKeys: String, CodingKey {
        case title, subtitle, summary, category, ctaLabel, url, coverImageUrl
        case publishedAtUtc, readMinutes, slug, isMailEdition
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        subtitle = try c.decodeIfPresent(String.self, forKey: .subtitle) ?? ""
        summary = try c.decodeIfPresent(String.self, forKey: .summary) ?? ""
        category = try c.decodeIfPresent(String.self, forKey: .category) ?? "Cenelis Newswire"
        ctaLabel = try c.decodeIfPresent(String.self, forKey: .ctaLabel) ?? "Lire l'actualité"
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        coverImageUrl = try c.decodeIfPresent(String.self, forKey: .coverImageUrl) ?? ""
        publishedAtUtc = try c.decodeIfPresent(String.self, forKey: .publishedAtUtc) ?? ""
        readMinutes = try c.decodeIfPresent(Int.self, forKey: .readMinutes) ?? 2
        slug = try c.decodeIfPresent(String.self, forKey: .slug) ?? ""
        isMailEdition = try c.decodeIfPresent(Bool.self, forKey: .isMailEdition) ?? false
    }
}

public struct ChatMeGameCatalogItem: Codable, Identifiable, Hashable, Sendable {
    public var id: String { gameId }
    public var gameId: String
    public var title: String
    public var coverUrl: String
    public var platforms: [String]
    public var genres: [String]
    public var releaseYear: String
    public var developer: String
    public var rating: Double

    public init(
        gameId: String,
        title: String,
        coverUrl: String = "",
        platforms: [String] = ["PC"],
        genres: [String] = [],
        releaseYear: String = "",
        developer: String = "",
        rating: Double = 9.0
    ) {
        self.gameId = gameId
        self.title = title
        self.coverUrl = coverUrl
        self.platforms = platforms
        self.genres = genres
        self.releaseYear = releaseYear
        self.developer = developer
        self.rating = rating
    }

    enum CodingKeys: String, CodingKey {
        case gameId, title, coverUrl, platforms, genres, releaseYear, developer, rating
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gameId = try c.decodeIfPresent(String.self, forKey: .gameId) ?? UUID().uuidString
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        platforms = try c.decodeIfPresent([String].self, forKey: .platforms) ?? ["Multi"]
        genres = try c.decodeIfPresent([String].self, forKey: .genres) ?? []
        releaseYear = try c.decodeIfPresent(String.self, forKey: .releaseYear) ?? ""
        developer = try c.decodeIfPresent(String.self, forKey: .developer) ?? ""
        rating = try c.decodeIfPresent(Double.self, forKey: .rating) ?? 8.8
    }
}

public struct ChatMeGamesSearchResponse: Codable, Sendable {
    public var ok: Bool
    public var platforms: [String]?
    public var games: [ChatMeGameCatalogItem]?
}

public struct ChatMeFavoriteGameItem: Codable, Identifiable, Hashable, Sendable {
    public var id: String { "\(gameId)_\(platform)" }
    public var gameId: String
    public var title: String
    public var coverUrl: String
    public var platform: String
    public var note: String

    public init(
        gameId: String,
        title: String,
        coverUrl: String = "",
        platform: String = "PC",
        note: String = ""
    ) {
        self.gameId = gameId
        self.title = title
        self.coverUrl = coverUrl
        self.platform = platform
        self.note = note
    }

    enum CodingKeys: String, CodingKey {
        case gameId, title, coverUrl, platform, note
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let t = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        gameId = try c.decodeIfPresent(String.self, forKey: .gameId) ?? t.lowercased()
        title = t
        coverUrl = try c.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        platform = try c.decodeIfPresent(String.self, forKey: .platform) ?? "Gaming"
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
    }
}
