import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit

// MARK: - Attributs Partagés Live Activities & Dynamic Island (`ChatMeLiveActivityAttributes` • identique à l'app principale)

public struct ChatMeLiveActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var subtitle: String
        public var statusBadge: String
        public var progress: Double // 0.0 ... 1.0
        public var updatedAtEpoch: Int

        public init(subtitle: String, statusBadge: String, progress: Double, updatedAtEpoch: Int = Int(Date().timeIntervalSince1970)) {
            self.subtitle = subtitle
            self.statusBadge = statusBadge
            self.progress = progress
            self.updatedAtEpoch = updatedAtEpoch
        }
    }

    public var kind: String // "call" | "delivery" | "location"
    public var title: String
    public var conversationId: Int
    public var accentHex: String

    public init(kind: String, title: String, conversationId: Int, accentHex: String = "#1A66FF") {
        self.kind = kind
        self.title = title
        self.conversationId = conversationId
        self.accentHex = accentHex
    }
}
#endif

// MARK: - Widget Écran d'Accueil « Contacts Favoris · Viple ChatMe » (`VipleChatMeWidget.swift` • Swift 6 / iOS 18)

public struct WidgetFavoriteContact: Codable, Identifiable, Hashable, Sendable {
    public var id: Int { userId }
    public var userId: Int
    public var conversationId: Int
    public var displayName: String
    public var shortName: String
    public var handle: String
    public var avatarColor: String
    public var initials: String
    public var isFavorite: Bool
    public var isOnline: Bool
    public var unreadCount: Int

    public init(
        userId: Int,
        conversationId: Int,
        displayName: String,
        shortName: String,
        handle: String,
        avatarColor: String,
        initials: String,
        isFavorite: Bool,
        isOnline: Bool,
        unreadCount: Int
    ) {
        self.userId = userId
        self.conversationId = conversationId
        self.displayName = displayName
        self.shortName = shortName
        self.handle = handle
        self.avatarColor = avatarColor
        self.initials = initials
        self.isFavorite = isFavorite
        self.isOnline = isOnline
        self.unreadCount = unreadCount
    }

    public var deepLinkURL: URL {
        URL(string: "viplechatme://open-chat?conversationId=\(conversationId)&peerId=\(userId)")
            ?? URL(string: "viplechatme://open-chat")!
    }
}

public struct FavoriteContactsEntry: TimelineEntry, Sendable {
    public let date: Date
    public let contacts: [WidgetFavoriteContact]
    public let isPlaceholder: Bool

    public init(date: Date, contacts: [WidgetFavoriteContact], isPlaceholder: Bool = false) {
        self.date = date
        self.contacts = contacts
        self.isPlaceholder = isPlaceholder
    }
}

public struct FavoriteContactsTimelineProvider: TimelineProvider {
    private static let sharedSuiteName = "group.com.viplenetwork.shared"
    private static let storageKey = "viple.chatme.widget.favorites.v1"

    public init() {}

    public func placeholder(in context: Context) -> FavoriteContactsEntry {
        FavoriteContactsEntry(date: Date(), contacts: Self.sampleContacts, isPlaceholder: true)
    }

    public func getSnapshot(in context: Context, completion: @escaping @Sendable (FavoriteContactsEntry) -> Void) {
        let loaded = Self.loadFromAppGroup()
        if context.isPreview && loaded.isEmpty {
            completion(FavoriteContactsEntry(date: Date(), contacts: Self.sampleContacts, isPlaceholder: true))
        } else {
            completion(FavoriteContactsEntry(date: Date(), contacts: loaded))
        }
    }

