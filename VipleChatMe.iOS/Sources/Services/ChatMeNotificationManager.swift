import Foundation
import UserNotifications
import Combine
#if canImport(PushKit)
@preconcurrency import PushKit
#endif
#if canImport(UIKit)
import UIKit
import BackgroundTasks
#endif

// MARK: - Notifications Push APNs & Synchronisation Arrière-Plan (`ChatMeNotificationManager.swift` • Swift 6)

#if canImport(UIKit)
private final class ChatMeBGRefreshBox: @unchecked Sendable {
    private let lock = NSLock()
    private var didComplete = false
    private let task: BGAppRefreshTask

    init(_ task: BGAppRefreshTask) {
        self.task = task
    }

    func completeOnce(success: Bool) {
        lock.lock()
        guard !didComplete else {
            lock.unlock()
            return
        }
        didComplete = true
        lock.unlock()
        task.setTaskCompleted(success: success)
    }
}

private final class ChatMeBGRegistrationGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var registered = false

    func tryMarkRegistered() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if registered { return false }
        registered = true
        return true
    }
}

public enum ChatMeBackgroundScheduler {
    public static let refreshTaskId = "com.viplenetwork.chatme.bgrefresh"
    private static let regGuard = ChatMeBGRegistrationGuard()

    nonisolated public static func registerBackgroundRefresh() {
        guard regGuard.tryMarkRegistered() else { return }
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskId, using: nil) { rawTask in
            guard let appRefresh = rawTask as? BGAppRefreshTask else {
                rawTask.setTaskCompleted(success: false)
                return
            }
            let boxed = ChatMeBGRefreshBox(appRefresh)
            scheduleNextRefresh()

            let workTask = Task { @MainActor in
                guard !Task.isCancelled else {
                    boxed.completeOnce(success: false)
                    return
                }
                await ChatMeNotificationManager.shared.syncMissedNotificationsInBackground()
                boxed.completeOnce(success: !Task.isCancelled)
            }
            appRefresh.expirationHandler = {
                workTask.cancel()
                boxed.completeOnce(success: false)
            }
        }
    }

    nonisolated public static func scheduleNextRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: refreshTaskId)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 12 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }
}
#endif

private final class ChatMeNotifDedupState: @unchecked Sendable {
    private let lock = NSLock()
    private var notifiedMessageIds: [Int] = []
    private var notifiedMessageSet: Set<Int> = []
    private var activeVisibleConversationId: Int? = nil

    init() {
        if let saved = UserDefaults.standard.array(forKey: "viple.chatme.notif.seenMessageIds.v1") as? [Int] {
            self.notifiedMessageIds = Array(saved.suffix(300))
            self.notifiedMessageSet = Set(self.notifiedMessageIds)
        }
    }

    func setActiveConversation(_ convId: Int?) {
        lock.lock()
        activeVisibleConversationId = convId
        lock.unlock()
    }

    func getActiveConversation() -> Int? {
        lock.lock()
        defer { lock.unlock() }
        return activeVisibleConversationId
    }

    /// Retourne `true` uniquement la première fois qu'un `messageId` est présenté en notification.
    func tryMarkMessagePresented(_ messageId: Int) -> Bool {
        guard messageId > 0 else { return true }
        lock.lock()
        defer { lock.unlock() }
        if notifiedMessageSet.contains(messageId) {
            return false
        }
        notifiedMessageSet.insert(messageId)
        notifiedMessageIds.append(messageId)
        if notifiedMessageIds.count > 300 {
            let removed = notifiedMessageIds.removeFirst()
            notifiedMessageSet.remove(removed)
        }
        UserDefaults.standard.set(notifiedMessageIds, forKey: "viple.chatme.notif.seenMessageIds.v1")
        return true
    }

    func hasAlreadyPresented(_ messageId: Int) -> Bool {
        guard messageId > 0 else { return false }
        lock.lock()
        defer { lock.unlock() }
        return notifiedMessageSet.contains(messageId)
    }
}

@MainActor
public final class ChatMeNotificationManager: NSObject, ObservableObject {
    public static let shared = ChatMeNotificationManager()

