import Foundation
import UserNotifications
import Combine
#if canImport(UIKit)
import UIKit
import BackgroundTasks
#endif

// MARK: - Notifications Push APNs & BGAppRefreshTask Strict Swift 6 (`ChatMeNotificationManager.swift`)

#if canImport(UIKit)
private final class ChatMeBGRefreshBox: @unchecked Sendable {
    let task: BGAppRefreshTask
    init(_ task: BGAppRefreshTask) { self.task = task }
}

public enum ChatMeBackgroundScheduler {
    public static let refreshTaskId = "com.viplenetwork.chatme.bgrefresh"

    nonisolated public static func registerBackgroundRefresh() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskId, using: nil) { rawTask in
            guard let appRefresh = rawTask as? BGAppRefreshTask else {
                rawTask.setTaskCompleted(success: false)
                return
            }
            let boxed = ChatMeBGRefreshBox(appRefresh)
            scheduleNextRefresh()

            let workTask = Task { @MainActor in
                await ChatMeViewModel.shared.refreshBootstrapSilently()
                boxed.task.setTaskCompleted(success: true)
            }
            boxed.task.expirationHandler = {
                workTask.cancel()
                boxed.task.setTaskCompleted(success: false)
            }
        }
    }

    nonisolated public static func scheduleNextRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: refreshTaskId)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(req)
    }
}
#endif

@MainActor
public final class ChatMeNotificationManager: NSObject, ObservableObject {
    public static let shared = ChatMeNotificationManager()

    @Published public private(set) var authorizationGranted: Bool = false
    @Published public private(set) var apnsHexToken: String = ""
    @Published public var pendingConversationDeepLinkId: Int? = nil

    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func requestPermissionsAndRegisterAPNs() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        self.authorizationGranted = granted
        #if canImport(UIKit)
        if granted {
            UIApplication.shared.registerForRemoteNotifications()
        }
        #endif
    }

    public func didReceiveAPNsDeviceToken(_ tokenData: Data) {
        let hex = tokenData.map { String(format: "%02x", $0) }.joined()
        self.apnsHexToken = hex
        Task { @MainActor in
            await ChatMeAPIClient.shared.postFireAndForget("/devices/push-token", body: [
                "deviceId": ChatMeDeviceIdentity.resolvedDeviceId(),
                "pushToken": hex
            ])
        }
    }

    public func postLocalIncomingMessageBanner(senderName: String, preview: String, conversationId: Int) {
        guard authorizationGranted else { return }
        let content = UNMutableNotificationContent()
        content.title = senderName
        content.body = preview
        content.sound = .default
        content.userInfo = ["conversationId": conversationId]

        let req = UNNotificationRequest(
            identifier: "chatme.msg.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(req)
    }

    public func clearDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}

extension ChatMeNotificationManager: UNUserNotificationCenterDelegate {
    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let convId = response.notification.request.content.userInfo["conversationId"] as? Int
        if let convId {
            Task { @MainActor in
                ChatMeNotificationManager.shared.pendingConversationDeepLinkId = convId
            }
        }
        completionHandler()
    }
}
