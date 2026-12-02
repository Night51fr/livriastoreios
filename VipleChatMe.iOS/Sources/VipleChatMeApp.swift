import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Point d'Entrée Natif « Viple ChatMe » (`VipleChatMeApp.swift` • Swift 6 / iOS 18)

#if canImport(UIKit)
public final class VipleChatMeAppDelegate: NSObject, UIApplicationDelegate {
    public func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        ChatMeBackgroundScheduler.registerBackgroundRefresh()
        ChatMeBackgroundScheduler.scheduleNextRefresh()
        return true
    }

    public func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        ChatMeNotificationManager.shared.didReceiveAPNsDeviceToken(deviceToken)
    }

    public func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        if let mid = (userInfo["messageId"] as? Int) ?? (userInfo["messageId"] as? String).flatMap(Int.init), mid > 0 {
            Task { @MainActor in
                ChatMeNotificationManager.shared.noteLatestMessageId(mid)
                if let openId = ChatMeViewModel.shared.activeOpenConversationId {
                    await ChatMeViewModel.shared.pollOpenConversationMessages(for: openId)
                }
                completionHandler(.newData)
            }
        } else {
            completionHandler(.noData)
        }
    }
}
#endif

@main
public struct VipleChatMeApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(VipleChatMeAppDelegate.self) private var appDelegate
    #endif

    @StateObject private var vm = ChatMeViewModel.shared
    @StateObject private var audio = ChatMeAudioEngine.shared
    @StateObject private var notifManager = ChatMeNotificationManager.shared

    @Environment(\.scenePhase) private var scenePhase

    public init() {}

    public var body: some Scene {
        WindowGroup {
            ChatMeRootExperienceShellView()
                .environmentObject(vm)
                .environmentObject(audio)
                .environmentObject(notifManager)
                .fullScreenCover(item: $vm.activeCall) { call in
                    ActiveCallFullScreenView(call: call)
                        .environmentObject(vm)
                }
                .task {
                    await vm.bootstrapInitialSession()
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        if vm.isAuthenticated {
                            ChatMeAPIClient.shared.ensureWebSocketConnected()
                            Task {
                                if let openId = vm.activeOpenConversationId {
                                    await vm.pollOpenConversationMessages(for: openId)
                                }
                                await vm.refreshBootstrapSilently()
                            }
                        }
                    case .inactive:
                        break
                    case .background:
                        ChatMeAPIClient.shared.disconnectWebSocket(abruptForBackground: true)
                        ChatMeAudioEngine.shared.suspendForBackground()
                        #if canImport(UIKit)
                        ChatMeBackgroundScheduler.scheduleNextRefresh()
                        #endif
                    @unknown default:
                        break
                    }
                }
                .onChange(of: notifManager.pendingConversationDeepLinkNonce) { _, _ in
                    if let convId = notifManager.pendingConversationDeepLinkId, vm.isAuthenticated {
                        vm.requestOpenConversation(convId, forceRefresh: true)
                        notifManager.pendingConversationDeepLinkId = nil
                    }
                }
                .onChange(of: vm.isAuthenticated) { _, isAuth in
                    if isAuth, let convId = notifManager.pendingConversationDeepLinkId {
                        vm.requestOpenConversation(convId, forceRefresh: true)
                        notifManager.pendingConversationDeepLinkId = nil
                    }
                }
        }
    }
}

private struct ChatMeRootExperienceShellView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    private enum LaunchExperienceStage {
        case cenelisAppsIntro
        case chatMeSplash
        case ready
    }

    @State private var launchStage: LaunchExperienceStage = .cenelisAppsIntro
    @State private var chatMeMinimumSplashDone: Bool = false

    var body: some View {
        ZStack(alignment: .top) {
            Group {
                switch launchStage {
                case .cenelisAppsIntro:
                    CenelisAppsIntroView(currentApp: .vipleChatMe) {
                        transitionFromEcosystemPortalToAppSplash()
                    }
                    .transition(.opacity)
                    .zIndex(30)

                case .chatMeSplash:
                    ChatMeLaunchView()
                        .transition(.opacity)
                        .zIndex(25)

                case .ready:
                    if vm.isAuthenticated {
                        ChatMeMainTabView()
                            .transition(.opacity)
                    } else {
                        ChatMeAuthView()
                            .transition(.opacity)
                    }
                }
            }

            if launchStage == .ready, let toast = vm.toastBannerMessage {
                Text(toast)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(
                        Capsule()
                            .fill(Color(chatMeHex: "#0E1D3B").opacity(0.95))
                            .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
                    )
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(99)
            }
        }
        .onChange(of: vm.isBootstrappingLaunch) { _, isBootstrapping in
            if !isBootstrapping && chatMeMinimumSplashDone && launchStage == .chatMeSplash {
                withAnimation(.easeInOut(duration: 0.42)) {
                    launchStage = .ready
                }
            }
        }
    }

    private func transitionFromEcosystemPortalToAppSplash() {
        withAnimation(.easeOut(duration: 0.24)) {
            launchStage = .chatMeSplash
        }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_050_000_000)
            chatMeMinimumSplashDone = true
            if !vm.isBootstrappingLaunch && launchStage == .chatMeSplash {
                withAnimation(.easeInOut(duration: 0.42)) {
                    launchStage = .ready
                }
            }
        }
    }
}