    @Published public private(set) var authorizationGranted: Bool = false
    @Published public private(set) var apnsHexToken: String = ""
    @Published public private(set) var voipHexToken: String = ""
    @Published public var pendingConversationDeepLinkId: Int? = nil
    @Published public var pendingConversationDeepLinkNonce: Int = 0
    @Published public var pendingIncomingCallId: String? = nil
    @Published public var pendingIncomingCallAutoAnswer: Bool = false
    @Published public var pendingIncomingCallNonce: Int = 0

    public static let callCategoryIdentifier = "CHATME_CALL"
    public static let acceptCallActionIdentifier = "ACCEPT_CALL"
    public static let declineCallActionIdentifier = "DECLINE_CALL"

    private static let lastSeenNotifIdKey = "viple.chatme.notif.lastMessageId.v1"
    private static let savedApnsHexKey = "viple.chatme.notif.apnsHexToken.v1"
    private static let savedVoipHexKey = "viple.chatme.notif.voipHexToken.v1"
    nonisolated fileprivate static let dedup = ChatMeNotifDedupState()
    #if canImport(PushKit)
    private var voipRegistry: PKPushRegistry? = nil
    #endif

    public override init() {
        self.apnsHexToken = UserDefaults.standard.string(forKey: Self.savedApnsHexKey) ?? ""
        self.voipHexToken = UserDefaults.standard.string(forKey: Self.savedVoipHexKey) ?? ""
        super.init()
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let acceptAction = UNNotificationAction(
            identifier: Self.acceptCallActionIdentifier,
            title: "Décrocher",
            options: [.foreground]
        )
        let declineAction = UNNotificationAction(
            identifier: Self.declineCallActionIdentifier,
            title: "Refuser",
            options: [.destructive]
        )
        let callCategory = UNNotificationCategory(
            identifier: Self.callCategoryIdentifier,
            actions: [acceptAction, declineAction],
            intentIdentifiers: [],
            options: [.customDismissAction]
        )
        center.setNotificationCategories([callCategory])
        configureVoipPushRegistryIfNeeded()
    }

    public func configureVoipPushRegistryIfNeeded() {
        #if canImport(PushKit)
        guard voipRegistry == nil else { return }
        let registry = PKPushRegistry(queue: .main)
        registry.delegate = self
        registry.desiredPushTypes = [.voIP]
        self.voipRegistry = registry
        if let existingData = registry.pushToken(for: .voIP) {
            didReceiveVoipPushToken(existingData)
        }
        #endif
    }

    public func setActiveVisibleConversation(_ conversationId: Int?) {
        Self.dedup.setActiveConversation(conversationId)
    }

    public func requestPermissionsAndRegisterAPNs() async {
        configureVoipPushRegistryIfNeeded()
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        self.authorizationGranted = granted
        #if canImport(UIKit)
        if granted {
            UIApplication.shared.registerForRemoteNotifications()
        }
        #endif
        await syncPushAndVoipTokensToServer()
    }

    public func didReceiveAPNsDeviceToken(_ tokenData: Data) {
        let hex = tokenData.map { String(format: "%02x", $0) }.joined()
        self.apnsHexToken = hex
        UserDefaults.standard.set(hex, forKey: Self.savedApnsHexKey)
        Task { @MainActor in
            await self.syncPushAndVoipTokensToServer()
        }
    }

    public func didReceiveVoipPushToken(_ tokenData: Data) {
        let hex = tokenData.map { String(format: "%02x", $0) }.joined()
        guard !hex.isEmpty else { return }
        self.voipHexToken = hex
        UserDefaults.standard.set(hex, forKey: Self.savedVoipHexKey)
        Task { @MainActor in
            await self.syncPushAndVoipTokensToServer()
        }
    }

    public func syncPushAndVoipTokensToServer() async {
        guard let bearer = ChatMeAPIClient.shared.bearerToken, !bearer.isEmpty else { return }
        guard !apnsHexToken.isEmpty || !voipHexToken.isEmpty else { return }
        var body: [String: Any] = [
            "deviceId": ChatMeDeviceIdentity.resolvedDeviceId()
        ]
        if !apnsHexToken.isEmpty {
            body["pushToken"] = apnsHexToken
        }
        if !voipHexToken.isEmpty {
            body["voipToken"] = voipHexToken
        }
        await ChatMeAPIClient.shared.postFireAndForget("/devices/push-token", body: body)
    }

