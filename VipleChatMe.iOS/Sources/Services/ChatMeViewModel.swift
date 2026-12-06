import Foundation
import SwiftUI
import Combine
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(UserNotifications)
import UserNotifications
#endif

// MARK: - Store Central Temps Réel « Viple ChatMe » (`ChatMeViewModel.swift` • Swift 6)

@MainActor
public final class ChatMeViewModel: ObservableObject {
    public static let shared = ChatMeViewModel()

    public enum MainTab: String, CaseIterable, Sendable {
        case chats
        case feed
        case map
        case contacts
        case settings
    }

    public enum ChatFilter: String, CaseIterable, Identifiable, Sendable {
        case all = "Toutes"
        case unread = "Non lues"
        case groups = "Groupes & Canaux"
        case favorites = "Favoris"
        case archived = "Archivées"

        public var id: String { rawValue }
    }

    // États d'authentification & lancement
    @Published public var isBootstrappingLaunch: Bool = true
    @Published public var isAuthenticated: Bool = false
    @Published public var isBusyAuth: Bool = false
    @Published public var authErrorMessage: String? = nil
    @Published public var toastBannerMessage: String? = nil

    @Published public var detectedCrossAppAccount: ChatMeCrossAppAccount? = nil
    @Published public var pendingAppleUserId: String? = nil
    @Published public var pendingAppleEmail: String = ""
    @Published public var pendingAppleFirstName: String = ""
    @Published public var pendingAppleLastName: String = ""

    // Navigation principale
    @Published public var selectedTab: MainTab = .chats
    @Published public var activeChatFilter: ChatFilter = .all
    @Published public var activeOpenConversationId: Int? = nil {
        didSet {
            ChatMeNotificationManager.shared.setActiveVisibleConversation(activeOpenConversationId)
        }
    }
    @Published public var pendingNavigationConversationId: Int? = nil
    @Published public var conversationRefreshNonce: Int = 0

    // Données principales
    @Published public var me: ChatMeUser = ChatMeUser()
    @Published public var isAdmin: Bool = false
    @Published public var isAdminModeActive: Bool = false
    @Published public var adminActorEmail: String = ""
    @Published public var adminPinSafariURL: URL? = nil
    @Published public var isActivatingAdminMode: Bool = false
    @Published public var adminReports: [ChatMeAdminReportItem] = []
    @Published public var adminLogs: [ChatMeAdminLogItem] = []
    @Published public var adminSupportTickets: [ChatMeAdminTicketItem] = []
    @Published public var canUsePrivateRte: Bool = false

    private static let savedPersonalTokenBeforeAdminKey = "viple.chatme.personalBearerBeforeAdmin.v1"
    private var adminPinPollingTask: Task<Void, Never>? = nil
    private var pendingAdminPinNonce: String = ""
    @Published public var conversations: [ChatMeConversation] = []
    @Published public var messagesByConversation: [Int: [ChatMeMessage]] = [:]
    @Published public var scheduledMessagesByConversation: [Int: [ChatMeScheduledMessage]] = [:]
    @Published public var draftsByConversation: [Int: ChatMeConversationDraft] = [:]
    @Published public var translationsByMessageId: [Int: ChatMeInlineTranslation] = [:]
    @Published public var translatingMessageIds: Set<Int> = []

    // Codes OTP (.mrte), Rappels de messages & Suivi de colis Viple Delivery
    @Published public var otpRoutingDecision: String = "unset"
    @Published public var showingFirstLaunchOtpPrompt: Bool = false
    @Published public var otpInterceptedMails: [ChatMeOtpInterceptedMail] = []
    @Published public var reminders: [ChatMeMessageReminder] = []
    @Published public var deliverySubscriptions: [ChatMeDeliverySubscription] = []
    @Published public var highlightedReminderMessageId: Int? = nil
    private var pendingWidgetDeepLinkURL: URL? = nil

    // Nouveautés 2026.12.3 : Intro Cenelis Apps, Dossiers, Stickers détourés, Coffre Face ID, Multi-comptes, PiP & Effets
    public static let startupIntroEnabledKey = "viple.chatme.showCenelisStartupIntro.v1"
    public static let savedAccountsStorageKey = "viple.chatme.savedMultiAccounts.v1"
    public static let storageRetentionPolicyKey = "viple.chatme.localStorageRetentionDays.v1"

    public static var isCenelisStartupIntroEnabled: Bool {
        if UserDefaults.standard.object(forKey: startupIntroEnabledKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: startupIntroEnabledKey)
    }

    @Published public var showCenelisStartupIntro: Bool = ChatMeViewModel.isCenelisStartupIntroEnabled {
        didSet {
            UserDefaults.standard.set(showCenelisStartupIntro, forKey: Self.startupIntroEnabledKey)
        }
    }

    @Published public var chatFolders: [ChatMeFolder] = []
    @Published public var activeCustomFolderId: Int? = nil
    @Published public var customStickers: [ChatMeCustomSticker] = []
    @Published public var savedAccounts: [ChatMeSavedAccountSession] = []
    @Published public var isVaultUnlocked: Bool = false
    @Published public var isActiveCallMinimizedPiP: Bool = false
    @Published public var activeScreenEffect: String? = nil
    @Published public var activeTopicIdByConversation: [Int: Int] = [:]
    @Published public var localRetentionDays: Int = {
        let v = UserDefaults.standard.integer(forKey: "viple.chatme.localStorageRetentionDays.v1")
        return v == 0 ? 30 : v
    }() {
        didSet {
            UserDefaults.standard.set(localRetentionDays, forKey: Self.storageRetentionPolicyKey)
        }
    }

    public static let sharedAppGroupId = "group.com.viplenetwork.shared"
    public static let widgetFavoritesStorageKey = "viple.chatme.widget.favorites.v1"

    private static let persistedDraftsKey = "viple.chatme.conversationDrafts.v2"
    @Published public var contacts: [ChatMeUser] = []
    @Published public var incomingRequests: [ChatMeUser] = []
    @Published public var outgoingRequests: [ChatMeUser] = []
    @Published public var blockedUsers: [ChatMeUser] = []
    @Published public var friendsLocations: [ChatMeFriendLocationPin] = []
    @Published public var stories: [ChatMeStoryGroup] = []
    @Published public var calls: [ChatMeCallRecord] = []
    @Published public var starredMessages: [ChatMeMessage] = []
    @Published public var starredMessageIds: Set<Int> = []
    @Published public var connectedDevices: [ChatMeConnectedDevice] = []
    @Published public var directoryResults: [ChatMeUser] = []
    @Published public var isSearchingDirectory: Bool = false
    @Published public var themes: [ChatMeThemePreset] = ChatMeThemePreset.defaults

    // GIFs, Support & Actualités @chatme
    @Published public var trendingGifs: [ChatMeGifItem] = []
    @Published public var gifSearchResults: [ChatMeGifItem] = []
    @Published public var supportTickets: [ChatMeSupportTicket] = []
    @Published public var newsArticles: [ChatMeNewsArticle] = []
    @Published public var feedPosts: [ChatMeFeedPost] = []
    @Published public var activeFeedFilter: String = "all"

    // Wave 6 (`ChatMe 2026.12.4`) : 20 Nouveautés Social Network + 15 Nouveautés Reddit
    @Published public var communities: [ChatMeCommunity] = []
    @Published public var clips: [ChatMeClipItem] = []
    @Published public var instantLiveState: ChatMeInstantLiveState = ChatMeInstantLiveState()
    @Published public var liveRooms: [ChatMeLiveRoom] = []
    @Published public var customFeeds: [ChatMeCustomFeed] = []
    @Published public var trendingHashtags: [ChatMeTrendingHashtag] = []
    @Published public var streaksPlanet: ChatMeStreaksPlanetResponse = ChatMeStreaksPlanetResponse()
    @Published public var collabAlbums: [ChatMeCollabAlbum] = []
    @Published public var mapMoments: [ChatMeMapMoment] = []
    @Published public var closeFriends: [ChatMeUser] = []
    @Published public var storyQuestionsInbox: [ChatMeStoryQuestionItem] = []
    @Published public var activeDiscoverMode: String = "for_you" // "for_you" | "following"
    @Published public var activeRedditSort: String = "hot" // "hot" | "top" | "new" | "controversial"
    @Published public var activeTopWindow: String = "all" // "24h" | "week" | "month" | "all"
    @Published public var activeHashtagFilter: String? = nil
    @Published public var activeCommunityVoiceChannel: ChatMeCommunityVoiceChannel? = nil

    // Appel Audio / Vidéo en cours (propulsé en coulisse par Viple Visio)
    @Published public var activeCall: ChatMeCallRecord? = nil
    @Published public var activeCallElapsedSeconds: Int = 0
    @Published public var callKitMutedState: Bool = false
    private var callTimerTask: Task<Void, Never>? = nil
    private var callStateSyncTask: Task<Void, Never>? = nil

    internal let api = ChatMeAPIClient.shared
    internal let decoder = JSONDecoder()

    public init() {
        loadPersistedDrafts()
        loadSavedMultiAccounts()
        api.onRealtimeFrame = { [weak self] frame in
            self?.handleRealtimeFrame(frame)
        }
        ChatMeVisioCallEngine.shared.onPeerHangup = { [weak self] in
            guard let self, self.activeCall != nil else { return }
            Task { @MainActor in
                await self.endOrDeclineActiveCall(decline: false)
            }
        }
        ChatMeVisioCallEngine.shared.onRemotePeerConfirmedLive = { [weak self] in
            guard let self, let cur = self.activeCall, cur.status == "ringing" else { return }
            self.promoteActiveCallToConnected()
        }
        ChatMeCallKitManager.shared.onAnswerCallFromSystem = { [weak self] callId in
            guard let self else { return }
            if self.activeCall?.id == callId || ChatMeCallKitManager.shared.cachedCallRecord(for: callId) != nil {
                self.answerIncomingCallSynchronouslyFromCallKit(callId: callId)
            } else {
                Task { @MainActor in
                    await self.checkAndPresentActiveCall(callId: callId, autoAnswer: true)
                }
            }
        }
        ChatMeCallKitManager.shared.onEndOrDeclineCallFromSystem = { [weak self] callId, wasUnansweredIncoming in
            guard let self else { return }
            Task { @MainActor in
                if self.activeCall?.id == callId {
                    await self.endOrDeclineActiveCall(decline: wasUnansweredIncoming, fromCallKit: true)
                } else {
                    await self.declineCallById(callId)
                }
            }
        }
        ChatMeCallKitManager.shared.onMuteToggledFromSystem = { [weak self] _, isMuted in
            guard let self else { return }
            self.callKitMutedState = isMuted
            let eng = ChatMeVisioCallEngine.shared
            if eng.isMuted != isMuted {
                eng.updateMediaState(
                    muted: isMuted,
                    videoEnabled: (self.activeCall?.isVideo == true) && eng.isCameraEnabled,
                    frontCamera: eng.useFrontCamera
                )
            }
        }
    }

    public var totalUnreadMessages: Int {
        conversations.filter { !$0.isArchived }.reduce(0) { $0 + $1.unreadCount }
    }

    public var missedCallsCount: Int {
        calls.filter { !$0.isOutgoing && $0.status == "missed" }.count
    }

    // MARK: - 1. Initialisation Session & Connexion Viple ID (avec Consentement Certifié ChatMe sur `idv3`)

    public func bootstrapInitialSession() async {
        defer {
            withAnimation(.easeOut(duration: 0.3)) {
                self.isBootstrappingLaunch = false
            }
        }

        if let token = api.bearerToken, !token.isEmpty {
            #if canImport(UIKit)
            let launchedInBackground = UIApplication.shared.applicationState == .background
            #else
            let launchedInBackground = false
            #endif
            if launchedInBackground {
                self.isAuthenticated = true
                return
            }
            do {
                let boot: ChatMeBootstrapResponse = try await api.getJSON("/bootstrap")
                if boot.ok, let meUser = boot.me {
                    applyBootstrap(boot, meUser: meUser)
                    self.isAuthenticated = true
                    api.connectWebSocket()
                    Task { await ChatMeNotificationManager.shared.requestPermissionsAndRegisterAPNs() }
                    return
                }
            } catch {
                let code = (error as NSError).code
                if code == 401 || code == 403 {
                    api.bearerToken = nil
                } else {
                    // Conserver le jeton en cas de coupure réseau temporaire (évite toute déconnexion forcée en arrière-plan)
                    self.isAuthenticated = true
                    return
                }
            }
        }

        self.detectedCrossAppAccount = await api.discoverCrossAppAccount()
    }

