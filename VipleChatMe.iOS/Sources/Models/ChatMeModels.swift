import Foundation

// MARK: - Modèles Codable & Sendable « Viple ChatMe » (`ChatMeModels.swift` • Swift 6)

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
    public var lastSeenUtc: String
    public var isFavorite: Bool
    public var nickname: String
    public var relationshipStatus: String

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
        aboutBio: String = "Disponible sur Viple ChatMe",
        moodEmoji: String = "⚡",
        moodText: String = "En ligne",
        noteText: String = "",
        noteUpdatedUtc: String = "",
        readReceiptsEnabled: Bool = true,
        onlineVisible: Bool = true,
        isVerified: Bool = false,
        isOnline: Bool = false,
        lastSeenUtc: String = "",
        isFavorite: Bool = false,
        nickname: String = "",
        relationshipStatus: String = "none"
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
        self.lastSeenUtc = lastSeenUtc
        self.isFavorite = isFavorite
        self.nickname = nickname
        self.relationshipStatus = relationshipStatus
    }

    enum CodingKeys: String, CodingKey {
        case id, cid, email, vipleMail, handle, displayName, firstName, lastName
        case avatarUrl, avatarColor, aboutBio, moodEmoji, moodText, noteText, noteUpdatedUtc
        case readReceiptsEnabled, onlineVisible, isVerified, isOnline, lastSeenUtc
        case isFavorite, nickname, relationshipStatus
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
        lastSeenUtc = try c.decodeIfPresent(String.self, forKey: .lastSeenUtc) ?? ""
        isFavorite = try c.decodeIfPresent(Bool.self, forKey: .isFavorite) ?? false
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        relationshipStatus = try c.decodeIfPresent(String.self, forKey: .relationshipStatus) ?? "none"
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
        sourceApp: String = "Viple Live ID",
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
        sourceApp = try c.decodeIfPresent(String.self, forKey: .sourceApp) ?? "Viple Live ID"
        vipleToken = try c.decodeIfPresent(String.self, forKey: .vipleToken) ?? ""
    }
}

public struct ChatMeTypingIndicator: Codable, Hashable, Sendable {
    public var userId: Int
    public var kind: String // "typing" | "voice"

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
    public var kind: String // "direct" | "group"
    public var title: String
    public var description: String
    public var avatarUrl: String
    public var avatarColor: String
    public var themeId: String
    public var disappearingSeconds: Int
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
    public var unreadCount: Int
    public var isOnline: Bool
    public var peer: ChatMeUser?
    public var members: [ChatMeUser]
    public var typingUsers: [ChatMeTypingIndicator]

    public var isGroup: Bool { kind == "group" }

    enum CodingKeys: String, CodingKey {
        case id, kind, title, description, avatarUrl, avatarColor, themeId
        case disappearingSeconds, pinnedMessageId, pinnedMessage, createdById
        case lastMessageAtUtc, lastMessagePreview, lastSenderId
        case myRole, isPinned, isMuted, isArchived, unreadCount, isOnline
        case peer, members, typingUsers
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(Int.self, forKey: .id) ?? 0
        kind = try c.decodeIfPresent(String.self, forKey: .kind) ?? "direct"
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Discussion"
        description = try c.decodeIfPresent(String.self, forKey: .description) ?? ""
        avatarUrl = try c.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        avatarColor = try c.decodeIfPresent(String.self, forKey: .avatarColor) ?? "#1A66FF"
        themeId = try c.decodeIfPresent(String.self, forKey: .themeId) ?? "viple_cobalt"
        disappearingSeconds = try c.decodeIfPresent(Int.self, forKey: .disappearingSeconds) ?? 0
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
        unreadCount = try c.decodeIfPresent(Int.self, forKey: .unreadCount) ?? 0
        isOnline = try c.decodeIfPresent(Bool.self, forKey: .isOnline) ?? false
        peer = try c.decodeIfPresent(ChatMeUser.self, forKey: .peer)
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
    public var latitude: Double?
    public var longitude: Double?
    public var locationLabel: String
    public var poll: ChatMePollData?
    public var sharedContact: ChatMeSharedContact?
    public var replyTo: ChatMeReplyQuote?
    public var forwardedFromName: String
    public var editedAtUtc: String
    public var deletedForEveryone: Bool
    public var isStarred: Bool
    public var receiptState: String // "sent" | "delivered" | "read" | "received"
    public var reactions: [ChatMeReactionSummary]
    public var createdAtUtc: String

