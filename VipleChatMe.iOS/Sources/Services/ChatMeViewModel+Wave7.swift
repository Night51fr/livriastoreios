import Foundation

// MARK: - ViewModel Extensions Wave 7 : Fil d'Actu Multi-Sites, Cenelis Newswire & Base de Jeux Multi-Plateformes

extension ChatMeViewModel {

    public func loadExternalNewsHub(
        mode: String = "subscriptions",
        category: String? = nil,
        sourceId: String? = nil,
        search: String? = nil
    ) async -> ChatMeNewsHubFeedResponse? {
        var q: [URLQueryItem] = [URLQueryItem(name: "mode", value: mode), URLQueryItem(name: "limit", value: "70")]
        if let category, !category.isEmpty, category != "Tout" {
            q.append(URLQueryItem(name: "category", value: category))
        }
        if let sourceId, !sourceId.isEmpty {
            q.append(URLQueryItem(name: "sourceId", value: sourceId))
        }
        if let search, !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            q.append(URLQueryItem(name: "q", value: search.trimmingCharacters(in: .whitespacesAndNewlines)))
        }
        return try? await api.getJSON("/news-hub/feed", queryItems: q)
    }

    public func refreshExternalNewsHubLive() async -> ChatMeNewsHubFeedResponse? {
        return try? await api.postJSON("/news-hub/refresh", body: [:])
    }

    public func toggleNewsSourceSubscription(sourceId: String) async -> ChatMeNewsToggleSourceResponse? {
        let encoded = sourceId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? sourceId
        return try? await api.postJSON("/news-hub/sources/\(encoded)/toggle", body: [:])
    }

    public func addCustomNewsSiteSource(url: String, name: String, category: String) async -> ChatMeNewsToggleSourceResponse? {
        return try? await api.postJSON("/news-hub/sources/custom", body: [
            "url": url,
            "name": name,
            "category": category
        ])
    }

    public func fetchNewsArticleFullReader(articleId: Int) async -> ChatMeExternalNewsArticle? {
        let res: ChatMeNewsReaderResponse? = try? await api.getJSON("/news-hub/articles/\(articleId)/reader")
        return res?.article
    }

    public func toggleExternalNewsBookmark(articleId: Int) async -> Bool? {
        let res: ChatMeNewsBookmarkResponse? = try? await api.postJSON("/news-hub/articles/\(articleId)/bookmark", body: [:])
        return res?.isBookmarked
    }

    public func shareExternalNewsArticle(articleId: Int, toConversationId: Int) async -> Bool {
        struct ShareAck: Decodable { let ok: Bool }
        if let ack: ShareAck = try? await api.postJSON("/news-hub/articles/\(articleId)/share", body: [
            "conversationId": toConversationId
        ]), ack.ok {
            showToast("Article partagé dans la discussion")
            return true
        }
        showToast("Impossible de partager cet article")
        return false
    }

    public func openCenelisNewswireServiceConversation() async -> Int? {
        do {
            let res: ChatMeNewswireServiceOpenResponse = try await api.postJSON("/newswire-service/open", body: [:])
            if let conv = res.conversation {
                if let idx = conversations.firstIndex(where: { $0.id == conv.id }) {
                    conversations[idx] = conv
                } else {
                    conversations.insert(conv, at: 0)
                }
                return conv.id
            }
            return res.conversationId
        } catch {
            showToast("Impossible d'ouvrir le canal Cenelis Newswire")
            return nil
        }
    }

    public func searchMultiPlatformGames(query: String, platform: String = "Toutes") async -> [ChatMeGameCatalogItem] {
        var q: [URLQueryItem] = [URLQueryItem(name: "limit", value: "36")]
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            q.append(URLQueryItem(name: "q", value: trimmed))
        }
        if !platform.isEmpty && platform != "Toutes" {
            q.append(URLQueryItem(name: "platform", value: platform))
        }
        if let res: ChatMeGamesSearchResponse = try? await api.getJSON("/games/search", queryItems: q),
           let items = res.games {
            return items
        }
        return []
    }

    public func upsertRichGamerHubProfile(
        gamerHandle: String,
        displayName: String,
        bannerColor: String,
        bio: String,
        statusText: String,
        gamerMotto: String,
        playstyleTag: String,
        platforms: [String],
        favoriteGenres: [String],
        favoriteGamesDetailed: [ChatMeFavoriteGameItem],
        auraTheme: String,
        cardStyle: String,
        gamerTitleBadge: String,
        setupSpecs: String,
        platformTags: [String: String],
        claimFreeLisLife: Bool
    ) async -> (Bool, String?) {
        let plainNames = favoriteGamesDetailed.map(\.title)
        let richDicts: [[String: Any]] = favoriteGamesDetailed.map { item in
            [
                "gameId": item.gameId,
                "title": item.title,
                "coverUrl": item.coverUrl,
                "platform": item.platform,
                "note": item.note
            ]
        }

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
                "favoriteGames": plainNames.isEmpty ? ["LisLife RP"] : plainNames,
                "favoriteGamesDetailed": richDicts,
                "auraTheme": auraTheme,
                "cardStyle": cardStyle,
                "gamerTitleBadge": gamerTitleBadge,
                "setupSpecs": setupSpecs,
                "platformTags": platformTags,
                "claimFreeLisLife": claimFreeLisLife
            ])
            if res.ok {
                if let updatedMe = res.me {
                    self.me = updatedMe
                } else {
                    await refreshBootstrapSilently()
                }
                return (true, nil)
            }
            return (false, res.error ?? "Impossible d'enregistrer votre profil Gamer.")
        } catch {
            return (false, error.localizedDescription)
        }
    }
}