    public func syncMissedNotificationsInBackground() async {
        guard let token = ChatMeAPIClient.shared.bearerToken, !token.isEmpty else { return }
        let sinceId = UserDefaults.standard.integer(forKey: Self.lastSeenNotifIdKey)

        struct PendingItem: Decodable {
            let messageId: Int
            let conversationId: Int
            let senderName: String
            let preview: String
        }
        struct SyncResp: Decodable {
            let ok: Bool
            let notifications: [PendingItem]
        }

        if let res: SyncResp = try? await ChatMeAPIClient.shared.getJSON("/notifications/sync", queryItems: [
            URLQueryItem(name: "sinceId", value: "\(sinceId)")
        ]), res.ok, !res.notifications.isEmpty {
            var maxId = sinceId
            let hasRemoteAPNs = !apnsHexToken.isEmpty
            for item in res.notifications.reversed() {
                if item.messageId > maxId { maxId = item.messageId }
                // Lorsque le push distant APNs est actif sur l'iPhone, APNs a déjà délivré la notification :
                // ne jamais replanifier une notification locale en doublon.
                if !hasRemoteAPNs && sinceId > 0 {
                    postLocalIncomingMessageBanner(
                        messageId: item.messageId,
                        senderName: item.senderName,
                        preview: item.preview,
                        conversationId: item.conversationId
                    )
                }
            }
            UserDefaults.standard.set(maxId, forKey: Self.lastSeenNotifIdKey)
        }
    }

    public func noteLatestMessageId(_ messageId: Int) {
        guard messageId > 0 else { return }
        let cur = UserDefaults.standard.integer(forKey: Self.lastSeenNotifIdKey)
        if messageId > cur {
            UserDefaults.standard.set(messageId, forKey: Self.lastSeenNotifIdKey)
        }
    }

    public func postLocalIncomingMessageBanner(
        messageId: Int? = nil,
        senderName: String,
        preview: String,
        conversationId: Int
    ) {
        guard authorizationGranted else { return }
        // Si APNs est actif sur l'appareil, la notification système provient uniquement d'APNs (évite tout doublon).
        guard apnsHexToken.isEmpty else { return }
        if let mid = messageId, Self.dedup.hasAlreadyPresented(mid) {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = senderName
        content.body = preview
        content.sound = .default
        content.threadIdentifier = "chatme-conv-\(conversationId)"
        var info: [String: Any] = ["conversationId": conversationId]
        if let mid = messageId {
            info["messageId"] = mid
        }
        content.userInfo = info

        let reqId = messageId.map { "chatme-msg-\($0)" } ?? "chatme-conv-\(conversationId)"
        let req = UNNotificationRequest(
            identifier: reqId,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(req)
    }

    public func clearDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        #if canImport(UIKit)
        UNUserNotificationCenter.current().setBadgeCount(0)
        #endif
    }
}

extension ChatMeNotificationManager: UNUserNotificationCenterDelegate {
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        let info = notification.request.content.userInfo
        let callId = info["callId"] as? String
        let convId = (info["conversationId"] as? Int) ?? (info["conversationId"] as? String).flatMap(Int.init)
        let msgId = (info["messageId"] as? Int) ?? (info["messageId"] as? String).flatMap(Int.init)

        // Si c'est un appel entrant pendant que l'app est ouverte : déclencher CallKit + écran d'appel natif
        // au lieu d'une simple bannière passive.
        if let callId, !callId.isEmpty {
            Task { @MainActor in
                await ChatMeViewModel.shared.checkAndPresentActiveCall(callId: callId, autoAnswer: false)
            }
            completionHandler([])
            return
        }