    public func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<FavoriteContactsEntry>) -> Void) {
        let loaded = Self.loadFromAppGroup()
        let now = Date()
        let entry = FavoriteContactsEntry(date: now, contacts: loaded)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 20, to: now) ?? now.addingTimeInterval(1200)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private static func loadFromAppGroup() -> [WidgetFavoriteContact] {
        guard let defaults = UserDefaults(suiteName: sharedSuiteName),
              let raw = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([WidgetFavoriteContact].self, from: raw) else {
            return []
        }
        return decoded
    }

    private static let sampleContacts: [WidgetFavoriteContact] = [
        WidgetFavoriteContact(userId: 1, conversationId: 1, displayName: "Néo", shortName: "Néo", handle: "neo", avatarColor: "#1A66FF", initials: "NÉ", isFavorite: true, isOnline: true, unreadCount: 1),
        WidgetFavoriteContact(userId: 2, conversationId: 2, displayName: "Camille", shortName: "Camille", handle: "camille", avatarColor: "#00C9B1", initials: "CA", isFavorite: true, isOnline: true, unreadCount: 0),
        WidgetFavoriteContact(userId: 3, conversationId: 3, displayName: "Lucas", shortName: "Lucas", handle: "lucas", avatarColor: "#7C4DFF", initials: "LU", isFavorite: true, isOnline: false, unreadCount: 0),
        WidgetFavoriteContact(userId: 4, conversationId: 4, displayName: "Chloé", shortName: "Chloé", handle: "chloe", avatarColor: "#EC4899", initials: "CH", isFavorite: true, isOnline: true, unreadCount: 2)
    ]
}

