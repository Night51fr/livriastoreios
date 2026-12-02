import SwiftUI

// MARK: - Barre d'Onglets Principale « Viple ChatMe » (`ChatMeMainTabView.swift` • Swift 6)

public struct ChatMeMainTabView: View {
    @EnvironmentObject private var vm: ChatMeViewModel

    public init() {}

    public var body: some View {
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

            ChatMeSettingsView()
                .tabItem {
                    Label("Réglages", systemImage: "gearshape.fill")
                }
                .badge(vm.missedCallsCount)
                .tag(ChatMeViewModel.MainTab.settings)
        }
        .tint(ChatMePalette.electricBlue)
    }
}