    public func signInWithVipleCredentials(email: String, password: String) async {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            authErrorMessage = "Saisissez votre adresse Viple ID et votre mot de passe."
            return
        }
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/auth/login", body: [
                "email": cleanEmail,
                "password": password
            ])
            try await finalizeAuthResponse(res)
        } catch {
            let nsErr = error as NSError
            if nsErr.code == 1 || (nsErr.domain == ASWebAuthenticationSessionErrorDomainIfAvailable && nsErr.code == 1) {
                return
            }
            authErrorMessage = error.localizedDescription
        }
    }

    public func registerVipleLiveID(
        email: String,
        password: String,
        firstName: String,
        lastName: String,
        displayName: String
    ) async {
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/auth/register", body: [
                "email": email.trimmingCharacters(in: .whitespacesAndNewlines),
                "password": password,
                "firstName": firstName.trimmingCharacters(in: .whitespacesAndNewlines),
                "lastName": lastName.trimmingCharacters(in: .whitespacesAndNewlines),
                "displayName": displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            ])
            try await finalizeAuthResponse(res)
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    public func signInWithOIDCBrowser() async {
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res = try await api.signInWithVipleLiveIDOIDC()
            try await finalizeAuthResponse(res)
        } catch {
            let nsErr = error as NSError
            if nsErr.code == 1 { return }
            authErrorMessage = error.localizedDescription
        }
    }

    public func continueWithCrossAppAccount(_ account: ChatMeCrossAppAccount) async {
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            if !account.vipleToken.isEmpty {
                let res: ChatMeAuthResponse = try await api.postJSON("/auth/oidc", body: [
                    "vipleToken": account.vipleToken,
                    "email": account.email
                ])
                if res.ok {
                    try await finalizeAuthResponse(res)
                    return
                }
            }

            let resSSO: ChatMeAuthResponse = try await api.postJSON("/sso/accept", body: [
                "deviceId": ChatMeDeviceIdentity.resolvedDeviceId(),
                "email": account.email
            ])
            try await finalizeAuthResponse(resSSO)
        } catch {
            await signInWithOIDCBrowser()
        }
    }

    public func handleAppleSignIn(
        appleUserId: String,
        email: String?,
        firstName: String?,
        lastName: String?,
        identityToken: String?
    ) async {
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/auth/apple", body: [
                "AppleUserId": appleUserId,
                "Email": email ?? "",
                "FirstName": firstName ?? "",
                "LastName": lastName ?? "",
                "IdentityToken": identityToken ?? ""
            ])
            if res.needsOnboarding == true {
                self.pendingAppleUserId = res.appleUserId ?? appleUserId
                self.pendingAppleEmail = res.appleEmail ?? (email ?? "")
                self.pendingAppleFirstName = res.suggestedFirstName ?? (firstName ?? "")
                self.pendingAppleLastName = res.suggestedLastName ?? (lastName ?? "")
                return
            }
            try await finalizeAuthResponse(res)
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    public func completeAppleOnboarding(
        vipleMailUser: String,
        firstName: String,
        lastName: String,
        displayName: String
    ) async {
        guard let appleId = pendingAppleUserId else { return }
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/auth/apple-complete", body: [
                "AppleUserId": appleId,
                "AppleEmail": pendingAppleEmail,
                "VipleMailUser": vipleMailUser,
                "FirstName": firstName,
                "LastName": lastName,
                "DisplayName": displayName
            ])
            self.pendingAppleUserId = nil
            try await finalizeAuthResponse(res)
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    public func linkExistingVipleAccountToApple(email: String, password: String) async {
        guard let appleId = pendingAppleUserId else { return }
        isBusyAuth = true
        authErrorMessage = nil
        defer { isBusyAuth = false }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/auth/apple-link", body: [
                "AppleUserId": appleId,
                "AppleEmail": pendingAppleEmail,
                "Email": email,
                "Password": password
            ])
            self.pendingAppleUserId = nil
            try await finalizeAuthResponse(res)
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }

    private var ASWebAuthenticationSessionErrorDomainIfAvailable: String {
        "com.apple.AuthenticationServices.WebAuthenticationSession"
    }

    /// Même lors d'une première connexion directe par e-mail/mot de passe, ouvre automatiquement la page certifiée ChatMe sur `idv3.viplenetwork.com`.
    private func finalizeAuthResponse(_ res: ChatMeAuthResponse) async throws {
        if res.ok && res.requiresOidcConsent == true {
            let consented = try await api.signInWithVipleLiveIDOIDC(
                handoffTicket: res.consentHandoffTicket,
                authorizeEndpointOverride: res.consentAuthorizeUrl
            )
            try await finalizeAuthResponse(consented)
            return
        }

        guard res.ok, let token = res.token, !token.isEmpty, let user = res.user else {
            throw NSError(domain: "VipleChatMeAuth", code: 401, userInfo: [
                NSLocalizedDescriptionKey: res.error ?? "Identifiants Viple ID incorrects."
            ])
        }
        api.bearerToken = token
        api.vipleNativeToken = res.vipleToken
        api.persistCrossAppSession(user: user, vipleToken: res.vipleToken)
        self.me = user
        self.isAdmin = res.isAdmin ?? false
        self.isAuthenticated = true
        ChatMeHaptics.success()

        await refreshBootstrap()
        api.connectWebSocket()
        await ChatMeNotificationManager.shared.requestPermissionsAndRegisterAPNs()
    }

    public func signOut() async {
        adminPinPollingTask?.cancel()
        adminPinSafariURL = nil
        if isAdminModeActive {
            await api.postFireAndForget("/admin-mode/deactivate", body: [:])
            if let personal = UserDefaults.standard.string(forKey: Self.savedPersonalTokenBeforeAdminKey), !personal.isEmpty {
                api.bearerToken = personal
            }
            UserDefaults.standard.removeObject(forKey: Self.savedPersonalTokenBeforeAdminKey)
        }
        await api.postFireAndForget("/sso/clear", body: [
            "deviceId": ChatMeDeviceIdentity.resolvedDeviceId()
        ])
        api.disconnectWebSocket()
        ChatMeAudioEngine.shared.stopPlayback()
        ChatMeNotificationManager.shared.clearDeliveredNotifications()
        api.bearerToken = nil
        api.vipleNativeToken = nil

        isAuthenticated = false
        isAdmin = false
        isAdminModeActive = false
        adminActorEmail = ""
        adminReports = []
        adminLogs = []
        adminSupportTickets = []
        canUsePrivateRte = false
        me = ChatMeUser()
        conversations = []
        messagesByConversation = [:]
        scheduledMessagesByConversation = [:]
        translationsByMessageId = [:]
        translatingMessageIds = []
        otpRoutingDecision = "unset"
        showingFirstLaunchOtpPrompt = false
        otpInterceptedMails = []
        reminders = []
        deliverySubscriptions = []
        highlightedReminderMessageId = nil
        clearWidgetFavoritesCache()
        contacts = []
        incomingRequests = []
        outgoingRequests = []
        blockedUsers = []
        friendsLocations = []
        stories = []
        calls = []
        starredMessages = []
        starredMessageIds = []
        supportTickets = []
        newsArticles = []
        feedPosts = []
        communities = []
        clips = []
        instantLiveState = ChatMeInstantLiveState()
        liveRooms = []
        customFeeds = []
        trendingHashtags = []
        streaksPlanet = ChatMeStreaksPlanetResponse()
        collabAlbums = []
        mapMoments = []
        closeFriends = []
        storyQuestionsInbox = []
        activeCall = nil
    }

    // MARK: - 2. Bootstrap & Réception Temps Réel WebSocket

    public func refreshBootstrap() async {
        do {
            let boot: ChatMeBootstrapResponse = try await api.getJSON("/bootstrap")
            if boot.ok, let meUser = boot.me {
                applyBootstrap(boot, meUser: meUser)
            }
        } catch {}
    }

    public func refreshBootstrapSilently() async {
        guard isAuthenticated else { return }
        await refreshBootstrap()
        await ChatMeNotificationManager.shared.syncMissedNotificationsInBackground()
    }

    private func applyBootstrap(_ boot: ChatMeBootstrapResponse, meUser: ChatMeUser) {
        self.me = meUser
        if let adm = boot.isAdmin {
            self.isAdmin = adm
        }
        let serverAdminMode = boot.isAdminMode ?? false
        self.isAdminModeActive = serverAdminMode
        self.adminActorEmail = boot.adminActorEmail ?? ""
        self.canUsePrivateRte = boot.canUsePrivateRte ?? false
        Task { await ChatMePrivateRteCrypto.shared.ensureDeviceKeyRegistered(userId: meUser.id) }
        self.conversations = boot.conversations
        self.contacts = boot.contacts
        self.incomingRequests = boot.incomingRequests
        self.outgoingRequests = boot.outgoingRequests
        if let blocked = boot.blockedUsers {
            self.blockedUsers = blocked
        }
        if let pins = boot.friendsLocations {
            self.friendsLocations = pins
        }
        self.stories = boot.stories
        if let feed = boot.feed, activeFeedFilter == "all" {
            self.feedPosts = feed
        }
        self.calls = boot.calls
        if let news = boot.news {
            self.newsArticles = news
        }
        self.starredMessageIds = Set(boot.starredMessageIds)
        if let rawScheduled = boot.scheduledMessages {
            var grouped: [Int: [ChatMeScheduledMessage]] = [:]
            for item in hydrateScheduledList(rawScheduled) {
                grouped[item.conversationId, default: []].append(item)
            }
            for k in grouped.keys {
                grouped[k]?.sort { $0.scheduledForUtc < $1.scheduledForUtc }
            }
            self.scheduledMessagesByConversation = grouped
        }
        if let rems = boot.reminders {
            self.reminders = rems
        }
        if let otpDec = boot.otpRoutingDecision {
            self.otpRoutingDecision = otpDec
            if !serverAdminMode && otpDec == "unset" {
                self.showingFirstLaunchOtpPrompt = true
            } else if otpDec != "unset" {
                self.showingFirstLaunchOtpPrompt = false
            }
        }
        if let otpMails = boot.otpInterceptedMails {
            self.otpInterceptedMails = otpMails
        }
        if let delivSubs = boot.deliverySubscriptions {
            self.deliverySubscriptions = delivSubs
            if let firstActive = delivSubs.first(where: { !$0.lastStatus.isEmpty }) {
                let delivConvId = boot.conversations.first(where: { $0.isDeliveryService })?.id ?? 0
                ChatMeLiveActivityManager.shared.startOrUpdateDeliveryActivity(
                    parcelLabel: firstActive.label.isEmpty ? firstActive.trackingNumber : firstActive.label,
                    statusText: firstActive.lastStatus,
                    locationText: firstActive.lastLocation,
                    conversationId: delivConvId
                )
            }
        }
        if let folders = boot.chatFolders {
            self.chatFolders = folders
        }
        if let cStickers = boot.customStickers {
            self.customStickers = cStickers
        }
        if !boot.themes.isEmpty {
            self.themes = boot.themes
        }
        if let comms = boot.communities { self.communities = comms }
        if let cl = boot.clips { self.clips = cl }
        if let il = boot.instantLive { self.instantLiveState = il }
        if let lr = boot.liveRooms { self.liveRooms = lr }
        if let cf = boot.customFeeds { self.customFeeds = cf }
        if let th = boot.trendingHashtags { self.trendingHashtags = th }
        if let sp = boot.streaksPlanet { self.streaksPlanet = sp }
        if let ca = boot.collabAlbums { self.collabAlbums = ca }
        if let mm = boot.mapMoments { self.mapMoments = mm }
        if let clf = boot.closeFriends { self.closeFriends = clf }
        if let sqi = boot.storyQuestionsInbox { self.storyQuestionsInbox = sqi }
        if !serverAdminMode, let token = api.bearerToken, !token.isEmpty {
            persistCurrentAccountForSwitcher(user: meUser, bearerToken: token, vipleToken: api.vipleNativeToken ?? "")
        }
        syncFavoriteContactsWidget()
    }

    private func handleRealtimeFrame(_ frame: ChatMeRealtimeFrame) {
        switch frame.type {
        case "message.new":
            struct NewMsgPayload: Decodable {
                let conversationId: Int
                let silent: Bool?
                let message: ChatMeMessage
            }
            guard let decoded = try? decoder.decode(NewMsgPayload.self, from: frame.rawDataJSON) else { return }
            if decoded.message.threadRootId == nil {
                appendOrReplaceMessage(decoded.message, in: decoded.conversationId)
            }
            if activeOpenConversationId == decoded.conversationId,
               ["confetti", "fireworks", "hearts"].contains(decoded.message.sendEffect) {
                triggerFullScreenEffect(decoded.message.sendEffect)
            }
            ChatMeNotificationManager.shared.noteLatestMessageId(decoded.message.id)
            let isSilentDelivery = (decoded.silent == true) || decoded.message.isSilent

            if decoded.message.senderId != me.id {
                if activeOpenConversationId == decoded.conversationId {
                    Task { await markConversationRead(decoded.conversationId) }
                } else if !isSilentDelivery && ChatMeNotificationManager.shared.apnsHexToken.isEmpty {
                    let previewText: String = {
                        switch decoded.message.kind {
                        case "voice": return "🎙️ Message vocal"
                        case "gif": return "🎞️ GIF"
                        case "image": return "📷 Photo"
                        case "video": return "🎬 Vidéo"
                        default: return decoded.message.body.isEmpty ? "Nouveau message" : decoded.message.body
                        }
                    }()
                    ChatMeNotificationManager.shared.postLocalIncomingMessageBanner(
                        messageId: decoded.message.id,
                        senderName: decoded.message.senderName,
                        preview: previewText,
                        conversationId: decoded.conversationId
                    )
                }
            }
            Task { await refreshConversationHeader(decoded.conversationId) }

        case "message.updated":
            struct UpdMsgPayload: Decodable {
                let conversationId: Int
                let message: ChatMeMessage
            }
            guard let decoded = try? decoder.decode(UpdMsgPayload.self, from: frame.rawDataJSON) else { return }
            appendOrReplaceMessage(decoded.message, in: decoded.conversationId)

        case "message.deleted":
            struct DelMsgPayload: Decodable {
                let conversationId: Int
                let messageId: Int
            }
            guard let decoded = try? decoder.decode(DelMsgPayload.self, from: frame.rawDataJSON),
                  var list = messagesByConversation[decoded.conversationId],
                  let idx = list.firstIndex(where: { $0.id == decoded.messageId }) else { return }
            list[idx].deletedForEveryone = true
            list[idx].kind = "deleted"
            list[idx].body = "Ce message a été retiré"
            list[idx].mediaUrl = ""
            messagesByConversation[decoded.conversationId] = list

        case "message.purged":
            struct PurgedPayload: Decodable {
                let conversationId: Int
                let messageIds: [Int]
            }
            guard let decoded = try? decoder.decode(PurgedPayload.self, from: frame.rawDataJSON) else { return }
            let purgedSet = Set(decoded.messageIds)
            if var list = messagesByConversation[decoded.conversationId] {
                withAnimation(.easeOut(duration: 0.25)) {
                    list.removeAll { purgedSet.contains($0.id) }
                    messagesByConversation[decoded.conversationId] = list
                }
            }
            Task { await refreshConversationHeader(decoded.conversationId) }

        case "messages.ephemeral_armed":
            struct EphemeralArmedPayload: Decodable {
                let conversationId: Int
                let messageIds: [Int]
                let expiresAtUtc: String
            }
            guard let decoded = try? decoder.decode(EphemeralArmedPayload.self, from: frame.rawDataJSON),
                  var list = messagesByConversation[decoded.conversationId] else { return }
            let armedSet = Set(decoded.messageIds)
            for i in list.indices where armedSet.contains(list[i].id) {
                list[i].expiresAtUtc = decoded.expiresAtUtc
            }
            messagesByConversation[decoded.conversationId] = list

        case "reminders.updated":
            struct RemindersSyncPayload: Decodable {
                let reminders: [ChatMeMessageReminder]
            }
            guard let decoded = try? decoder.decode(RemindersSyncPayload.self, from: frame.rawDataJSON) else { return }
            self.reminders = decoded.reminders

        case "reminder.fired":
            struct ReminderFiredPayload: Decodable {
                let reminder: ChatMeMessageReminder?
                let reminders: [ChatMeMessageReminder]?
                let conversationId: Int
                let messageId: Int
            }
            guard let decoded = try? decoder.decode(ReminderFiredPayload.self, from: frame.rawDataJSON) else { return }
            if let list = decoded.reminders {
                self.reminders = list
            }
            ChatMeHaptics.medium()
            if let rem = decoded.reminder {
                showToast("⏰ Rappel · \(rem.senderName) : \(rem.messageSnippet)")
            } else {
                showToast("⏰ Rappel de message arrivé à échéance")
            }
            Task { await refreshConversationHeader(decoded.conversationId) }

        case "settings.updated":
            struct SettingsUpdatedPayload: Decodable {
                let otpRoutingDecision: String?
            }
            if let decoded = try? decoder.decode(SettingsUpdatedPayload.self, from: frame.rawDataJSON),
               let dec = decoded.otpRoutingDecision {
                self.otpRoutingDecision = dec
                if dec != "unset" { self.showingFirstLaunchOtpPrompt = false }
            }

        case "watch.sync":
            if let decoded = try? decoder.decode(ChatMeWatchSyncResponse.self, from: frame.rawDataJSON),
               let cid = decoded.conversationId,
               let idx = conversations.firstIndex(where: { $0.id == cid }) {
                conversations[idx].watchSession = decoded.active ? decoded.session : nil
            }

        case "scheduled.updated":
            struct ScheduledSyncPayload: Decodable {
                let conversationId: Int
                let scheduledMessages: [ChatMeScheduledMessage]
            }
            guard let decoded = try? decoder.decode(ScheduledSyncPayload.self, from: frame.rawDataJSON) else { return }
            let hydrated = hydrateScheduledList(decoded.scheduledMessages)
            scheduledMessagesByConversation[decoded.conversationId] = hydrated

        case "conversation.read":
            struct ReadPayload: Decodable {
                let conversationId: Int
                let readerUserId: Int
                let lastReadMessageId: Int
            }
            guard let decoded = try? decoder.decode(ReadPayload.self, from: frame.rawDataJSON),
                  decoded.readerUserId != me.id,
                  var list = messagesByConversation[decoded.conversationId] else { return }
            for i in list.indices where list[i].senderId == me.id && list[i].id <= decoded.lastReadMessageId {
                list[i].receiptState = "read"
            }
            messagesByConversation[decoded.conversationId] = list

        case "typing.changed":
            struct TypingPayload: Decodable {
                let conversationId: Int
                let userId: Int
                let kind: String
                let active: Bool
            }
            guard let decoded = try? decoder.decode(TypingPayload.self, from: frame.rawDataJSON),
                  let idx = conversations.firstIndex(where: { $0.id == decoded.conversationId }) else { return }
            var indicators = conversations[idx].typingUsers.filter { $0.userId != decoded.userId }
            if decoded.active && decoded.userId != me.id {
                indicators.append(ChatMeTypingIndicator(userId: decoded.userId, kind: decoded.kind))
            }
            conversations[idx].typingUsers = indicators

        case "presence.changed":
            struct PresencePayload: Decodable {
                let userId: Int
                let online: Bool
                let lastSeenUtc: String
            }
            guard let decoded = try? decoder.decode(PresencePayload.self, from: frame.rawDataJSON) else { return }
            for i in contacts.indices where contacts[i].id == decoded.userId {
                contacts[i].usesChatMe = true
                if contacts[i].onlineVisible {
                    contacts[i].isOnline = decoded.online
                    contacts[i].lastSeenUtc = decoded.lastSeenUtc
                } else {
                    contacts[i].isOnline = false
                    contacts[i].lastSeenUtc = ""
                }
            }
            for i in conversations.indices where conversations[i].peer?.id == decoded.userId {
                conversations[i].peer?.usesChatMe = true
                let visible = conversations[i].peer?.onlineVisible ?? true
                conversations[i].isOnline = visible ? decoded.online : false
                conversations[i].peer?.isOnline = visible ? decoded.online : false
                conversations[i].peer?.lastSeenUtc = visible ? decoded.lastSeenUtc : ""
            }

        case "location.updated":
            Task { await reloadFriendsMap() }

        case "conversation.created", "conversation.updated":
            Task { await refreshBootstrapSilently() }

        case "contacts.updated":
            Task { await reloadContacts() }

        case "story.new", "story.created":
            Task { await reloadStories() }

        case "story.question_received":
            Task { await reloadStoryQuestionsInbox() }

        case "clips.created":
            Task { await reloadClips() }

        case "instant_live.posted":
            Task { await reloadInstantLive() }

        case "live_room.started", "live_room.updated", "live_room.ended":
            Task { await reloadLiveRooms() }

        case "feed.updated":
            Task { await reloadDiscoverFeed() }

        case "community.voice_updated":
            Task { await reloadCommunities() }

        case "call.incoming":
            guard let incoming = try? decoder.decode(ChatMeCallRecord.self, from: frame.rawDataJSON) else { return }
            let isCaller = (me.id > 0 && incoming.caller?.id == me.id) || incoming.isOutgoing
            if isCaller {
                return
            }
            if self.activeCall?.id == incoming.id && self.activeCall?.status == "connected" {
                return
            }
            var enriched = incoming
            enriched.isOutgoing = false
            enriched.peer = incoming.caller ?? incoming.peer
            self.activeCall = enriched
            ChatMeCallKitManager.shared.updateCachedCallRecord(enriched)
            self.callKitMutedState = false
            ChatMeHaptics.medium()
            if enriched.status == "ringing" {
                // Laisse une fenêtre de 350 ms à PushKit VoIP pour enregistrer l'appel en premier si un push arrive simultanément
                let cid = enriched.id
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 350_000_000)
                    guard self.activeCall?.id == cid, self.activeCall?.status == "ringing" else { return }
                    if !ChatMeCallKitManager.shared.hasCallKitCall(for: cid) {
                        ChatMeCallKitManager.shared.reportIncomingCall(enriched)
                    }
                }
            }
            startCallStateSyncLoop(for: enriched.id)

        case "call.state":
            struct CallStatePayload: Decodable {
                let callId: String
                let status: String
            }
            guard let decoded = try? decoder.decode(CallStatePayload.self, from: frame.rawDataJSON) else { return }
            if activeCall?.id == decoded.callId {
                if decoded.status == "connected" {
                    promoteActiveCallToConnected()
                } else if decoded.status == "ended" || decoded.status == "declined" || decoded.status == "missed" {
                    stopCallStateSyncLoop()
                    stopCallTimer()
                    ChatMeVisioCallEngine.shared.disconnect()
                    ChatMeCallTonePlayer.shared.playEndedTone()
                    ChatMeCallKitManager.shared.endCall(callId: decoded.callId, remoteEnded: true)
                    ChatMeLiveActivityManager.shared.endCallActivities()
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 650_000_000)
                        if self.activeCall?.id == decoded.callId {
                            self.activeCall = nil
                            self.isActiveCallMinimizedPiP = false
                        }
                        await self.reloadCalls()
                    }
                }
            } else if decoded.status == "ended" || decoded.status == "declined" || decoded.status == "missed" {
                ChatMeCallTonePlayer.shared.stop()
                ChatMeCallKitManager.shared.endCall(callId: decoded.callId, remoteEnded: true)
            }

        default:
            break
        }
    }

    internal func appendOrReplaceMessage(_ rawMsg: ChatMeMessage, in conversationId: Int) {
        var msg = rawMsg
        ChatMePrivateRteCrypto.shared.hydrateMessage(&msg)
        var list = messagesByConversation[conversationId] ?? []
        if let idx = list.firstIndex(where: { $0.id == msg.id || (!msg.clientMsgId.isEmpty && $0.clientMsgId == msg.clientMsgId) }) {
            list[idx] = msg
        } else {
            list.append(msg)
            list.sort { (a: ChatMeMessage, b: ChatMeMessage) -> Bool in
                a.id < b.id
            }
        }
        messagesByConversation[conversationId] = list
    }

    internal func refreshConversationHeader(_ conversationId: Int) async {
        if let env: ChatMeConversationEnvelope = try? await api.getJSON("/conversations/\(conversationId)"),
           let updated = env.conversation {
            upsertConversation(updated)
        }
    }

    internal func upsertConversation(_ updated: ChatMeConversation) {
        if let idx = conversations.firstIndex(where: { $0.id == updated.id }) {
            conversations[idx] = updated
        } else {
            conversations.insert(updated, at: 0)
        }
        conversations.sort { (a: ChatMeConversation, b: ChatMeConversation) -> Bool in
            if a.isPinned != b.isPinned { return a.isPinned && !b.isPinned }
            return a.lastMessageAtUtc > b.lastMessageAtUtc
        }
    }

    // MARK: - 3. Actions Discussions, GIFs, Vocaux, Vidéos/Photos & Recherche

    /// Ouvre (ou rafraîchit immédiatement si déjà affichée à l'écran) une discussion suite à une notification ou un raccourci.
    public func requestOpenConversation(_ conversationId: Int, forceRefresh: Bool = true) {
        selectedTab = .chats
        pendingNavigationConversationId = conversationId
        if forceRefresh {
            conversationRefreshNonce &+= 1
            api.ensureWebSocketConnected()
            Task {
                await loadMessages(for: conversationId)
                await refreshBootstrapSilently()
            }
        }
    }

    public func loadMessages(for conversationId: Int) async {
        do {
            var qItems = [URLQueryItem(name: "limit", value: "100")]
            if let topicId = activeTopicIdByConversation[conversationId], topicId > 0 {
                qItems.append(URLQueryItem(name: "topicId", value: "\(topicId)"))
            }
            let res: ChatMeMessagesResponse = try await api.getJSON("/conversations/\(conversationId)/messages", queryItems: qItems)
            if res.ok {
                await ChatMePrivateRteCrypto.shared.ensureDeviceKeyRegistered(userId: me.id)
                var hydrated = res.messages
                for i in hydrated.indices {
                    ChatMePrivateRteCrypto.shared.hydrateMessage(&hydrated[i])
                }
                self.messagesByConversation[conversationId] = hydrated
                if let maxId = hydrated.map(\.id).max() {
                    ChatMeNotificationManager.shared.noteLatestMessageId(maxId)
                }
            }
            await loadScheduledMessages(for: conversationId)
            await markConversationRead(conversationId)
        } catch {}
    }

    /// Synchronisation incrémentale en direct d'un canal / d'une discussion déjà ouverte sans clignotement UI.
    public func pollOpenConversationMessages(for conversationId: Int) async {
        guard isAuthenticated else { return }
        do {
            let res: ChatMeMessagesResponse = try await api.getJSON("/conversations/\(conversationId)/messages", queryItems: [
                URLQueryItem(name: "limit", value: "100")
            ])
            guard res.ok else { return }
            var hydrated = res.messages
            for i in hydrated.indices {
                ChatMePrivateRteCrypto.shared.hydrateMessage(&hydrated[i])
            }
            let previous = self.messagesByConversation[conversationId] ?? []
            if previous != hydrated {
                let prevMaxId = previous.map(\.id).max() ?? 0
                let newMaxId = hydrated.map(\.id).max() ?? 0
                self.messagesByConversation[conversationId] = hydrated
                if newMaxId > 0 {
                    ChatMeNotificationManager.shared.noteLatestMessageId(newMaxId)
                }
                if newMaxId > prevMaxId {
                    if hydrated.contains(where: { $0.id > prevMaxId && $0.senderId != me.id }) {
                        await markConversationRead(conversationId)
                    }
                    await refreshConversationHeader(conversationId)
                }
            }
            await loadScheduledMessages(for: conversationId)
        } catch {}
    }

    public func fetchConversationSearchOverview(conversationId: Int, query: String = "") async -> ChatMeConversationSearchOverviewResponse? {
        var items: [URLQueryItem] = []
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty {
            items.append(URLQueryItem(name: "q", value: clean))
        }
        return try? await api.getJSON("/conversations/\(conversationId)/search-overview", queryItems: items)
    }

    public func markConversationRead(_ conversationId: Int) async {
        if let idx = conversations.firstIndex(where: { $0.id == conversationId }) {
            conversations[idx].unreadCount = 0
        }
        await api.postFireAndForget("/conversations/\(conversationId)/read")
    }

    public func sendText(
        _ text: String,
        in conversationId: Int,
        replyToId: Int? = nil,
        usePrivateRte: Bool = false,
        isSilent: Bool = false,
        sendEffect: String = "",
        topicId: Int? = nil,
        threadRootId: Int? = nil
    ) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if trimmed.hasPrefix("/"), threadRootId == nil {
            await executeSlashCommand(trimmed, in: conversationId)
            return
        }

        let clientMsgId = UUID().uuidString.lowercased()
        let convUsesPrte = conversations.first(where: { $0.id == conversationId })?.privateRteEnabled ?? false
        let shouldSealPrivateRte = canUsePrivateRte && (usePrivateRte || convUsesPrte)

        do {
            var payload: [String: Any] = [
                "kind": "text",
                "clientMsgId": clientMsgId,
                "isSilent": isSilent
            ]
            if !sendEffect.isEmpty { payload["sendEffect"] = sendEffect }
            if let resolvedTopic = topicId ?? activeTopicIdByConversation[conversationId], resolvedTopic > 0 {
                payload["topicId"] = resolvedTopic
            }
            if let threadRootId, threadRootId > 0 {
                payload["threadRootId"] = threadRootId
            }
            if let replyToId { payload["replyToId"] = replyToId }

            if shouldSealPrivateRte {
                let prteEnv = try await ChatMePrivateRteCrypto.shared.sealChatMessage(
                    userId: me.id,
                    senderEmail: me.email.isEmpty ? me.vipleMail : me.email,
                    conversationId: conversationId,
                    plainText: trimmed
                )
                payload["privateRteEnvelope"] = prteEnv
            } else {
                payload["body"] = trimmed
            }

            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: payload)
            if let msg = res.message {
                if threadRootId == nil {
                    appendOrReplaceMessage(msg, in: conversationId)
                }
                if ["confetti", "fireworks", "hearts"].contains(sendEffect) {
                    triggerFullScreenEffect(sendEffect)
                }
                await refreshConversationHeader(conversationId)
            } else if let err = res.error {
                showToast(err)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    // MARK: - Envoi Programmé de Messages (date et heure au choix de l'utilisateur)

    private func hydrateScheduledList(_ items: [ChatMeScheduledMessage]) -> [ChatMeScheduledMessage] {
        var out = items
        for i in out.indices {
            if out[i].isPrivateRte,
               let rawEnv = out[i].privateRteEnvelopeJson,
               !rawEnv.isEmpty,
               let plain = ChatMePrivateRteCrypto.shared.decryptChatEnvelope(rawEnv) {
                out[i].body = plain
            }
        }
        out.sort { $0.scheduledForUtc < $1.scheduledForUtc }
        return out
    }

    public func scheduledCount(for conversationId: Int) -> Int {
        scheduledMessagesByConversation[conversationId]?.count ?? 0
    }

    public func loadScheduledMessages(for conversationId: Int) async {
        guard isAuthenticated else { return }
        if let res: ChatMeScheduledMessagesResponse = try? await api.getJSON("/conversations/\(conversationId)/scheduled-messages"),
           res.ok,
           let list = res.scheduledMessages {
            let hydrated = hydrateScheduledList(list)
            if scheduledMessagesByConversation[conversationId] != hydrated {
                scheduledMessagesByConversation[conversationId] = hydrated
            }
        }
    }

    @discardableResult
    public func scheduleText(
        _ text: String,
        at scheduledDate: Date,
        in conversationId: Int,
        replyToId: Int? = nil,
        usePrivateRte: Bool = false,
        isSilent: Bool = false
    ) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let clientMsgId = UUID().uuidString.lowercased()
        let convUsesPrte = conversations.first(where: { $0.id == conversationId })?.privateRteEnabled ?? false
        let shouldSealPrivateRte = canUsePrivateRte && (usePrivateRte || convUsesPrte)
        let isoUtc = ChatMeDateFormatter.toUTCISOString(scheduledDate)

        do {
            var payload: [String: Any] = [
                "kind": "text",
                "clientMsgId": clientMsgId,
                "scheduledAtUtc": isoUtc,
                "isSilent": isSilent
            ]
            if let replyToId { payload["replyToId"] = replyToId }

            if shouldSealPrivateRte {
                let prteEnv = try await ChatMePrivateRteCrypto.shared.sealChatMessage(
                    userId: me.id,
                    senderEmail: me.email.isEmpty ? me.vipleMail : me.email,
                    conversationId: conversationId,
                    plainText: trimmed
                )
                payload["privateRteEnvelope"] = prteEnv
            } else {
                payload["body"] = trimmed
            }

            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/conversations/\(conversationId)/scheduled-messages", body: payload)
            guard res.ok else {
                showToast(res.error ?? "Impossible de programmer ce message.")
                return false
            }
            if let list = res.scheduledMessages {
                scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
            } else {
                await loadScheduledMessages(for: conversationId)
            }
            ChatMeHaptics.success()
            showToast("Message programmé pour \(ChatMeDateFormatter.scheduledSummaryText(for: scheduledDate))")
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func schedulePhotoOrVideo(
        data: Data,
        fileName: String,
        mimeType: String,
        explicitKind: String? = nil,
        caption: String,
        at scheduledDate: Date,
        in conversationId: Int,
        replyToId: Int? = nil
    ) async {
        let inferredKind: String = {
            if let explicitKind, !explicitKind.isEmpty { return explicitKind }
            let lowerMime = mimeType.lowercased()
            let lowerName = fileName.lowercased()
            if lowerMime == "image/gif" || lowerName.hasSuffix(".gif") { return "gif" }
            if lowerMime.hasPrefix("video/") || lowerName.hasSuffix(".mp4") || lowerName.hasSuffix(".mov") || lowerName.hasSuffix(".m4v") {
                return "video"
            }
            return "image"
        }()

        do {
            let uploaded = try await api.uploadMediaMultipart(
                fileData: data,
                fileName: fileName,
                mimeType: mimeType,
                fields: ["kind": inferredKind]
            )
            guard uploaded.ok, let mediaUrl = uploaded.mediaUrl, !mediaUrl.isEmpty else {
                showToast(uploaded.error ?? "Échec de l'envoi du média.")
                return
            }

            var payload: [String: Any] = [
                "kind": uploaded.kind ?? inferredKind,
                "body": caption,
                "mediaUrl": mediaUrl,
                "mediaName": fileName,
                "mediaMime": mimeType,
                "mediaSize": data.count,
                "clientMsgId": UUID().uuidString.lowercased(),
                "scheduledAtUtc": ChatMeDateFormatter.toUTCISOString(scheduledDate)
            ]
            if let replyToId { payload["replyToId"] = replyToId }

            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/conversations/\(conversationId)/scheduled-messages", body: payload)
            if res.ok {
                if let list = res.scheduledMessages {
                    scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
                } else {
                    await loadScheduledMessages(for: conversationId)
                }
                ChatMeHaptics.success()
                showToast("Média programmé pour \(ChatMeDateFormatter.scheduledSummaryText(for: scheduledDate))")
            } else {
                showToast(res.error ?? "Impossible de programmer ce média.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    @discardableResult
    public func updateScheduledMessage(
        scheduledId: Int,
        in conversationId: Int,
        newBody: String?,
        newDate: Date?,
        isPrivateRte: Bool = false
    ) async -> Bool {
        var payload: [String: Any] = [:]
        if let newDate {
            payload["scheduledAtUtc"] = ChatMeDateFormatter.toUTCISOString(newDate)
        }
        do {
            if let newBody {
                let clean = newBody.trimmingCharacters(in: .whitespacesAndNewlines)
                if isPrivateRte && canUsePrivateRte {
                    let prteEnv = try await ChatMePrivateRteCrypto.shared.sealChatMessage(
                        userId: me.id,
                        senderEmail: me.email.isEmpty ? me.vipleMail : me.email,
                        conversationId: conversationId,
                        plainText: clean
                    )
                    payload["privateRteEnvelope"] = prteEnv
                } else {
                    payload["body"] = clean
                }
            }

            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/scheduled-messages/\(scheduledId)/update", body: payload)
            guard res.ok else {
                showToast(res.error ?? "Modification impossible.")
                return false
            }
            if let list = res.scheduledMessages {
                scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
            } else {
                await loadScheduledMessages(for: conversationId)
            }
            ChatMeHaptics.light()
            showToast("Envoi programmé mis à jour")
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func sendScheduledMessageNow(scheduledId: Int, in conversationId: Int) async {
        do {
            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/scheduled-messages/\(scheduledId)/send-now", body: [:])
            guard res.ok else {
                showToast(res.error ?? "Impossible d'envoyer maintenant.")
                return
            }
            if let list = res.scheduledMessages {
                scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
            } else {
                await loadScheduledMessages(for: conversationId)
            }
            if let sent = res.message {
                appendOrReplaceMessage(sent, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
            ChatMeHaptics.success()
            showToast("Message envoyé maintenant")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func cancelScheduledMessage(scheduledId: Int, in conversationId: Int) async {
        do {
            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/scheduled-messages/\(scheduledId)/cancel", body: [:])
            if res.ok {
                if let list = res.scheduledMessages {
                    scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
                } else {
                    scheduledMessagesByConversation[conversationId]?.removeAll { $0.id == scheduledId }
                }
                ChatMeHaptics.light()
                showToast("Envoi programmé annulé")
            } else {
                showToast(res.error ?? "Annulation impossible.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendSticker(_ emojiSticker: String, in conversationId: Int, isSilent: Bool = false) async {
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: [
                "kind": "sticker",
                "body": emojiSticker,
                "clientMsgId": UUID().uuidString.lowercased(),
                "isSilent": isSilent
            ])
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
        } catch {}
    }

    public func loadTrendingGifs() async {
        if let res: ChatMeGifsResponse = try? await api.getJSON("/gifs/trending", queryItems: [
            URLQueryItem(name: "limit", value: "120")
        ]) {
            trendingGifs = res.gifs
        }
    }

    public func searchGifs(query: String) async {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            gifSearchResults = trendingGifs
            return
        }
        if let res: ChatMeGifsResponse = try? await api.getJSON("/gifs/search", queryItems: [
            URLQueryItem(name: "q", value: clean),
            URLQueryItem(name: "limit", value: "100")
        ]) {
            gifSearchResults = res.gifs
        }
    }

    public func sendCatalogGif(_ gif: ChatMeGifItem, in conversationId: Int, replyToId: Int? = nil, isSilent: Bool = false) async {
        var payload: [String: Any] = [
            "kind": "gif",
            "body": "",
            "mediaUrl": gif.url,
            "mediaName": "\(gif.id).gif",
            "mediaMime": "image/gif",
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent
        ]
        if let replyToId { payload["replyToId"] = replyToId }

        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: payload)
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func scheduleCatalogGif(_ gif: ChatMeGifItem, at scheduledDate: Date, in conversationId: Int, replyToId: Int? = nil) async {
        var payload: [String: Any] = [
            "kind": "gif",
            "body": "",
            "mediaUrl": gif.url,
            "mediaName": "\(gif.id).gif",
            "mediaMime": "image/gif",
            "clientMsgId": UUID().uuidString.lowercased(),
            "scheduledAtUtc": ChatMeDateFormatter.toUTCISOString(scheduledDate)
        ]
        if let replyToId { payload["replyToId"] = replyToId }

        do {
            let res: ChatMeScheduledMessagesResponse = try await api.postJSON("/conversations/\(conversationId)/scheduled-messages", body: payload)
            if res.ok {
                if let list = res.scheduledMessages {
                    scheduledMessagesByConversation[conversationId] = hydrateScheduledList(list)
                } else {
                    await loadScheduledMessages(for: conversationId)
                }
                ChatMeHaptics.success()
                showToast("GIF programmé pour \(ChatMeDateFormatter.scheduledSummaryText(for: scheduledDate))")
            } else {
                showToast(res.error ?? "Impossible de programmer ce GIF.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendVoiceMessage(
        data: Data,
        duration: Double,
        waveform: [Double],
        in conversationId: Int,
        replyToId: Int? = nil,
        isSilent: Bool = false
    ) async {
        let waveJSON = (try? JSONSerialization.data(withJSONObject: waveform)).flatMap { String(data: $0, encoding: .utf8) } ?? "[]"
        var fields: [String: String] = [
            "conversationId": "\(conversationId)",
            "voice": "true",
            "kind": "voice",
            "durationSeconds": String(format: "%.2f", duration),
            "waveform": waveJSON,
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent ? "true" : "false"
        ]
        if let replyToId { fields["replyToId"] = "\(replyToId)" }

        do {
            let res = try await api.uploadMediaMultipart(
                fileData: data,
                fileName: "vocal_\(Int(Date().timeIntervalSince1970)).m4a",
                mimeType: "audio/mp4",
                fields: fields
            )
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
                Task {
                    await ChatMeAudioEngine.shared.ensureTranscript(for: msg)
                }
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    // MARK: - Brouillons Persistés par Discussion & Traduction Instantanée

    private func loadPersistedDrafts() {
        guard let raw = UserDefaults.standard.data(forKey: Self.persistedDraftsKey),
              let decoded = try? JSONDecoder().decode([String: ChatMeConversationDraft].self, from: raw) else {
            return
        }
        var mapped: [Int: ChatMeConversationDraft] = [:]
        for (k, v) in decoded {
            if let id = Int(k), !v.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                mapped[id] = v
            }
        }
        self.draftsByConversation = mapped
    }

    private func persistDraftsToDisk() {
        var stringKeyed: [String: ChatMeConversationDraft] = [:]
        for (k, v) in draftsByConversation where !v.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            stringKeyed["\(k)"] = v
        }
        if let encoded = try? JSONEncoder().encode(stringKeyed) {
            UserDefaults.standard.set(encoded, forKey: Self.persistedDraftsKey)
        }
    }

    public func draftText(for conversationId: Int) -> String {
        draftsByConversation[conversationId]?.text ?? ""
    }

    public func draftReplyMessageId(for conversationId: Int) -> Int? {
        draftsByConversation[conversationId]?.replyToMessageId
    }

    public func saveDraft(text: String, replyToMessageId: Int?, for conversationId: Int) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            if draftsByConversation[conversationId] != nil {
                draftsByConversation.removeValue(forKey: conversationId)
                persistDraftsToDisk()
            }
        } else {
            let entry = ChatMeConversationDraft(text: text, replyToMessageId: replyToMessageId, updatedAt: Date())
            if draftsByConversation[conversationId]?.text != text || draftsByConversation[conversationId]?.replyToMessageId != replyToMessageId {
                draftsByConversation[conversationId] = entry
                persistDraftsToDisk()
            }
        }
    }

    public func clearDraft(for conversationId: Int) {
        if draftsByConversation.removeValue(forKey: conversationId) != nil {
            persistDraftsToDisk()
        }
    }

    public func translateMessage(_ message: ChatMeMessage, targetLang: String = "fr") async {
        let sourceText: String = {
            if message.kind == "voice" {
                let tr = ChatMeAudioEngine.shared.resolvedTranscript(for: message) ?? message.transcript
                return tr.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return message.body.trimmingCharacters(in: .whitespacesAndNewlines)
        }()
        guard !sourceText.isEmpty else {
            showToast("Aucun texte à traduire dans ce message.")
            return
        }
        guard !translatingMessageIds.contains(message.id) else { return }

        translatingMessageIds.insert(message.id)
        defer { translatingMessageIds.remove(message.id) }

        do {
            let res: ChatMeTranslateResponse = try await api.postJSON("/messages/translate", body: [
                "text": sourceText,
                "targetLang": targetLang,
                "sourceLang": "auto"
            ])
            if res.ok, let translated = res.translatedText, !translated.isEmpty {
                translationsByMessageId[message.id] = ChatMeInlineTranslation(
                    translatedText: translated,
                    detectedSourceLang: (res.detectedSourceLang ?? "auto").uppercased(),
                    targetLang: (res.targetLang ?? targetLang).uppercased()
                )
                ChatMeHaptics.light()
            } else {
                showToast(res.error ?? "Traduction indisponible.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func hideTranslation(for messageId: Int) {
        translationsByMessageId.removeValue(forKey: messageId)
    }

    public func sendPhotoOrVideo(
        data: Data,
        fileName: String,
        mimeType: String,
        explicitKind: String? = nil,
        caption: String,
        in conversationId: Int,
        replyToId: Int? = nil,
        isSilent: Bool = false,
        isViewOnce: Bool = false,
        isHdMedia: Bool = false,
        sendEffect: String = ""
    ) async {
        let inferredKind: String = {
            if let explicitKind, !explicitKind.isEmpty { return explicitKind }
            let lowerMime = mimeType.lowercased()
            let lowerName = fileName.lowercased()
            if lowerMime == "image/gif" || lowerName.hasSuffix(".gif") { return "gif" }
            if lowerMime.hasPrefix("video/") || lowerName.hasSuffix(".mp4") || lowerName.hasSuffix(".mov") || lowerName.hasSuffix(".m4v") {
                return "video"
            }
            return "image"
        }()

        var fields: [String: String] = [
            "conversationId": "\(conversationId)",
            "kind": inferredKind,
            "caption": caption,
            "clientMsgId": UUID().uuidString.lowercased(),
            "isSilent": isSilent ? "true" : "false",
            "isViewOnce": isViewOnce ? "true" : "false",
            "isHdMedia": isHdMedia ? "true" : "false"
        ]
        if !sendEffect.isEmpty { fields["sendEffect"] = sendEffect }
        if let activeTopic = activeTopicIdByConversation[conversationId], activeTopic > 0 {
            fields["topicId"] = "\(activeTopic)"
        }
        if let replyToId { fields["replyToId"] = "\(replyToId)" }

        do {
            let res = try await api.uploadMediaMultipart(
                fileData: data,
                fileName: fileName,
                mimeType: mimeType,
                fields: fields
            )
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendPoll(
        question: String,
        options: [String],
        allowMultiple: Bool,
        in conversationId: Int
    ) async {
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: [
                "kind": "poll",
                "pollQuestion": question,
                "pollOptions": options,
                "pollAllowMultiple": allowMultiple,
                "clientMsgId": UUID().uuidString.lowercased()
            ])
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func sendLocation(
        latitude: Double,
        longitude: Double,
        label: String,
        addressText: String = "",
        liveDurationMinutes: Int? = nil,
        speedMps: Double = 0,
        heading: Double = -1,
        accuracy: Double = 15,
        replyToId: Int? = nil,
        in conversationId: Int
    ) async {
        var payload: [String: Any] = [
            "kind": "location",
            "body": label,
            "latitude": latitude,
            "longitude": longitude,
            "locationLabel": label,
            "addressText": addressText,
            "speedMps": speedMps,
            "heading": heading,
            "accuracy": accuracy,
            "clientMsgId": UUID().uuidString.lowercased()
        ]
        if let liveDurationMinutes, liveDurationMinutes > 0 {
            payload["liveDurationMinutes"] = liveDurationMinutes
        }
        if let replyToId {
            payload["replyToId"] = replyToId
        }
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: payload)
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
                ChatMeHaptics.success()
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func stopLiveLocation(messageId: Int, in conversationId: Int) async {
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/live-location/stop", body: [:]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
            ChatMeHaptics.light()
            showToast("Partage de position en direct arrêté")
        }
    }

    public func sendSharedContact(_ contact: ChatMeUser, in conversationId: Int) async {
        let contactDict: [String: Any] = [
            "userId": contact.id,
            "displayName": contact.displayName,
            "handle": contact.handle,
            "vipleMail": contact.vipleMail,
            "avatarUrl": contact.avatarUrl
        ]
        do {
            let res: ChatMeSingleMessageResponse = try await api.postJSON("/conversations/\(conversationId)/messages", body: [
                "kind": "contact",
                "body": contact.displayName,
                "sharedContact": contactDict,
                "clientMsgId": UUID().uuidString.lowercased()
            ])
            if let msg = res.message {
                appendOrReplaceMessage(msg, in: conversationId)
                await refreshConversationHeader(conversationId)
            }
        } catch {}
    }

    public func notifyTyping(in conversationId: Int, kind: String = "typing", active: Bool) {
        Task {
            await api.postFireAndForget("/conversations/\(conversationId)/typing", body: [
                "kind": kind,
                "active": active
            ])
        }
    }

    public func toggleReaction(messageId: Int, emoji: String, in conversationId: Int) async {
        ChatMeHaptics.light()
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/react", body: ["emoji": emoji]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
        }
    }

    public func votePoll(messageId: Int, optionId: String, in conversationId: Int) async {
        ChatMeHaptics.light()
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/poll-vote", body: ["optionId": optionId]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
        }
    }

    public func editMessage(messageId: Int, newBody: String, in conversationId: Int) async {
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/messages/\(messageId)/edit", body: ["body": newBody]),
           let updated = res.message {
            appendOrReplaceMessage(updated, in: conversationId)
        }
    }

    public func deleteMessageForEveryone(messageId: Int, in conversationId: Int) async {
        await api.postFireAndForget("/messages/\(messageId)/delete")
        if var list = messagesByConversation[conversationId],
           let idx = list.firstIndex(where: { $0.id == messageId }) {
            list[idx].deletedForEveryone = true
            list[idx].kind = "deleted"
            list[idx].body = "Ce message a été retiré"
            messagesByConversation[conversationId] = list
        }
    }

    public func toggleStarMessage(messageId: Int, in conversationId: Int) async {
        struct StarResp: Decodable { let ok: Bool; let isStarred: Bool }
        if let res: StarResp = try? await api.postJSON("/messages/\(messageId)/star", body: [:]) {
            if res.isStarred { starredMessageIds.insert(messageId) } else { starredMessageIds.remove(messageId) }
            if var list = messagesByConversation[conversationId],
               let idx = list.firstIndex(where: { $0.id == messageId }) {
                list[idx].isStarred = res.isStarred
                messagesByConversation[conversationId] = list
            }
        }
    }

    public func loadStarredMessages() async {
        if let res: ChatMeMessagesResponse = try? await api.getJSON("/messages/starred") {
            self.starredMessages = res.messages
        }
    }

    public func forwardMessage(_ msg: ChatMeMessage, to targetConversationId: Int) async {
        var payload: [String: Any] = [
            "kind": msg.kind == "deleted" ? "text" : msg.kind,
            "body": msg.body,
            "mediaUrl": msg.mediaUrl,
            "mediaName": msg.mediaName,
            "mediaMime": msg.mediaMime,
            "durationSeconds": msg.durationSeconds,
            "forwardedFromName": msg.senderName,
            "clientMsgId": UUID().uuidString.lowercased()
        ]
        if let lat = msg.latitude, let lon = msg.longitude {
            payload["latitude"] = lat
            payload["longitude"] = lon
            payload["locationLabel"] = msg.locationLabel
        }
        if let res: ChatMeSingleMessageResponse = try? await api.postJSON("/conversations/\(targetConversationId)/messages", body: payload),
           let created = res.message {
            appendOrReplaceMessage(created, in: targetConversationId)
            await refreshConversationHeader(targetConversationId)
            showToast("Message transféré")
        }
    }

    // MARK: - 4. Préférences, Thèmes, Groupes, Canaux & Cenelis MailRTE (`.mrte`)

    public func startDirectConversation(with peerUserId: Int, mailRteEnabled: Bool = false) async -> ChatMeConversation? {
        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/direct", body: [
            "peerUserId": peerUserId,
            "mailRteEnabled": mailRteEnabled
        ]), let conv = env.conversation {
            upsertConversation(conv)
            return conv
        }
        return nil
    }

    public func createGroupConversation(
        title: String,
        description: String,
        themeId: String,
        memberIds: [Int],
        kind: String = "group",
        mailRteEnabled: Bool = false
    ) async -> ChatMeConversation? {
        do {
            let env: ChatMeConversationEnvelope = try await api.postJSON("/conversations/group", body: [
                "title": title,
                "description": description,
                "themeId": themeId,
                "memberIds": memberIds,
                "kind": kind,
                "mailRteEnabled": mailRteEnabled
            ])
            if let conv = env.conversation {
                upsertConversation(conv)
                return conv
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func setConversationPreference(
        _ conv: ChatMeConversation,
        isPinned: Bool? = nil,
        isMuted: Bool? = nil,
        isArchived: Bool? = nil,
        unreadOverride: Bool? = nil,
        wallpaperUrl: String? = nil,
        wallpaperDimming: Double? = nil,
        wallpaperBlur: Double? = nil,
        fontScale: String? = nil,
        isLocked: Bool? = nil
    ) async {
        var body: [String: Any] = [:]
        if let isPinned { body["isPinned"] = isPinned }
        if let isMuted { body["isMuted"] = isMuted }
        if let isArchived { body["isArchived"] = isArchived }
        if let unreadOverride { body["unreadOverride"] = unreadOverride }
        if let wallpaperUrl { body["wallpaperUrl"] = wallpaperUrl }
        if let wallpaperDimming { body["wallpaperDimming"] = wallpaperDimming }
        if let wallpaperBlur { body["wallpaperBlur"] = wallpaperBlur }
        if let fontScale { body["fontScale"] = fontScale }
        if let isLocked { body["isLocked"] = isLocked }

        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/\(conv.id)/preferences", body: body),
           let updated = env.conversation {
            upsertConversation(updated)
        }
    }

    public func uploadConversationWallpaper(imageData: Data, for conv: ChatMeConversation) async {
        do {
            let uploaded = try await api.uploadMediaMultipart(
                fileData: imageData,
                fileName: "wallpaper_\(conv.id)_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            if let mediaUrl = uploaded.mediaUrl, !mediaUrl.isEmpty {
                await setConversationPreference(conv, wallpaperUrl: mediaUrl)
                ChatMeHaptics.success()
                showToast("Fond d'écran appliqué à la discussion")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func clearConversationWallpaper(for conv: ChatMeConversation) async {
        await setConversationPreference(conv, wallpaperUrl: "")
        ChatMeHaptics.light()
        showToast("Fond d'écran retiré")
    }

    public func updateConversationSettings(
        conversationId: Int,
        title: String? = nil,
        description: String? = nil,
        themeId: String? = nil,
        disappearingSeconds: Int? = nil,
        mailRteEnabled: Bool? = nil,
        privateRteEnabled: Bool? = nil,
        pinnedMessageId: Int? = nil,
        clearPinned: Bool = false,
        bubbleStyle: String? = nil,
        wallpaperPattern: String? = nil,
        customPrimaryHex: String? = nil,
        customSecondaryHex: String? = nil,
        quickReactionEmoji: String? = nil,
        ephemeralMode: String? = nil
    ) async {
        var body: [String: Any] = ["clearPinned": clearPinned]
        if let title { body["title"] = title }
        if let description { body["description"] = description }
        if let themeId { body["themeId"] = themeId }
        if let disappearingSeconds { body["disappearingSeconds"] = disappearingSeconds }
        if let ephemeralMode { body["ephemeralMode"] = ephemeralMode }
        if let mailRteEnabled { body["mailRteEnabled"] = mailRteEnabled }
        if let privateRteEnabled { body["privateRteEnabled"] = privateRteEnabled }
        if let pinnedMessageId { body["pinnedMessageId"] = pinnedMessageId }
        if let bubbleStyle { body["bubbleStyle"] = bubbleStyle }
        if let wallpaperPattern { body["wallpaperPattern"] = wallpaperPattern }
        if let customPrimaryHex { body["customPrimaryHex"] = customPrimaryHex }
        if let customSecondaryHex { body["customSecondaryHex"] = customSecondaryHex }
        if let quickReactionEmoji { body["quickReactionEmoji"] = quickReactionEmoji }

        if let env: ChatMeConversationEnvelope = try? await api.postJSON("/conversations/\(conversationId)/settings", body: body),
           let updated = env.conversation {
            upsertConversation(updated)
            await loadMessages(for: conversationId)
        }
    }

    public func leaveGroup(conversationId: Int) async {
        await api.postFireAndForget("/conversations/\(conversationId)/leave")
        conversations.removeAll { $0.id == conversationId }
    }

    // MARK: - 5. Carte des Amis en Temps Réel

    public func reloadFriendsMap() async {
        if let res: ChatMeFriendsMapResponse = try? await api.getJSON("/location/friends") {
            friendsLocations = res.friends
        }
    }

    public func updateMyLocation(
        latitude: Double,
        longitude: Double,
        accuracy: Double,
        label: String,
        sharingEnabled: Bool,
        liveDurationMinutes: Int? = nil,
        speedMps: Double = 0,
        heading: Double = -1,
        addressText: String = ""
    ) async {
        var body: [String: Any] = [
            "latitude": latitude,
            "longitude": longitude,
            "accuracy": accuracy,
            "label": label,
            "sharingEnabled": sharingEnabled,
            "speedMps": speedMps,
            "heading": heading,
            "addressText": addressText
        ]
        if let liveDurationMinutes {
            body["liveDurationMinutes"] = liveDurationMinutes
        }
        do {
            let res: ChatMeFriendsMapResponse = try await api.postJSON("/location/update", body: body)
            if res.ok {
                me.locationSharingEnabled = sharingEnabled
                friendsLocations = res.friends
            }
        } catch {}
    }

    // MARK: - 6. Contacts, Profils Complets, Suppression, Blocage & Signalement (VipleAPI)

    public func searchDirectory(query: String) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else {
            directoryResults = []
            return
        }
        isSearchingDirectory = true
        defer { isSearchingDirectory = false }

        if let res: ChatMeUsersSearchResponse = try? await api.getJSON("/users/search", queryItems: [
            URLQueryItem(name: "q", value: q)
        ]) {
            directoryResults = res.users
        }
    }

    public func fetchFullUserProfile(userId: Int) async -> ChatMeUser? {
        if let env: ChatMeUserProfileEnvelope = try? await api.getJSON("/users/\(userId)/profile"),
           let prof = env.profile {
            if prof.id == me.id {
                me = prof
            }
            return prof
        }
        return nil
    }

    public func reloadContacts() async {
        if let res: ChatMeContactsResponse = try? await api.getJSON("/contacts") {
            contacts = res.contacts
            incomingRequests = res.incomingRequests
            outgoingRequests = res.outgoingRequests
            if let blocked = res.blockedUsers {
                blockedUsers = blocked
            }
        }
    }

    public func sendFriendRequest(target: String) async {
        do {
            let res: ChatMeContactsResponse = try await api.postJSON("/contacts/request", body: ["target": target])
            if res.ok {
                contacts = res.contacts
                incomingRequests = res.incomingRequests
                outgoingRequests = res.outgoingRequests
                for idx in directoryResults.indices where "\(directoryResults[idx].id)" == target || directoryResults[idx].handle == target {
                    directoryResults[idx].relationshipStatus = "pending_outgoing"
                }
                showToast("Invitation d'ami envoyée")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func respondFriendRequest(peerUserId: Int, accept: Bool) async {
        if let res: ChatMeContactsResponse = try? await api.postJSON("/contacts/respond", body: [
            "peerUserId": peerUserId,
            "accept": accept
        ]) {
            contacts = res.contacts
            incomingRequests = res.incomingRequests
            outgoingRequests = res.outgoingRequests
            if accept { await refreshBootstrapSilently() }
        }
    }

    public func removeFriend(peerUserId: Int) async {
        do {
            let res: ChatMeContactsResponse = try await api.postJSON("/contacts/remove", body: ["peerUserId": peerUserId])
            if res.ok {
                contacts = res.contacts
                incomingRequests = res.incomingRequests
                outgoingRequests = res.outgoingRequests
                for idx in directoryResults.indices where directoryResults[idx].id == peerUserId {
                    directoryResults[idx].relationshipStatus = "none"
                }
                showToast("Contact retiré de vos amis")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func blockUser(peerUserId: Int, reason: String = "") async {
        do {
            let res: ChatMeContactsResponse = try await api.postJSON("/contacts/block", body: [
                "peerUserId": peerUserId,
                "reason": reason
            ])
            if res.ok {
                contacts = res.contacts
                incomingRequests = res.incomingRequests
                outgoingRequests = res.outgoingRequests
                if let blocked = res.blockedUsers { blockedUsers = blocked }
                showToast("Ce compte a été bloqué")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func unblockUser(peerUserId: Int) async {
        if let res: ChatMeContactsResponse = try? await api.postJSON("/contacts/unblock", body: ["peerUserId": peerUserId]),
           res.ok {
            contacts = res.contacts
            if let blocked = res.blockedUsers { blockedUsers = blocked }
            showToast("Compte débloqué")
        }
    }

    public func reportUser(peerUserId: Int, reason: String, details: String, conversationId: Int? = nil) async {
        var body: [String: Any] = [
            "targetUserId": peerUserId,
            "reason": reason,
            "details": details
        ]
        if let conversationId { body["conversationId"] = conversationId }
        await api.postFireAndForget("/reports", body: body)
        showToast("Signalement transmis à l'équipe de modération")
    }

    public func toggleFavoriteContact(peerUserId: Int, isFavorite: Bool) async {
        await api.postFireAndForget("/contacts/favorite", body: [
            "peerUserId": peerUserId,
            "isFavorite": isFavorite
        ])
        await reloadContacts()
        syncFavoriteContactsWidget()
    }

    // MARK: - 7. Stories 24h & Note Bulle

    public func reloadStories() async {
        if let res: ChatMeStoriesResponse = try? await api.getJSON("/stories") {
            stories = res.stories
        }
    }

    public func publishTextStory(
        caption: String,
        gradientId: String,
        audience: String = "everyone",
        hasQuestionBox: Bool = false,
        questionPrompt: String = ""
    ) async {
        if let res: ChatMeStoriesResponse = try? await api.postJSON("/stories", body: [
            "kind": "text",
            "caption": caption,
            "backgroundGradient": gradientId,
            "audience": audience,
            "hasQuestionBox": hasQuestionBox,
            "questionPrompt": questionPrompt
        ]) {
            stories = res.stories
            ChatMeHaptics.success()
        }
    }

    public func publishPhotoStory(
        imageData: Data,
        caption: String,
        music: ChatMeStoryMusicTrack? = nil,
        locationLabel: String = "",
        audience: String = "everyone",
        hasQuestionBox: Bool = false,
        questionPrompt: String = "",
        latitude: Double? = nil,
        longitude: Double? = nil,
        filterPreset: String = "none"
    ) async {
        do {
            let upload = try await api.uploadMediaMultipart(
                fileData: imageData,
                fileName: "story_\(Int(Date().timeIntervalSince1970)).jpg",
                mimeType: "image/jpeg"
            )
            if let mediaUrl = upload.mediaUrl {
                var body: [String: Any] = [
                    "kind": "image",
                    "caption": caption,
                    "mediaUrl": mediaUrl,
                    "locationLabel": locationLabel,
                    "audience": audience,
                    "hasQuestionBox": hasQuestionBox,
                    "questionPrompt": questionPrompt,
                    "filterPreset": filterPreset
                ]
                if let latitude { body["latitude"] = latitude }
                if let longitude { body["longitude"] = longitude }
                if let music {
                    body["musicTitle"] = music.title
                    body["musicArtist"] = music.artist
                    body["musicPreviewUrl"] = music.previewUrl
                    body["musicCoverUrl"] = music.coverUrl
                }
                if let res: ChatMeStoriesResponse = try? await api.postJSON("/stories", body: body) {
                    stories = res.stories
                    if audience == "public_map" {
                        await reloadMapMoments()
                    }
                    ChatMeHaptics.success()
                    showToast(isAdminModeActive ? "Story publiée sur @chatme" : "Story publiée (visible 24h)")
                }
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func searchStoryMusic(query: String) async -> [ChatMeStoryMusicTrack] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let res: ChatMeStoryMusicSearchResponse = try? await api.getJSON("/stories/music/search", queryItems: [
            URLQueryItem(name: "q", value: clean)
        ]), res.ok {
            return res.tracks
        }
        return []
    }

    public func toggleStoryLike(storyId: Int) async {
        ChatMeHaptics.light()
        for gIdx in stories.indices {
            if let sIdx = stories[gIdx].items.firstIndex(where: { $0.id == storyId }) {
                let wasLiked = stories[gIdx].items[sIdx].likedByMe
                stories[gIdx].items[sIdx].likedByMe = !wasLiked
                stories[gIdx].items[sIdx].likeCount = max(0, stories[gIdx].items[sIdx].likeCount + (wasLiked ? -1 : 1))
            }
        }
        if let res: ChatMeStoryLikeResponse = try? await api.postJSON("/stories/\(storyId)/like", body: [:]),
           res.ok, let srvLiked = res.liked, let srvCount = res.likeCount {
            for gIdx in stories.indices {
                if let sIdx = stories[gIdx].items.firstIndex(where: { $0.id == storyId }) {
                    stories[gIdx].items[sIdx].likedByMe = srvLiked
                    stories[gIdx].items[sIdx].likeCount = srvCount
                }
            }
        }
    }

    public func deleteStory(storyId: Int) async {
        if let res: ChatMeStoriesResponse = try? await api.postJSON("/stories/\(storyId)/delete", body: [:]),
           res.ok {
            stories = res.stories
            showToast("Story supprimée")
        }
    }

    public func markStoryViewed(storyId: Int, reactionEmoji: String = "", replyText: String = "") async {
        await api.postFireAndForget("/stories/\(storyId)/view", body: [
            "reactionEmoji": reactionEmoji,
            "replyText": replyText
        ])
        await reloadStories()
    }

    // MARK: - 8. Appels Audio & Vidéo (Propulsés par Viple Visio en Coulisse)

    public func reloadCalls() async {
        if let res: ChatMeCallsResponse = try? await api.getJSON("/calls") {
            calls = res.calls
        }
    }

    public func startCall(with peer: ChatMeUser, isVideo: Bool) async {
        do {
            let res: ChatMeStartCallResponse = try await api.postJSON("/calls/start", body: [
                "peerUserId": peer.id,
                "isVideo": isVideo
            ])
            if var call = res.call {
                call.isOutgoing = true
                call.peer = peer
                self.activeCall = call
                self.isActiveCallMinimizedPiP = false
                self.activeCallElapsedSeconds = 0
                self.callKitMutedState = false
                ChatMeHaptics.medium()
                ChatMeCallKitManager.shared.reportOutgoingCall(call)
                ChatMeVisioCallEngine.shared.prepareOutgoingSignaling(for: call)
                startCallStateSyncLoop(for: call.id)
                ChatMeLiveActivityManager.shared.startOrUpdateCallActivity(
                    peerName: peer.displayName,
                    isVideo: isVideo,
                    conversationId: call.conversationId
                )
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    /// Transition unique et idempotente de « Sonnerie en cours… » vers l'appel vocal/vidéo connecté.
    public func promoteActiveCallToConnected() {
        guard var call = activeCall else { return }
        let wasAlreadyConnected = (call.status == "connected")
        call.status = "connected"
        self.activeCall = call

        ChatMeCallTonePlayer.shared.stop()
        if !wasAlreadyConnected {
            ChatMeCallKitManager.shared.markCallConnected(callId: call.id, isOutgoing: call.isOutgoing)
            startCallTimer()
        }
        ChatMeVisioCallEngine.shared.connectIfNeeded(for: call)
    }

    /// Exécuté de manière SYNCHRONE depuis `provider(_:perform: CXAnswerCallAction)` AVANT `action.fulfill()`,
    /// garantissant que le pipeline audio et le relais WebSocket `/ws/visio` sont armés avant `provider(_:didActivate:)`,
    /// y compris lorsque l'utilisateur décroche depuis l'écran verrouillé ou la bannière iOS hors de l'application.
    public func answerIncomingCallSynchronouslyFromCallKit(callId: String) {
        if activeCall?.id != callId, let cached = ChatMeCallKitManager.shared.cachedCallRecord(for: callId) {
            self.activeCall = cached
        }
        guard var call = activeCall, call.id == callId else {
            Task { @MainActor in
                await self.checkAndPresentActiveCall(callId: callId, autoAnswer: true)
            }
            return
        }

        let alreadyConnected = (call.status == "connected")
        ChatMeCallTonePlayer.shared.stop()

        call.status = "connected"
        self.activeCall = call
        ChatMeCallKitManager.shared.updateCachedCallRecord(call)

        if !alreadyConnected {
            startCallTimer()
        }

        ChatMeVisioCallEngine.shared.connectIfNeeded(
            for: call,
            muted: callKitMutedState,
            speakerOn: call.isVideo,
            videoEnabled: call.isVideo,
            frontCamera: true
        )
        startCallStateSyncLoop(for: callId)
        confirmAnswerWithServerInBackground(callId: callId)
    }

    public func answerIncomingCall(fromCallKit: Bool = false) async {
        guard var call = activeCall else { return }
        let callId = call.id
        let alreadyConnected = (call.status == "connected")
        ChatMeCallTonePlayer.shared.stop()

        if !fromCallKit && !alreadyConnected {
            ChatMeCallKitManager.shared.markCallConnected(callId: callId, isOutgoing: call.isOutgoing)
        }

        call.status = "connected"
        self.activeCall = call
        ChatMeCallKitManager.shared.updateCachedCallRecord(call)
        if !alreadyConnected {
            startCallTimer()
        }

        // Démarre immédiatement le moteur audio/WebSocket Viple Visio (y compris écran verrouillé via CallKit)
        ChatMeVisioCallEngine.shared.connectIfNeeded(
            for: call,
            muted: callKitMutedState,
            speakerOn: call.isVideo,
            videoEnabled: call.isVideo,
            frontCamera: true
        )
        startCallStateSyncLoop(for: callId)
        confirmAnswerWithServerInBackground(callId: callId)
    }

    private func confirmAnswerWithServerInBackground(callId: String) {
        // Confirme l'état 'answer' au serveur (et récupère visioRoomCode s'il manquait) protégé par tâche d'arrière-plan iOS
        Task { @MainActor [weak self] in
            guard let self else { return }
            #if canImport(UIKit)
            var bgTask: UIBackgroundTaskIdentifier = .invalid
            bgTask = UIApplication.shared.beginBackgroundTask(withName: "ChatMeAnswerCallConfirm") {
                if bgTask != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTask)
                    bgTask = .invalid
                }
            }
            defer {
                if bgTask != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTask)
                    bgTask = .invalid
                }
            }
            #endif

            if self.activeCall?.id == callId, self.activeCall?.visioRoomCode.isEmpty == true {
                for retryWait in [0 as UInt64, 350_000_000, 750_000_000, 1_300_000_000] {
                    if retryWait > 0 {
                        try? await Task.sleep(nanoseconds: retryWait)
                    }
                    guard self.activeCall?.id == callId, self.activeCall?.visioRoomCode.isEmpty == true else { break }
                    if let res: ChatMeStartCallResponse = try? await self.api.getJSON("/calls/active", queryItems: [
                        URLQueryItem(name: "callId", value: callId)
                    ]), res.ok, var srvCall = res.call, !srvCall.visioRoomCode.isEmpty {
                        srvCall.status = "connected"
                        if srvCall.peer == nil { srvCall.peer = srvCall.caller }
                        self.activeCall = srvCall
                        ChatMeCallKitManager.shared.updateCachedCallRecord(srvCall)
                        ChatMeVisioCallEngine.shared.connectIfNeeded(
                            for: srvCall,
                            muted: self.callKitMutedState,
                            speakerOn: srvCall.isVideo,
                            videoEnabled: srvCall.isVideo,
                            frontCamera: true
                        )
                        break
                    }
                }
            }

            struct CallStateAck: Decodable {
                let ok: Bool
                let status: String?
            }

            let delaysNs: [UInt64] = [0, 450_000_000, 900_000_000, 1_600_000_000]
            for delay in delaysNs {
                if delay > 0 {
                    try? await Task.sleep(nanoseconds: delay)
                }
                guard self.activeCall?.id == callId else { break }
                if let ack: CallStateAck = try? await self.api.postJSON("/calls/\(callId)/state", body: ["action": "answer"]),
                   ack.ok {
                    break
                }
            }
        }
    }

    public func endOrDeclineActiveCall(decline: Bool = false, fromCallKit: Bool = false) async {
        guard let call = activeCall else { return }
        stopCallStateSyncLoop()
        stopCallTimer()
        ChatMeCallTonePlayer.shared.stop()
        ChatMeVisioCallEngine.shared.disconnect()
        ChatMeCallTonePlayer.shared.playEndedTone()
        if !fromCallKit {
            ChatMeCallKitManager.shared.endCall(callId: call.id, remoteEnded: false)
        }
        let action = decline ? "decline" : "end"
        let wasGroupRoom = call.id.hasPrefix("cmgrp-")
        let groupConvId = call.conversationId
        self.activeCall = nil
        self.isActiveCallMinimizedPiP = false
        ChatMeLiveActivityManager.shared.endCallActivities()
        if wasGroupRoom {
            await endGroupCallRoom(conversationId: groupConvId)
        } else {
            await api.postFireAndForget("/calls/\(call.id)/state", body: ["action": action])
            await reloadCalls()
        }
    }

    public func declineCallById(_ callId: String) async {
        ChatMeCallTonePlayer.shared.stop()
        ChatMeCallKitManager.shared.endCall(callId: callId, remoteEnded: false)
        if activeCall?.id == callId {
            stopCallStateSyncLoop()
            stopCallTimer()
            ChatMeVisioCallEngine.shared.disconnect()
            activeCall = nil
            isActiveCallMinimizedPiP = false
        }
        await api.postFireAndForget("/calls/\(callId)/state", body: ["action": "decline"])
        await reloadCalls()
    }

    /// Boucle de synchronisation rapide (toutes les 1,2 s en sonnerie, 4 s en appel) garantissant que l'appelant
    /// ne reste jamais bloqué sur « Sonnerie en cours… » si une trame WebSocket `/ws/chatme` a été manquée.
    public func startCallStateSyncLoop(for callId: String) {
        guard !callId.isEmpty, !callId.hasPrefix("cmgrp-") else { return }
        stopCallStateSyncLoop()
        callStateSyncTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.api.ensureWebSocketConnected()
            while !Task.isCancelled {
                guard let cur = self.activeCall, cur.id == callId else { return }
                let intervalNs: UInt64 = (cur.status == "ringing") ? 1_200_000_000 : 4_000_000_000
                try? await Task.sleep(nanoseconds: intervalNs)
                guard !Task.isCancelled, let latest = self.activeCall, latest.id == callId else { return }

                self.api.ensureWebSocketConnected()
                guard let res: ChatMeStartCallResponse = try? await self.api.getJSON("/calls/active", queryItems: [
                    URLQueryItem(name: "callId", value: callId)
                ]), res.ok else {
                    continue
                }

                guard let srv = res.call else {
                    // L'appel est terminé/refusé/expiré côté serveur
                    if self.activeCall?.id == callId {
                        self.stopCallTimer()
                        ChatMeCallTonePlayer.shared.stop()
                        ChatMeVisioCallEngine.shared.disconnect()
                        ChatMeCallKitManager.shared.endCall(callId: callId, remoteEnded: true)
                        ChatMeLiveActivityManager.shared.endCallActivities()
                        self.activeCall = nil
                        self.isActiveCallMinimizedPiP = false
                        await self.reloadCalls()
                    }
                    return
                }

                if latest.status != "connected" && srv.status == "connected" {
                    self.promoteActiveCallToConnected()
                }
            }
        }
    }

    private func stopCallStateSyncLoop() {
        callStateSyncTask?.cancel()
        callStateSyncTask = nil
    }

    /// Vérifie s'il existe un appel entrant/actif sur le serveur (réveil push, clic notification ou retour au premier plan).
    public func checkAndPresentActiveCall(callId: String? = nil, autoAnswer: Bool = false) async {
        guard let token = api.bearerToken, !token.isEmpty else { return }
        var query: [URLQueryItem] = []
        if let callId, !callId.isEmpty {
            query.append(URLQueryItem(name: "callId", value: callId))
        }
        guard let res: ChatMeStartCallResponse = try? await api.getJSON("/calls/active", queryItems: query), res.ok else {
            return
        }

        guard var serverCall = res.call else {
            if let cur = activeCall, !cur.id.hasPrefix("cmgrp-"), (callId == nil || cur.id == callId) {
                stopCallStateSyncLoop()
                stopCallTimer()
                ChatMeCallTonePlayer.shared.stop()
                ChatMeVisioCallEngine.shared.disconnect()
                ChatMeCallKitManager.shared.endCall(callId: cur.id, remoteEnded: true)
                activeCall = nil
                isActiveCallMinimizedPiP = false
            }
            return
        }

        if serverCall.peer == nil {
            serverCall.peer = serverCall.isOutgoing ? serverCall.callee : serverCall.caller
        }

        if var cur = activeCall, cur.id == serverCall.id {
            var didEnrichRoom = false
            if cur.visioRoomCode.isEmpty && !serverCall.visioRoomCode.isEmpty {
                cur.visioRoomCode = serverCall.visioRoomCode
                cur.visioRelayWsUrl = serverCall.visioRelayWsUrl
                didEnrichRoom = true
            }
            if cur.peer == nil, let p = serverCall.peer {
                cur.peer = p
            }
            self.activeCall = cur
            ChatMeCallKitManager.shared.updateCachedCallRecord(cur)

            if serverCall.status == "connected" {
                promoteActiveCallToConnected()
            } else if cur.status == "connected" && didEnrichRoom {
                ChatMeVisioCallEngine.shared.connectIfNeeded(for: cur)
            }
        } else {
            self.activeCall = serverCall
            ChatMeCallKitManager.shared.updateCachedCallRecord(serverCall)
            self.callKitMutedState = false
            if serverCall.status == "connected" {
                startCallTimer()
                ChatMeVisioCallEngine.shared.connectIfNeeded(for: serverCall)
            } else if serverCall.isOutgoing && serverCall.status == "ringing" {
                ChatMeVisioCallEngine.shared.prepareOutgoingSignaling(for: serverCall)
            } else if !serverCall.isOutgoing && serverCall.status == "ringing" && !autoAnswer {
                ChatMeCallKitManager.shared.reportIncomingCall(serverCall)
            }
            startCallStateSyncLoop(for: serverCall.id)
        }

        if autoAnswer && !serverCall.isOutgoing {
            await answerIncomingCall(fromCallKit: ChatMeCallKitManager.shared.hasCallKitCall(for: serverCall.id))
        }
    }

    private func startCallTimer() {
        stopCallTimer()
        activeCallElapsedSeconds = 0
        callTimerTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, self.activeCall?.status == "connected" else { break }
                self.activeCallElapsedSeconds += 1
            }
        }
    }

    private func stopCallTimer() {
        callTimerTask?.cancel()
        callTimerTask = nil
    }

    // MARK: - 9. Personnalisation Complète du Profil & Livria

    public func searchLivriaBooks(query: String) async -> [ChatMeLivriaBook] {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let res: ChatMeLivriaBooksResponse = try? await api.getJSON("/livria/books", queryItems: [
            URLQueryItem(name: "q", value: clean)
        ]) {
            return res.books
        }
        return []
    }

    public func updateProfile(
        displayName: String? = nil,
        handle: String? = nil,
        aboutBio: String? = nil,
        moodEmoji: String? = nil,
        moodText: String? = nil,
        noteText: String? = nil,
        avatarColor: String? = nil,
        hobbies: String? = nil,
        availability: String? = nil,
        joinReason: String? = nil,
        favoriteMusic: String? = nil,
        favoriteBook: ChatMeLivriaBook? = nil,
        clearFavoriteBook: Bool = false,
        locationSharingEnabled: Bool? = nil,
        readReceiptsEnabled: Bool? = nil,
        onlineVisible: Bool? = nil
    ) async -> Bool {
        var body: [String: Any] = [:]
        if let displayName { body["displayName"] = displayName }
        if let handle { body["handle"] = handle }
        if let aboutBio { body["aboutBio"] = aboutBio }
        if let moodEmoji { body["moodEmoji"] = moodEmoji }
        if let moodText { body["moodText"] = moodText }
        if let noteText { body["noteText"] = noteText }
        if let avatarColor { body["avatarColor"] = avatarColor }
        if let hobbies { body["hobbies"] = hobbies }
        if let availability { body["availability"] = availability }
        if let joinReason { body["joinReason"] = joinReason }
        if let favoriteMusic { body["favoriteMusic"] = favoriteMusic }
        if clearFavoriteBook {
            body["clearFavoriteBook"] = true
        } else if let favoriteBook {
            body["favoriteBook"] = [
                "id": favoriteBook.id,
                "title": favoriteBook.title,
                "author": favoriteBook.author,
                "genre": favoriteBook.genre,
                "coverUrl": favoriteBook.coverUrl,
                "url": favoriteBook.url
            ]
        }
        if let locationSharingEnabled { body["locationSharingEnabled"] = locationSharingEnabled }
        if let readReceiptsEnabled { body["readReceiptsEnabled"] = readReceiptsEnabled }
        if let onlineVisible { body["onlineVisible"] = onlineVisible }

        do {
            let res: ChatMeAuthResponse = try await api.postJSON("/profile/update", body: body)
            if let updated = res.user {
                self.me = updated
                api.persistCrossAppSession(user: updated, vipleToken: api.vipleNativeToken)
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func uploadNewAvatar(imageData: Data) async {
        do {
            let res = try await api.uploadProfileAvatar(imageData: imageData)
            if let updated = res.user {
                self.me = updated
                showToast("Photo de profil mise à jour")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func loadConnectedDevices() async {
        if let res: ChatMeDevicesResponse = try? await api.getJSON("/devices") {
            connectedDevices = res.devices
        }
    }

    public func revokeDevice(_ deviceId: String) async {
        if let res: ChatMeDevicesResponse = try? await api.postJSON("/devices/revoke", body: ["deviceId": deviceId]) {
            connectedDevices = res.devices
        }
    }

    // MARK: - 10. Support Utilisateur & Diffusion d'Actualités `@chatme` (Admin)

    public func loadSupportTickets() async {
        if let res: ChatMeSupportTicketsResponse = try? await api.getJSON("/support/tickets"),
           let list = res.tickets {
            supportTickets = list
        }
    }

    public func createSupportTicket(subject: String, category: String, message: String) async -> Bool {
        do {
            let res: ChatMeSupportTicketsResponse = try await api.postJSON("/support/tickets", body: [
                "subject": subject,
                "category": category,
                "message": message
            ])
            if res.ok {
                if let list = res.tickets {
                    supportTickets = list
                } else {
                    await loadSupportTickets()
                }
                showToast("Votre message a bien été envoyé au support")
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func replySupportTicket(ticketId: Int, message: String) async -> Bool {
        do {
            let res: ChatMeSupportTicketsResponse = try await api.postJSON("/support/tickets/\(ticketId)/reply", body: [
                "message": message
            ])
            if res.ok {
                await loadSupportTickets()
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func requestPrivateRteAccessTicket(
        usageType: String,
        details: String,
        contactEmail: String
    ) async -> (ok: Bool, reference: String, error: String?) {
        struct AddonTicketResp: Decodable {
            let ok: Bool
            let reference: String?
            let message: String?
            let error: String?
        }
        do {
            let res: AddonTicketResp = try await api.postJSON("/addons/privaterte/request-access", body: [
                "usageType": usageType,
                "details": details,
                "contactEmail": contactEmail
            ])
            if res.ok {
                let ref = res.reference ?? ""
                ChatMeHaptics.success()
                showToast(ref.isEmpty ? "Demande envoyée à Assistance Viple" : "Ticket Assistance Viple \(ref) créé")
                return (true, ref, nil)
            }
            return (false, "", res.error ?? "Impossible d'envoyer la demande.")
        } catch {
            return (false, "", error.localizedDescription)
        }
    }

    public func loadNewsArticles() async {
        if let res: ChatMeNewsResponse = try? await api.getJSON("/news"),
           let items = res.articles {
            newsArticles = items
        }
    }

    // MARK: - 11. Fil Social & Actualités (« Fil » : Posts, Photos, Réactions, Commentaires & Actualités)

    public func reloadFeed(filter: String? = nil) async {
        let targetFilter = filter ?? activeFeedFilter
        activeFeedFilter = targetFilter
        if let res: ChatMeFeedResponse = try? await api.getJSON("/feed", queryItems: [
            URLQueryItem(name: "filter", value: targetFilter),
            URLQueryItem(name: "limit", value: "40")
        ]), let items = res.posts {
            feedPosts = items
        }
    }

    public func publishFeedPost(
        body: String,
        imageData: Data? = nil,
        visibility: String = "everyone",
        title: String = "",
        category: String = ""
    ) async -> Bool {
        do {
            var uploadedUrl = ""
            var uploadedMime = ""
            if let imageData, !imageData.isEmpty {
                let up = try await api.uploadMediaMultipart(
                    fileData: imageData,
                    fileName: "feed_\(Int(Date().timeIntervalSince1970)).jpg",
                    mimeType: "image/jpeg"
                )
                uploadedUrl = up.mediaUrl ?? ""
                uploadedMime = "image/jpeg"
            }

            let res: ChatMeFeedResponse = try await api.postJSON("/feed", body: [
                "body": body.trimmingCharacters(in: .whitespacesAndNewlines),
                "mediaUrl": uploadedUrl,
                "mediaMime": uploadedMime,
                "visibility": visibility,
                "title": title.trimmingCharacters(in: .whitespacesAndNewlines),
                "category": category.trimmingCharacters(in: .whitespacesAndNewlines)
            ])
            if res.ok {
                if let created = res.post {
                    feedPosts.removeAll(where: { $0.id == created.id })
                    feedPosts.insert(created, at: 0)
                } else {
                    await reloadFeed(filter: activeFeedFilter)
                }
                ChatMeHaptics.success()
                showToast("Publié dans le Fil")
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func toggleFeedReaction(postId: Int, emoji: String = "❤️") async {
        ChatMeHaptics.light()
        if let res: ChatMeFeedResponse = try? await api.postJSON("/feed/\(postId)/react", body: ["emoji": emoji]),
           let updated = res.post {
            if let idx = feedPosts.firstIndex(where: { $0.id == postId }) {
                feedPosts[idx] = updated
            }
        }
    }

    public func addFeedComment(postId: Int, body: String) async -> Bool {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        do {
            let res: ChatMeFeedResponse = try await api.postJSON("/feed/\(postId)/comments", body: ["body": trimmed])
            if res.ok, let updated = res.post {
                if let idx = feedPosts.firstIndex(where: { $0.id == postId }) {
                    feedPosts[idx] = updated
                }
                ChatMeHaptics.light()
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func deleteFeedPost(postId: Int) async {
        do {
            let res: ChatMeFeedResponse = try await api.postJSON("/feed/\(postId)/delete", body: [:])
            if res.ok {
                feedPosts.removeAll(where: { $0.id == postId })
                showToast("Publication supprimée")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func publishAdminNews(
        title: String,
        summary: String,
        body: String,
        category: String,
        coverUrl: String
    ) async -> Bool {
        do {
            let res: ChatMeNewsResponse = try await api.postJSON("/admin/news", body: [
                "title": title,
                "summary": summary,
                "body": body,
                "category": category,
                "coverUrl": coverUrl
            ])
            if res.ok {
                await loadNewsArticles()
                await refreshBootstrapSilently()
                showToast("Actualité envoyée par Équipe ChatMe (@chatme)")
                return true
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    // MARK: - 12. Mode Admin PIN Cenelis Connect & Bascule sur `Équipe ChatMe` (`@chatme`)

    public func openAdminModePinBrowser() {
        guard isAdmin, !isAdminModeActive, let token = api.bearerToken, !token.isEmpty else { return }
        adminPinPollingTask?.cancel()
        let nonce = "cmadm-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
        pendingAdminPinNonce = nonce

        var comps = URLComponents(string: "https://chatme.viplenetwork.com/api/mobile/v1/admin-mode/pin-start")
        comps?.queryItems = [
            URLQueryItem(name: "token", value: token),
            URLQueryItem(name: "nonce", value: nonce)
        ]
        guard let url = comps?.url else { return }
        adminPinSafariURL = url

        adminPinPollingTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 450_000_000)
                guard !Task.isCancelled, let self else { return }
                guard self.pendingAdminPinNonce == nonce else { return }

                if let st: ChatMeAdminPinStatusResponse = try? await self.api.getJSON("/admin-mode/pin-status", queryItems: [
                    URLQueryItem(name: "nonce", value: nonce)
                ]), st.verified, let proof = st.proof, !proof.isEmpty {
                    await self.completeAdminModeActivation(nonce: nonce, proof: proof)
                    return
                }
            }
        }
    }

    public func handleAdminPinSafariDismissed() async {
        let nonce = pendingAdminPinNonce
        adminPinPollingTask?.cancel()
        adminPinSafariURL = nil
        guard !isAdminModeActive, !isActivatingAdminMode, !nonce.isEmpty else { return }

        if let st: ChatMeAdminPinStatusResponse = try? await api.getJSON("/admin-mode/pin-status", queryItems: [
            URLQueryItem(name: "nonce", value: nonce)
        ]), st.verified, let proof = st.proof, !proof.isEmpty {
            await completeAdminModeActivation(nonce: nonce, proof: proof)
        }
    }

    public func handleIncomingDeepLinkURL(_ url: URL) async {
        guard url.scheme?.lowercased() == "viplechatme",
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let host = (url.host ?? "").lowercased()
        let items = Dictionary(uniqueKeysWithValues: (comps.queryItems ?? []).map { ($0.name, $0.value ?? "") })

        if host == "admin-pin-verified", items["ok"] == "1",
           let nonce = items["nonce"], !nonce.isEmpty,
           let proof = items["proof"], !proof.isEmpty {
            await completeAdminModeActivation(nonce: nonce, proof: proof)
            return
        }

        if host == "join" || host == "invite" {
            let code = items["code"] ?? url.lastPathComponent
            if isAuthenticated, !code.isEmpty {
                _ = await joinGroupByInviteCode(code)
            } else if !code.isEmpty {
                pendingWidgetDeepLinkURL = url
            }
            return
        }

        if host == "open-chat" || host == "chat" || host == "open-conversation" {
            let convId = Int(items["conversationId"] ?? items["id"] ?? "") ?? 0
            let peerId = Int(items["peerId"] ?? items["userId"] ?? "") ?? 0
            guard isAuthenticated else {
                pendingWidgetDeepLinkURL = url
                return
            }

            if convId > 0 {
                requestOpenConversation(convId, forceRefresh: true)
            } else if peerId > 0 {
                if let existing = conversations.first(where: { $0.kind == "direct" && $0.peer?.id == peerId }) {
                    requestOpenConversation(existing.id, forceRefresh: true)
                } else if let opened = await startDirectConversation(with: peerId) {
                    requestOpenConversation(opened.id, forceRefresh: true)
                }
            } else {
                selectedTab = .chats
            }
        }
    }

    public func consumePendingWidgetDeepLinkIfNeeded() async {
        guard isAuthenticated, let url = pendingWidgetDeepLinkURL else { return }
        pendingWidgetDeepLinkURL = nil
        await handleIncomingDeepLinkURL(url)
    }

    // MARK: - 13. Codes OTP (.mrte), Rappels de Messages, Mode Éphémère, Viple Delivery & Widget Contacts Favoris

    public func setOtpRoutingDecision(enabled: Bool) async {
        let targetDecision = enabled ? "enabled" : "disabled"
        self.otpRoutingDecision = targetDecision
        self.showingFirstLaunchOtpPrompt = false

        do {
            let res: ChatMeOtpStatusResponse = try await api.postJSON("/otp-routing/decision", body: [
                "enabled": enabled,
                "decision": targetDecision
            ])
            if res.ok {
                self.otpRoutingDecision = res.otpRoutingDecision ?? targetDecision
                if let mails = res.interceptedMails {
                    self.otpInterceptedMails = mails
                }
                ChatMeHaptics.success()
                showToast(enabled
                    ? "Vos codes OTP arriveront désormais en .mrte chiffré dans ChatMe"
                    : "Vos codes OTP resteront dans Viple Mail")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func reloadInterceptedOtpMails() async {
        if let res: ChatMeOtpStatusResponse = try? await api.getJSON("/otp-routing/status"), res.ok {
            if let dec = res.otpRoutingDecision {
                self.otpRoutingDecision = dec
            }
            if let mails = res.interceptedMails {
                self.otpInterceptedMails = mails
            }
        }
    }

    public func restoreInterceptedOtpMail(interceptId: String) async -> Bool {
        guard !interceptId.isEmpty else { return false }
        do {
            let res: ChatMeOtpStatusResponse = try await api.postJSON("/otp-routing/intercepted/\(interceptId)/restore", body: [:])
            if res.ok {
                if let mails = res.interceptedMails {
                    self.otpInterceptedMails = mails
                }
                if let convs = res.conversations {
                    self.conversations = convs
                } else {
                    await refreshBootstrapSilently()
                }
                ChatMeHaptics.success()
                showToast("Mail restauré dans votre boîte de réception Viple Mail")
                return true
            } else {
                showToast(res.error ?? "Impossible de restaurer ce mail.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return false
    }

    public func createMessageReminder(for message: ChatMeMessage, at remindDate: Date, label: String = "") async -> Bool {
        guard remindDate > Date().addingTimeInterval(5) else {
            showToast("Choisissez une heure future pour ce rappel.")
            return false
        }
        do {
            let res: ChatMeRemindersResponse = try await api.postJSON("/messages/\(message.id)/remind", body: [
                "remindAtUtc": ChatMeDateFormatter.toUTCISOString(remindDate),
                "label": label
            ])
            guard res.ok else {
                showToast(res.error ?? "Impossible d'enregistrer ce rappel.")
                return false
            }
            if let list = res.reminders {
                self.reminders = list
            }
            scheduleLocalReminderBackup(message: message, at: remindDate)
            ChatMeHaptics.success()
            showToast("Rappel programmé pour \(ChatMeDateFormatter.scheduledSummaryText(for: remindDate))")
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func dismissReminder(_ reminderId: Int) async {
        reminders.removeAll { $0.id == reminderId }
        if let res: ChatMeRemindersResponse = try? await api.postJSON("/reminders/\(reminderId)/dismiss", body: [:]),
           let list = res.reminders {
            reminders = list
        }
    }

    public func openReminder(_ reminder: ChatMeMessageReminder) {
        highlightedReminderMessageId = reminder.messageId
        requestOpenConversation(reminder.conversationId, forceRefresh: true)
    }

    private func scheduleLocalReminderBackup(message: ChatMeMessage, at remindDate: Date) {
        #if canImport(UserNotifications)
        let interval = max(6, remindDate.timeIntervalSinceNow)
        let content = UNMutableNotificationContent()
        content.title = "⏰ Rappel · \(message.senderName)"
        content.body = message.body.isEmpty ? "Ouvrez ChatMe pour retrouver ce message." : message.body
        content.sound = .default
        content.userInfo = [
            "conversationId": message.conversationId,
            "messageId": message.id
        ]
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let req = UNNotificationRequest(identifier: "chatme-local-rem-\(message.id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
        #endif
    }

    public func openVipleDeliveryServiceConversation() async -> ChatMeConversation? {
        do {
            let res: ChatMeDeliveryResponse = try await api.postJSON("/delivery/open", body: [:])
            if let subs = res.subscriptions {
                self.deliverySubscriptions = subs
            }
            if let conv = res.conversation {
                upsertConversation(conv)
                return conv
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func reloadDeliverySubscriptions() async {
        if let res: ChatMeDeliveryResponse = try? await api.getJSON("/delivery/subscriptions"),
           res.ok,
           let subs = res.subscriptions {
            self.deliverySubscriptions = subs
        }
    }

    public func followDeliveryParcel(
        trackingNumber: String,
        orderId: Int? = nil,
        accessCode: String = "",
        label: String = ""
    ) async -> ChatMeConversation? {
        var body: [String: Any] = [
            "trackingNumber": trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines),
            "accessCode": accessCode.trimmingCharacters(in: .whitespacesAndNewlines),
            "label": label.trimmingCharacters(in: .whitespacesAndNewlines)
        ]
        if let orderId, orderId > 0 {
            body["orderId"] = orderId
        }
        do {
            let res: ChatMeDeliveryResponse = try await api.postJSON("/delivery/follow", body: body)
            guard res.ok else {
                showToast(res.error ?? "Impossible d'ajouter ce suivi de colis.")
                return nil
            }
            if let subs = res.subscriptions {
                self.deliverySubscriptions = subs
            }
            if let conv = res.conversation {
                upsertConversation(conv)
                ChatMeHaptics.success()
                showToast("Suivi Viple Delivery activé pour ce colis")
                return conv
            }
        } catch {
            showToast(error.localizedDescription)
        }
        return nil
    }

    public func unfollowDeliveryParcel(subId: Int) async {
        deliverySubscriptions.removeAll { $0.id == subId }
        if let res: ChatMeDeliveryResponse = try? await api.deleteJSON("/delivery/subscriptions/\(subId)"),
           let subs = res.subscriptions {
            deliverySubscriptions = subs
        }
    }

    public func syncFavoriteContactsWidget() {
        guard isAuthenticated, !isAdminModeActive else { return }
        guard let sharedDefaults = UserDefaults(suiteName: Self.sharedAppGroupId) else { return }

        var chosenUsers: [ChatMeUser] = contacts.filter { $0.isFavorite && $0.handle != "chatme" }
        var seenIds = Set(chosenUsers.map(\.id))

        // Compléter avec les contacts directs épinglés ou récents si l'utilisateur a moins de 8 favoris étoilés
        for conv in conversations where !conv.isArchived && conv.kind == "direct" {
            if chosenUsers.count >= 8 { break }
            if let p = conv.peer, p.id != me.id, p.handle != "chatme", !seenIds.contains(p.id) {
                seenIds.insert(p.id)
                chosenUsers.append(p)
            }
        }
        for c in contacts where c.id != me.id && c.handle != "chatme" && !seenIds.contains(c.id) {
            if chosenUsers.count >= 8 { break }
            seenIds.insert(c.id)
            chosenUsers.append(c)
        }

        let items: [ChatMeWidgetFavoriteItem] = chosenUsers.prefix(8).map { user in
            let directConv = conversations.first(where: { $0.kind == "direct" && $0.peer?.id == user.id })
            let short = !user.nickname.isEmpty
                ? user.nickname
                : (!user.firstName.isEmpty ? user.firstName : (user.displayName.components(separatedBy: " ").first ?? user.displayName))
            let parts = user.displayName.split(separator: " ")
            let initials: String = {
                if parts.count >= 2 {
                    return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
                }
                return String(user.displayName.prefix(2)).uppercased()
            }()
            return ChatMeWidgetFavoriteItem(
                userId: user.id,
                conversationId: directConv?.id ?? 0,
                displayName: user.displayName,
                shortName: short,
                handle: user.handle,
                avatarColor: user.avatarColor.isEmpty ? "#1A66FF" : user.avatarColor,
                initials: initials.isEmpty ? "VP" : initials,
                isFavorite: user.isFavorite,
                isOnline: user.isOnline,
                unreadCount: directConv?.unreadCount ?? 0
            )
        }

        if let encoded = try? JSONEncoder().encode(items) {
            sharedDefaults.set(encoded, forKey: Self.widgetFavoritesStorageKey)
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        }
    }

    private func clearWidgetFavoritesCache() {
        if let sharedDefaults = UserDefaults(suiteName: Self.sharedAppGroupId) {
            sharedDefaults.removeObject(forKey: Self.widgetFavoritesStorageKey)
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        }
    }

    private func completeAdminModeActivation(nonce: String, proof: String) async {
        guard !isAdminModeActive, !isActivatingAdminMode else { return }
        isActivatingAdminMode = true
        defer { isActivatingAdminMode = false }

        adminPinPollingTask?.cancel()
        pendingAdminPinNonce = ""
        let hadOpenSheet = (adminPinSafariURL != nil)
        adminPinSafariURL = nil
        if hadOpenSheet {
            try? await Task.sleep(nanoseconds: 320_000_000)
        }

        do {
            let personalToken = api.bearerToken ?? ""
            let res: ChatMeAdminActivateResponse = try await api.postJSON("/admin-mode/activate", body: [
                "nonce": nonce,
                "proof": proof
            ])
            guard res.ok, let adminToken = res.adminToken, !adminToken.isEmpty else {
                showToast(res.error ?? "Impossible d'activer le Mode Admin.")
                return
            }

            if !personalToken.isEmpty {
                UserDefaults.standard.set(personalToken, forKey: Self.savedPersonalTokenBeforeAdminKey)
            }

            api.disconnectWebSocket()
            api.bearerToken = adminToken
            messagesByConversation = [:]
            activeOpenConversationId = nil

            if let boot = res.bootstrap, let meUser = boot.me {
                applyBootstrap(boot, meUser: meUser)
            } else {
                await refreshBootstrap()
            }
            self.isAdminModeActive = true
            api.connectWebSocket()
            await loadAdminConsoleOverview()
            ChatMeHaptics.success()
            showToast("Mode Admin actif · Connecté à Équipe ChatMe (@chatme)")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func deactivateAdminMode() async {
        guard isAdminModeActive else { return }
        await api.postFireAndForget("/admin-mode/deactivate", body: [:])

        let restoredToken = UserDefaults.standard.string(forKey: Self.savedPersonalTokenBeforeAdminKey) ?? ""
        UserDefaults.standard.removeObject(forKey: Self.savedPersonalTokenBeforeAdminKey)

        api.disconnectWebSocket()
        messagesByConversation = [:]
        activeOpenConversationId = nil
        isAdminModeActive = false
        adminActorEmail = ""
        adminReports = []
        adminLogs = []
        adminSupportTickets = []

        if !restoredToken.isEmpty {
            api.bearerToken = restoredToken
            await refreshBootstrap()
            api.connectWebSocket()
            ChatMeHaptics.medium()
            showToast("Retour sur votre compte personnel (\(me.displayName))")
        } else {
            await signOut()
        }
    }

    public func loadAdminConsoleOverview() async {
        guard isAdminModeActive else { return }
        if let res: ChatMeAdminOverviewResponse = try? await api.getJSON("/admin/overview"), res.ok {
            adminReports = res.reports ?? []
            adminLogs = res.logs ?? []
            adminSupportTickets = res.tickets ?? []
            if let arts = res.articles {
                newsArticles = arts
            }
        }
    }

    public func resolveAdminReport(reportId: Int, status: String, deleteMessage: Bool = false) async {
        guard isAdminModeActive else { return }
        if let res: ChatMeAdminOverviewResponse = try? await api.postJSON("/admin/reports/\(reportId)/resolve", body: [
            "status": status,
            "deleteMessage": deleteMessage
        ]), res.ok {
            adminReports = res.reports ?? []
            adminLogs = res.logs ?? []
            ChatMeHaptics.success()
            showToast(status == "dismissed" ? "Signalement classé sans suite" : "Signalement traité")
        }
    }

    public func replyAdminSupportTicket(ticketId: Int, body: String) async -> Bool {
        guard isAdminModeActive else { return false }
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        struct ReplyResp: Decodable {
            let ok: Bool
            let overview: ChatMeAdminOverviewResponse?
        }
        if let res: ReplyResp = try? await api.postJSON("/admin/support/tickets/\(ticketId)/reply", body: ["body": trimmed]),
           res.ok {
            if let ov = res.overview {
                adminSupportTickets = ov.tickets ?? []
                adminLogs = ov.logs ?? []
            } else {
                await loadAdminConsoleOverview()
            }
            ChatMeHaptics.success()
            showToast("Réponse envoyée par Équipe ChatMe")
            return true
        }
        return false
    }

    public func showToast(_ text: String) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            toastBannerMessage = text
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if self?.toastBannerMessage == text {
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.toastBannerMessage = nil
                }
            }
        }
    }
}