    enum CodingKeys: String, CodingKey {
        case id, conversationId, senderId, senderName, senderHandle, senderAvatarUrl, senderAvatarColor
        case clientMsgId, kind, body, mediaUrl, mediaName, mediaMime, mediaSize
        case durationSeconds, waveform, latitude, longitude, locationLabel
        case poll, sharedContact, replyTo, forwardedFromName, editedAtUtc
        case deletedForEveryone, isStarred, receiptState, reactions, createdAtUtc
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
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
        locationLabel = try c.decodeIfPresent(String.self, forKey: .locationLabel) ?? ""
        poll = try c.decodeIfPresent(ChatMePollData.self, forKey: .poll)
        sharedContact = try c.decodeIfPresent(ChatMeSharedContact.self, forKey: .sharedContact)
        replyTo = try c.decodeIfPresent(ChatMeReplyQuote.self, forKey: .replyTo)
        forwardedFromName = try c.decodeIfPresent(String.self, forKey: .forwardedFromName) ?? ""
        editedAtUtc = try c.decodeIfPresent(String.self, forKey: .editedAtUtc) ?? ""
        deletedForEveryone = try c.decodeIfPresent(Bool.self, forKey: .deletedForEveryone) ?? false
        isStarred = try c.decodeIfPresent(Bool.self, forKey: .isStarred) ?? false
        receiptState = try c.decodeIfPresent(String.self, forKey: .receiptState) ?? "delivered"
        reactions = try c.decodeIfPresent([ChatMeReactionSummary].self, forKey: .reactions) ?? []
        createdAtUtc = try c.decodeIfPresent(String.self, forKey: .createdAtUtc) ?? ""
    }
}

public struct ChatMeStoryItem: Codable, Identifiable, Hashable, Sendable {
    public var id: Int
    public var authorId: Int
    public var kind: String // "text" | "image"
    public var caption: String
    public var backgroundGradient: String
    public var mediaUrl: String
    public var createdAtUtc: String
    public var expiresAtUtc: String
    public var viewedByMe: Bool
    public var myReaction: String
    public var viewCount: Int
}

public struct ChatMeStoryGroup: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { author.id }
    public var author: ChatMeUser
    public var hasUnseen: Bool
    public var items: [ChatMeStoryItem]
}

public struct ChatMeCallRecord: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var conversationId: Int
    public var peer: ChatMeUser?
    public var caller: ChatMeUser?
    public var callee: ChatMeUser?
    public var isOutgoing: Bool
    public var isVideo: Bool
    public var status: String // "ringing" | "connected" | "ended" | "declined" | "missed"
    public var startedAtUtc: String
    public var durationSeconds: Int

    enum CodingKeys: String, CodingKey {
        case id, conversationId, peer, caller, callee, isOutgoing, isVideo, status, startedAtUtc, durationSeconds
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

// MARK: - Enveloppes Réponses API

public struct ChatMeAuthResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var needsOnboarding: Bool?
    public var token: String?
    public var vipleToken: String?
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

public struct ChatMeBootstrapResponse: Codable, Sendable {
    public var ok: Bool
    public var me: ChatMeUser?
    public var conversations: [ChatMeConversation]
    public var contacts: [ChatMeUser]
    public var incomingRequests: [ChatMeUser]
    public var outgoingRequests: [ChatMeUser]
    public var stories: [ChatMeStoryGroup]
    public var calls: [ChatMeCallRecord]
    public var starredMessageIds: [Int]
    public var themes: [ChatMeThemePreset]
    public var serverTimeUtc: String?
}

public struct ChatMeMessagesResponse: Codable, Sendable {
    public var ok: Bool
    public var messages: [ChatMeMessage]
}

public struct ChatMeSingleMessageResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var mediaUrl: String?
    public var message: ChatMeMessage?
}

public struct ChatMeConversationEnvelope: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var conversation: ChatMeConversation?
}

public struct ChatMeUsersSearchResponse: Codable, Sendable {
    public var ok: Bool
    public var users: [ChatMeUser]
}

public struct ChatMeContactsResponse: Codable, Sendable {
    public var ok: Bool
    public var error: String?
    public var contacts: [ChatMeUser]
    public var incomingRequests: [ChatMeUser]
    public var outgoingRequests: [ChatMeUser]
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