        // Si l'utilisateur a déjà cette conversation ouverte sous les yeux, ne pas afficher de bannière redondante
        // mais déclencher immédiatement un rafraîchissement de la conversation ouverte.
        if let convId, Self.dedup.getActiveConversation() == convId {
            if let msgId { _ = Self.dedup.tryMarkMessagePresented(msgId) }
            Task { @MainActor in
                if let msgId { ChatMeNotificationManager.shared.noteLatestMessageId(msgId) }
                await ChatMeViewModel.shared.pollOpenConversationMessages(for: convId)
            }
            completionHandler([])
            return
        }

        // Déduplication stricte par messageId : garantit au maximum 1 seule notification par message.
        if let msgId, !Self.dedup.tryMarkMessagePresented(msgId) {
            completionHandler([])
            return
        }

        completionHandler([.banner, .sound, .list])
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let info = response.notification.request.content.userInfo
        let actionId = response.actionIdentifier
        let callId = info["callId"] as? String
        let convId = (info["conversationId"] as? Int) ?? (info["conversationId"] as? String).flatMap(Int.init)
        let msgId = (info["messageId"] as? Int) ?? (info["messageId"] as? String).flatMap(Int.init)

        if let callId, !callId.isEmpty {
            Task { @MainActor in
                if actionId == ChatMeNotificationManager.declineCallActionIdentifier {
                    await ChatMeViewModel.shared.declineCallById(callId)
                    return
                }
                let autoAnswer = (actionId == ChatMeNotificationManager.acceptCallActionIdentifier)
                ChatMeNotificationManager.shared.pendingIncomingCallId = callId
                ChatMeNotificationManager.shared.pendingIncomingCallAutoAnswer = autoAnswer
                ChatMeNotificationManager.shared.pendingIncomingCallNonce &+= 1
                if ChatMeViewModel.shared.isAuthenticated {
                    await ChatMeViewModel.shared.checkAndPresentActiveCall(callId: callId, autoAnswer: autoAnswer)
                    ChatMeNotificationManager.shared.pendingIncomingCallId = nil
                }
            }
            completionHandler()
            return
        }

        if let convId {
            Task { @MainActor in
                if let msgId { ChatMeNotificationManager.shared.noteLatestMessageId(msgId) }
                ChatMeNotificationManager.shared.pendingConversationDeepLinkId = convId
                ChatMeNotificationManager.shared.pendingConversationDeepLinkNonce &+= 1
                if ChatMeViewModel.shared.isAuthenticated {
                    ChatMeViewModel.shared.requestOpenConversation(convId, forceRefresh: true)
                    ChatMeNotificationManager.shared.pendingConversationDeepLinkId = nil
                }
            }
        }
        completionHandler()
    }
}

#if canImport(PushKit)
private final class UncheckedVoipCompletionBox: @unchecked Sendable {
    let invoke: () -> Void
    init(_ invoke: @escaping () -> Void) {
        self.invoke = invoke
    }
}

extension ChatMeNotificationManager: PKPushRegistryDelegate {
    nonisolated public func pushRegistry(
        _ registry: PKPushRegistry,
        didUpdate pushCredentials: PKPushCredentials,
        for type: PKPushType
    ) {
        guard type == .voIP else { return }
        let data = pushCredentials.token
        Task { @MainActor in
            ChatMeNotificationManager.shared.didReceiveVoipPushToken(data)
        }
    }

    nonisolated public func pushRegistry(
        _ registry: PKPushRegistry,
        didInvalidatePushTokenFor type: PKPushType
    ) {}

    nonisolated public func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion: @escaping () -> Void
    ) {
        guard type == .voIP else {
            completion()
            return
        }
        let dict = payload.dictionaryPayload
        let box = UncheckedVoipCompletionBox(completion)
        let sendableCompletion: @Sendable () -> Void = {
            if Thread.isMainThread {
                box.invoke()
            } else {
                DispatchQueue.main.async {
                    box.invoke()
                }
            }
        }
        if Thread.isMainThread {
            MainActor.assumeIsolated {
                ChatMeCallKitManager.shared.reportIncomingVoipPush(payload: dict, completion: sendableCompletion)
            }
        } else {
            DispatchQueue.main.sync {
                MainActor.assumeIsolated {
                    ChatMeCallKitManager.shared.reportIncomingVoipPush(payload: dict, completion: sendableCompletion)
                }
            }
        }
    }
}
#endif
