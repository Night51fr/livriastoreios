import SwiftUI
#if canImport(SafariServices)
import SafariServices
#endif

// MARK: - Barre d'Onglets Principale « Viple ChatMe » (`ChatMeMainTabView.swift` • Swift 6)

private struct AdminPinSafariRepresentable: Identifiable {
    let id = UUID()
    let url: URL
}

#if canImport(SafariServices)
private struct ChatMeInAppPinSafariView: UIViewControllerRepresentable {
    let url: URL
    let onDismiss: @Sendable @MainActor () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDismiss: onDismiss)
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let cfg = SFSafariViewController.Configuration()
        cfg.barCollapsingEnabled = false
        cfg.entersReaderIfAvailable = false
        let vc = SFSafariViewController(url: url, configuration: cfg)
        vc.delegate = context.coordinator
        vc.dismissButtonStyle = .close
        vc.preferredBarTintColor = UIColor(red: 0.05, green: 0.11, blue: 0.22, alpha: 1.0)
        vc.preferredControlTintColor = .white
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate, @unchecked Sendable {
        let onDismiss: @Sendable @MainActor () -> Void
        init(onDismiss: @escaping @Sendable @MainActor () -> Void) {
            self.onDismiss = onDismiss
        }
        nonisolated func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            let cb = self.onDismiss
            Task { @MainActor in cb() }
        }
    }
}
#endif

public struct ChatMeMainTabView: View {
    @EnvironmentObject private var vm: ChatMeViewModel
    @EnvironmentObject private var themeManager: ChatMeAppThemeManager

    public init() {}

    public var body: some View {
        VStack(spacing: 0) {
            if vm.isAdminModeActive {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Mode Admin actif · Équipe ChatMe (@chatme)")
                            .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                        if !vm.adminActorEmail.isEmpty {
                            Text("Session de \(vm.adminActorEmail)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.84))
                        }
                    }

                    Spacer()

                    Button {
                        Task { await vm.deactivateAdminMode() }
                    } label: {
                        Text("Quitter")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(.white))
                            .foregroundStyle(ChatMePalette.electricBlue)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [ChatMePalette.electricBlue, Color(chatMeHex: "#7C4DFF")],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }

            TabView(selection: $vm.selectedTab) {
                ConversationsListView()
                    .tabItem {
                        Label("Discussions", systemImage: "bubble.left.and.bubble.right.fill")
                    }
                    .badge(vm.totalUnreadMessages)
                    .tag(ChatMeViewModel.MainTab.chats)

                ChatMeFeedView()
                    .tabItem {
                        Label("Fil", systemImage: "newspaper.fill")
                    }
                    .tag(ChatMeViewModel.MainTab.feed)

                FriendsLocationMapView()
                    .tabItem {
                        Label("Carte", systemImage: "map.fill")
                    }
                    .tag(ChatMeViewModel.MainTab.map)

                ContactsDirectoryView()
                    .tabItem {
                        Label("Contacts", systemImage: "person.2.fill")
                    }
                    .badge(vm.incomingRequests.count)
                    .tag(ChatMeViewModel.MainTab.contacts)

                ChatMeMenuHubView()
                    .tabItem {
                        Label("Menu", systemImage: "square.grid.2x2.fill")
                    }
                    .badge(vm.missedCallsCount)
                    .tag(ChatMeViewModel.MainTab.settings)
            }
            .tint(themeManager.activeTheme.accentColor)
        }
        .sheet(isPresented: $vm.showingFirstLaunchOtpPrompt) {
            FirstLaunchOtpRoutingPromptSheet()
                .environmentObject(vm)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        #if canImport(SafariServices)
        .fullScreenCover(
            isPresented: Binding(
                get: { vm.adminPinSafariURL != nil },
                set: { if !$0 { Task { await vm.handleAdminPinSafariDismissed() } } }
            )
        ) {
            if let pinURL = vm.adminPinSafariURL {
                let viewModel = vm
                ChatMeInAppPinSafariView(url: pinURL) {
                    Task { @MainActor in
                        await viewModel.handleAdminPinSafariDismissed()
                    }
                }
                .ignoresSafeArea()
            }
        }
        #endif
    }
}
