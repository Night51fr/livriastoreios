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
        // Touche immédiatement ChatMeViewModel.shared afin que les callbacks CallKit soient enregistrés
        // avant même le premier push PushKit VoIP sur écran verrouillé.
        _ = ChatMeViewModel.shared
        ChatMeNotificationManager.shared.configureVoipPushRegistryIfNeeded()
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
        let callId = userInfo["callId"] as? String
        let callStatus = userInfo["callStatus"] as? String
        let mid = (userInfo["messageId"] as? Int) ?? (userInfo["messageId"] as? String).flatMap(Int.init)

        if let callId, !callId.isEmpty {
            Task { @MainActor in
                if let callStatus, (callStatus == "ended" || callStatus == "declined" || callStatus == "missed") {
                    ChatMeCallTonePlayer.shared.stop()
                    ChatMeVisioCallEngine.shared.disconnect()
                    ChatMeCallKitManager.shared.endCall(callId: callId, remoteEnded: true)
                    if ChatMeViewModel.shared.activeCall?.id == callId {
                        ChatMeViewModel.shared.activeCall = nil
                        ChatMeViewModel.shared.isActiveCallMinimizedPiP = false
                    }
                    completionHandler(.newData)
                    return
                }
                if callStatus == "connected" && ChatMeViewModel.shared.activeCall?.id == callId {
                    ChatMeViewModel.shared.promoteActiveCallToConnected()
                    completionHandler(.newData)
                    return
                }
                await ChatMeViewModel.shared.checkAndPresentActiveCall(callId: callId, autoAnswer: false)
                completionHandler(.newData)
            }
            return
        }

        if let mid, mid > 0 {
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
    @StateObject private var themeManager = ChatMeAppThemeManager.shared

    @Environment(\.scenePhase) private var scenePhase

    public init() {}

    public var body: some Scene {
        WindowGroup {
            ChatMeRootExperienceShellView()
                .environmentObject(vm)
                .environmentObject(audio)
                .environmentObject(notifManager)
                .environmentObject(themeManager)
                .preferredColorScheme(themeManager.preferredColorScheme)
                .tint(ChatMePalette.electricBlue)
                .fullScreenCover(isPresented: Binding(
                    get: { vm.activeCall != nil && !vm.isActiveCallMinimizedPiP },
                    set: { _ in }
                )) {
                    if let call = vm.activeCall {
                        ActiveCallFullScreenView(call: call)
                            .environmentObject(vm)
                    }
                }
                .task {
                    await vm.bootstrapInitialSession()
                }
                .onOpenURL { url in
                    Task { @MainActor in
                        await vm.handleIncomingDeepLinkURL(url)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    switch newPhase {
                    case .active:
                        if vm.isAuthenticated {
                            ChatMeAPIClient.shared.ensureWebSocketConnected()
                            ChatMeVisioCallEngine.shared.reactivateAudioIfConnected()
                            Task {
                                if let openId = vm.activeOpenConversationId {
                                    await vm.pollOpenConversationMessages(for: openId)
                                }
                                await vm.checkAndPresentActiveCall()
                                await vm.refreshBootstrapSilently()
                            }
                        }
                    case .inactive:
                        break
                    case .background:
                        if vm.activeCall == nil
                            && vm.activeGroupCall == nil
                            && vm.activeCommunityVoiceChannel == nil
                            && !ChatMeVisioCallEngine.shared.isAudioSessionNeededByVisio {
                            ChatMeAPIClient.shared.disconnectWebSocket(abruptForBackground: true)
                            ChatMeAudioEngine.shared.suspendForBackground()
                        }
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
                .onChange(of: notifManager.pendingIncomingCallNonce) { _, _ in
                    if let callId = notifManager.pendingIncomingCallId, vm.isAuthenticated {
                        let autoAns = notifManager.pendingIncomingCallAutoAnswer
                        notifManager.pendingIncomingCallId = nil
                        Task { await vm.checkAndPresentActiveCall(callId: callId, autoAnswer: autoAns) }
                    }
                }
                .onChange(of: vm.isAuthenticated) { _, isAuth in
                    if isAuth {
                        if let callId = notifManager.pendingIncomingCallId {
                            let autoAns = notifManager.pendingIncomingCallAutoAnswer
                            notifManager.pendingIncomingCallId = nil
                            Task { await vm.checkAndPresentActiveCall(callId: callId, autoAnswer: autoAns) }
                        } else {
                            Task { await vm.checkAndPresentActiveCall() }
                        }
                        if let convId = notifManager.pendingConversationDeepLinkId {
                            vm.requestOpenConversation(convId, forceRefresh: true)
                            notifManager.pendingConversationDeepLinkId = nil
                        }
                        Task { await vm.consumePendingWidgetDeepLinkIfNeeded() }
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

    @State private var launchStage: LaunchExperienceStage = ChatMeViewModel.isCenelisStartupIntroEnabled ? .cenelisAppsIntro : .chatMeSplash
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

            if launchStage == .ready, let call = vm.activeCall, vm.isActiveCallMinimizedPiP {
                HStack {
                    Spacer()
                    FloatingActiveCallPiPOverlay(call: call)
                        .environmentObject(vm)
                        .padding(.trailing, 14)
                        .padding(.top, 52)
                }
                .zIndex(95)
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
        .onAppear {
            if launchStage == .chatMeSplash && !chatMeMinimumSplashDone {
                transitionFromEcosystemPortalToAppSplash()
            }
        }
        .onChange(of: vm.isBootstrappingLaunch) { _, isBootstrapping in
            if !isBootstrapping && (chatMeMinimumSplashDone || vm.pendingNavigationConversationId != nil) && launchStage != .ready {
                withAnimation(.easeInOut(duration: 0.35)) {
                    launchStage = .ready
                }
            }
        }
        .onChange(of: vm.pendingNavigationConversationId) { _, targetId in
            if targetId != nil && !vm.isBootstrappingLaunch && launchStage != .ready {
                withAnimation(.easeInOut(duration: 0.25)) {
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