private extension Color {
    init(widgetHex: String) {
        let trimmed = widgetHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&int)
        let r, g, b: UInt64
        switch trimmed.count {
        case 6:
            (r, g, b) = (int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (r, g, b) = (int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (26, 102, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

private struct FavoriteContactsWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FavoriteContactsEntry

    var body: some View {
        Group {
            if entry.contacts.isEmpty {
                emptyWidgetState
            } else {
                switch family {
                case .systemSmall:
                    smallGridView
                case .systemLarge:
                    largeGridView
                default:
                    mediumGridView
                }
            }
        }
        .widgetURL(entry.contacts.first?.deepLinkURL ?? URL(string: "viplechatme://open-chat")!)
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [
                    Color(widgetHex: "#071126"),
                    Color(widgetHex: "#0D2149"),
                    Color(widgetHex: "#092D3B")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var emptyWidgetState: some View {
        VStack(spacing: 8) {
            Image(systemName: "star.bubble.fill")
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(widgetHex: "#1A66FF"), Color(widgetHex: "#00C9B1")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("Contacts favoris")
                .font(.system(size: 13.5, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Text("Ouvrez Viple ChatMe pour synchroniser vos favoris.")
                .font(.system(size: 11))
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var smallGridView: some View {
        let items = Array(entry.contacts.prefix(4))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Color(widgetHex: "#00C9B1"))
                Text("Favoris")
                    .font(.system(size: 11, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer()
            }

            if items.count == 1, let first = items.first {
                Link(destination: first.deepLinkURL) {
                    VStack(spacing: 6) {
                        contactAvatar(first, size: 52)
                        Text(first.shortName)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(items) { contact in
                        Link(destination: contact.deepLinkURL) {
                            VStack(spacing: 3) {
                                contactAvatar(contact, size: 36)
                                Text(contact.shortName)
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private var mediumGridView: some View {
        let items = Array(entry.contacts.prefix(4))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(widgetHex: "#F59E0B"))
                Text("Contacts favoris · Viple ChatMe")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(.white.opacity(0.92))
                Spacer()
                Text("1 toucher")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(widgetHex: "#00C9B1"))
            }

            HStack(spacing: 10) {
                ForEach(items) { contact in
                    Link(destination: contact.deepLinkURL) {
                        VStack(spacing: 6) {
                            contactAvatar(contact, size: 48)
                            Text(contact.shortName)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("@\(contact.handle)")
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.65))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                        )
                    }
                }
            }
        }
    }

    private var largeGridView: some View {
        let items = Array(entry.contacts.prefix(8))
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color(widgetHex: "#F59E0B"))
                Text("Contacts favoris · Viple ChatMe")
                    .font(.system(size: 13.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Link(destination: URL(string: "viplechatme://open-chat")!) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(Color(widgetHex: "#00C9B1"))
                }
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 12
            ) {
                ForEach(items) { contact in
                    Link(destination: contact.deepLinkURL) {
                        VStack(spacing: 6) {
                            contactAvatar(contact, size: 50)
                            Text(contact.shortName)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(contact.isOnline ? "En ligne" : "@\(contact.handle)")
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(contact.isOnline ? Color(widgetHex: "#22C55E") : .white.opacity(0.62))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                        )
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private func contactAvatar(_ contact: WidgetFavoriteContact, size: CGFloat) -> some View {
        ZStack(alignment: .topTrailing) {
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(widgetHex: contact.avatarColor),
                                Color(widgetHex: contact.avatarColor).opacity(0.72)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: size, height: size)
                    .overlay(
                        Text(contact.initials)
                            .font(.system(size: size * 0.36, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    )

                if contact.isOnline {
                    Circle()
                        .fill(Color(widgetHex: "#22C55E"))
                        .frame(width: max(9, size * 0.24), height: max(9, size * 0.24))
                        .overlay(Circle().stroke(Color(widgetHex: "#071126"), lineWidth: 2))
                }
            }

            if contact.unreadCount > 0 {
                Text("\(min(99, contact.unreadCount))")
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color(widgetHex: "#EF4444")))
                    .offset(x: 4, y: -3)
            }
        }
    }
}

public struct VipleChatMeFavoritesWidget: Widget {
    public let kind: String = "VipleChatMeFavoritesWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FavoriteContactsTimelineProvider()) { entry in
            FavoriteContactsWidgetView(entry: entry)
        }
        .configurationDisplayName("Contacts favoris")
        .description("Ouvrez une conversation Viple ChatMe avec vos contacts favoris en un seul toucher.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#if canImport(ActivityKit)
public struct ChatMeLiveActivityWidget: Widget {
    public init() {}

    private func iconName(for kind: String) -> String {
        switch kind {
        case "call": return "phone.down.waves.left.and.right"
        case "delivery": return "shippingbox.fill"
        default: return "location.fill"
        }
    }

    public var body: some WidgetConfiguration {
        ActivityConfiguration(for: ChatMeLiveActivityAttributes.self) { context in
            let accent = Color(widgetHex: context.attributes.accentHex)
            let deepLink = URL(string: "viplechatme://open-chat?conversationId=\(context.attributes.conversationId)")
                ?? URL(string: "viplechatme://open-chat")!

            Link(destination: deepLink) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(accent.opacity(0.22))
                                .frame(width: 38, height: 38)
                            Image(systemName: iconName(for: context.attributes.kind))
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(accent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(context.attributes.title)
                                .font(.system(size: 15, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(context.state.subtitle)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(1)
                        }

                        Spacer()

                        Text(context.state.statusBadge)
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(accent))
                    }

                    ProgressView(value: min(max(context.state.progress, 0.05), 1.0))
                        .tint(accent)
                }
                .padding(14)
            }
            .activityBackgroundTint(Color(widgetHex: "#071126"))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let accent = Color(widgetHex: context.attributes.accentHex)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: iconName(for: context.attributes.kind))
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(accent)
                        Text(context.attributes.title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.statusBadge)
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(accent))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(context.state.subtitle)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(1)
                        ProgressView(value: min(max(context.state.progress, 0.05), 1.0))
                            .tint(accent)
                    }
                }
            } compactLeading: {
                Image(systemName: iconName(for: context.attributes.kind))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
            } compactTrailing: {
                Text(context.state.statusBadge)
                    .font(.system(size: 9.5, weight: .black, design: .rounded))
                    .foregroundStyle(accent)
                    .lineLimit(1)
            } minimal: {
                Image(systemName: iconName(for: context.attributes.kind))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)
            }
            .widgetURL(URL(string: "viplechatme://open-chat?conversationId=\(context.attributes.conversationId)"))
            .keylineTint(accent)
        }
    }
}
#endif

@main
public struct VipleChatMeWidgetBundle: WidgetBundle {
    public init() {}

    public var body: some Widget {
        VipleChatMeFavoritesWidget()
        #if canImport(ActivityKit)
        ChatMeLiveActivityWidget()
        #endif
    }
}
