import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

// MARK: - Système de Design « Viple ChatMe » (Messenger × WhatsApp • Swift 6 / iOS 18)

public struct ChatMeThemePreset: Identifiable, Hashable, Codable, Sendable {
    public var id: String
    public var name: String
    public var primaryHex: String
    public var secondaryHex: String
    public var bgTintHex: String
    public var icon: String

    public init(
        id: String,
        name: String,
        primaryHex: String,
        secondaryHex: String,
        bgTintHex: String,
        icon: String
    ) {
        self.id = id
        self.name = name
        self.primaryHex = primaryHex
        self.secondaryHex = secondaryHex
        self.bgTintHex = bgTintHex
        self.icon = icon
    }

    public var primaryColor: Color { Color(chatMeHex: primaryHex) }
    public var secondaryColor: Color { Color(chatMeHex: secondaryHex) }
    public var tintBackgroundColor: Color { Color(chatMeHex: bgTintHex) }

    public var bubbleGradient: LinearGradient {
        LinearGradient(
            colors: [primaryColor, secondaryColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    public static let defaults: [ChatMeThemePreset] = [
        ChatMeThemePreset(id: "viple_cobalt", name: "Viple Cobalt", primaryHex: "#1A66FF", secondaryHex: "#00C9B1", bgTintHex: "#0B1933", icon: "bolt.horizontal.circle.fill"),
        ChatMeThemePreset(id: "messenger_sunset", name: "Aurore Boréale", primaryHex: "#FF3B8B", secondaryHex: "#FF8A00", bgTintHex: "#2A1026", icon: "sun.horizon.fill"),
        ChatMeThemePreset(id: "whatsapp_emerald", name: "Émeraude Pure", primaryHex: "#00A884", secondaryHex: "#10B981", bgTintHex: "#0A241E", icon: "leaf.fill"),
        ChatMeThemePreset(id: "cyber_violet", name: "Néon Cosmique", primaryHex: "#7C4DFF", secondaryHex: "#D946EF", bgTintHex: "#1B1035", icon: "sparkles"),
        ChatMeThemePreset(id: "ocean_midnight", name: "Océan Minuit", primaryHex: "#0284C7", secondaryHex: "#38BDF8", bgTintHex: "#082032", icon: "water.waves"),
        ChatMeThemePreset(id: "rose_boreal", name: "Velours Corail", primaryHex: "#F43F5E", secondaryHex: "#FB7185", bgTintHex: "#2B0F1C", icon: "heart.circle.fill"),
        ChatMeThemePreset(id: "solar_gold", name: "Or Solaire", primaryHex: "#D97706", secondaryHex: "#FBBF24", bgTintHex: "#291A07", icon: "sun.max.fill"),
        ChatMeThemePreset(id: "tokyo_sakura", name: "Sakura Tokyo", primaryHex: "#EC4899", secondaryHex: "#A855F7", bgTintHex: "#28102A", icon: "camera.macro"),
        ChatMeThemePreset(id: "nordic_pine", name: "Forêt Boréale", primaryHex: "#059669", secondaryHex: "#34D399", bgTintHex: "#07221B", icon: "tree.fill"),
        ChatMeThemePreset(id: "frosted_lavender", name: "Lavande Givré", primaryHex: "#6366F1", secondaryHex: "#A5B4FC", bgTintHex: "#131633", icon: "moon.stars.fill"),
        ChatMeThemePreset(id: "obsidian_luxe", name: "Obsidienne Luxe", primaryHex: "#334155", secondaryHex: "#64748B", bgTintHex: "#0B0F17", icon: "diamond.fill"),
        ChatMeThemePreset(id: "tropical_lagoon", name: "Lagune Tropicale", primaryHex: "#0891B2", secondaryHex: "#2DD4BF", bgTintHex: "#06252B", icon: "drop.fill")
    ]

    public static func resolve(_ id: String, customPrimaryHex: String = "", customSecondaryHex: String = "") -> ChatMeThemePreset {
        let base = defaults.first(where: { $0.id == id }) ?? defaults[0]
        let cp = customPrimaryHex.trimmingCharacters(in: .whitespacesAndNewlines)
        let cs = customSecondaryHex.trimmingCharacters(in: .whitespacesAndNewlines)
        if cp.count >= 6 {
            return ChatMeThemePreset(
                id: "custom_\(id)",
                name: "Sur-mesure",
                primaryHex: cp,
                secondaryHex: cs.count >= 6 ? cs : cp,
                bgTintHex: base.bgTintHex,
                icon: "paintpalette.fill"
            )
        }
        return base
    }
}

public enum ChatMePalette {
    public static let electricBlue = Color(chatMeHex: "#1A66FF")
    public static let aquaMint = Color(chatMeHex: "#00C9B1")
    public static let violetPulse = Color(chatMeHex: "#7C4DFF")
    public static let onlineGreen = Color(chatMeHex: "#22C55E")
    public static let dangerRed = Color(chatMeHex: "#EF4444")
    public static let starAmber = Color(chatMeHex: "#F59E0B")

    public static let brandGradient = LinearGradient(
        colors: [electricBlue, aquaMint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    public static func screenBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(chatMeHex: "#060D1A") : Color(chatMeHex: "#F4F7FC")
    }

    public static func cardBackground(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(chatMeHex: "#0F1B31") : Color.white
    }

    public static func subtleFill(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.07) : Color(chatMeHex: "#E9EFF8")
    }

    public static func incomingBubble(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(chatMeHex: "#243656") : Color(chatMeHex: "#D8E3F6")
    }

    public static func incomingBubbleStroke(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.18) : Color(chatMeHex: "#B6C8E5")
    }

    public static func primaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(chatMeHex: "#F5F8FF") : Color(chatMeHex: "#0B1528")
    }

    public static func secondaryText(for scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(chatMeHex: "#94A7C6") : Color(chatMeHex: "#5C6E8C")
    }

    public static func authBackdropGradient(for scheme: ColorScheme) -> LinearGradient {
        LinearGradient(
            colors: [
                Color(chatMeHex: "#050C1C"),
                Color(chatMeHex: "#0C1F47"),
                Color(chatMeHex: "#082E3A")
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Extension Color Hex

public extension Color {
    init(chatMeHex: String) {
        let trimmed = chatMeHex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: trimmed).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch trimmed.count {
        case 3:
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 26, 102, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: Double(a) / 255.0
        )
    }

    func toChatMeHexString() -> String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if ui.getRed(&r, green: &g, blue: &b, alpha: &a) {
            let ri = Int(max(0, min(255, (r * 255).rounded())))
            let gi = Int(max(0, min(255, (g * 255).rounded())))
            let bi = Int(max(0, min(255, (b * 255).rounded())))
            return String(format: "#%02X%02X%02X", ri, gi, bi)
        }
        #endif
        return "#1A66FF"
    }
}

// MARK: - Motifs d'Ambiance Vectoriels pour les Discussions (Studio Thèmes)

public struct ChatMeWallpaperPatternOverlay: View {
    public let pattern: String
    public let primaryColor: Color
    public let secondaryColor: Color

    public init(pattern: String, primaryColor: Color, secondaryColor: Color) {
        self.pattern = pattern
        self.primaryColor = primaryColor
        self.secondaryColor = secondaryColor
    }

    public var body: some View {
        switch pattern {
        case "aurora":
            GeometryReader { geo in
                ZStack {
                    Circle()
                        .fill(primaryColor.opacity(0.26))
                        .frame(width: geo.size.width * 0.85, height: geo.size.width * 0.85)
                        .blur(radius: 48)
                        .offset(x: -geo.size.width * 0.22, y: -geo.size.height * 0.18)
                    Circle()
                        .fill(secondaryColor.opacity(0.24))
                        .frame(width: geo.size.width * 0.8, height: geo.size.width * 0.8)
                        .blur(radius: 52)
                        .offset(x: geo.size.width * 0.25, y: geo.size.height * 0.24)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .allowsHitTesting(false)

        case "constellation":
            Canvas { context, size in
                let cols = max(4, Int(size.width / 72))
                let rows = max(5, Int(size.height / 72))
                var pts: [CGPoint] = []
                for r in 0...rows {
                    for c in 0...cols {
                        let jitterX = CGFloat(((r * 37 + c * 19) % 28) - 14)
                        let jitterY = CGFloat(((r * 23 + c * 41) % 28) - 14)
                        let pt = CGPoint(
                            x: CGFloat(c) * 72 + jitterX,
                            y: CGFloat(r) * 72 + jitterY
                        )
                        pts.append(pt)
                        let starRect = CGRect(x: pt.x - 2.2, y: pt.y - 2.2, width: 4.4, height: 4.4)
                        context.fill(Path(ellipseIn: starRect), with: .color(primaryColor.opacity(0.26)))
                    }
                }
                for i in stride(from: 0, to: max(0, pts.count - 2), by: 2) {
                    var line = Path()
                    line.move(to: pts[i])
                    line.addLine(to: pts[i + 1])
                    context.stroke(line, with: .color(secondaryColor.opacity(0.11)), lineWidth: 0.9)
                }
            }
            .allowsHitTesting(false)

        case "cybergrid":
            Canvas { context, size in
                let step: CGFloat = 38
                var path = Path()
                var x: CGFloat = 0
                while x <= size.width {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                    y += step
                }
                context.stroke(path, with: .color(primaryColor.opacity(0.12)), lineWidth: 0.8)
            }
            .allowsHitTesting(false)

        case "bubbles":
            Canvas { context, size in
                for i in 0..<18 {
                    let radius = CGFloat(14 + (i * 11) % 34)
                    let px = CGFloat((i * 83 + 29) % Int(max(120, size.width)))
                    let py = CGFloat((i * 127 + 41) % Int(max(160, size.height)))
                    let rect = CGRect(x: px - radius, y: py - radius, width: radius * 2, height: radius * 2)
                    let col = (i % 2 == 0) ? primaryColor.opacity(0.13) : secondaryColor.opacity(0.12)
                    context.fill(Path(ellipseIn: rect), with: .color(col))
                }
            }
            .allowsHitTesting(false)

        case "hearts":
            Canvas { context, size in
                let stepX: CGFloat = 68
                let stepY: CGFloat = 68
                let cols = Int(size.width / stepX) + 1
                let rows = Int(size.height / stepY) + 1
                for r in 0...rows {
                    for c in 0...cols {
                        let offset: CGFloat = (r % 2 == 0) ? 0 : stepX * 0.5
                        let pt = CGPoint(x: CGFloat(c) * stepX + offset, y: CGFloat(r) * stepY)
                        let txt = Text(Image(systemName: "heart.fill"))
                            .font(.system(size: 11))
                            .foregroundStyle((r + c) % 2 == 0 ? primaryColor.opacity(0.14) : secondaryColor.opacity(0.14))
                        context.draw(txt, at: pt)
                    }
                }
            }
            .allowsHitTesting(false)

        default:
            EmptyView()
        }
    }
}

// MARK: - Retours Haptiques Natifs

@MainActor
public enum ChatMeHaptics {
    public static func light() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    public static func medium() {
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        #endif
    }

    public static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}

// MARK: - Composant Avatar Unifié Viple ChatMe (AsyncImage + Anneau Story + Pastille En Ligne)

public struct ChatMeAvatarView: View {
    public var name: String
    public var avatarUrl: String
    public var colorHex: String
    public var size: CGFloat
    public var isOnline: Bool
    public var hasUnseenStory: Bool
    public var isGroup: Bool

    public init(
        name: String,
        avatarUrl: String = "",
        colorHex: String = "#1A66FF",
        size: CGFloat = 52,
        isOnline: Bool = false,
        hasUnseenStory: Bool = false,
        isGroup: Bool = false
    ) {
        self.name = name
        self.avatarUrl = avatarUrl
        self.colorHex = colorHex
        self.size = size
        self.isOnline = isOnline
        self.hasUnseenStory = hasUnseenStory
        self.isGroup = isGroup
    }

    private var resolvedURL: URL? {
        let trimmed = avatarUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return URL(string: trimmed)
        }
        if trimmed.hasPrefix("/") {
            return URL(string: "https://chatme.viplenetwork.com\(trimmed)")
        }
        return URL(string: trimmed)
    }

    private var initials: String {
        let parts = name.split(separator: " ").filter { !$0.isEmpty }
        if parts.count >= 2, let f = parts[0].first, let l = parts[1].first {
            return "\(f)\(l)".uppercased()
        }
        return String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2)).uppercased()
    }

    public var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ZStack {
                if hasUnseenStory {
                    Circle()
                        .strokeBorder(ChatMePalette.brandGradient, lineWidth: max(2.2, size * 0.055))
                        .frame(width: size + 7, height: size + 7)
                }

                Group {
                    if let url = resolvedURL {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                fallbackCircle
                            }
                        }
                    } else {
                        fallbackCircle
                    }
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
            }

            if isOnline {
                Circle()
                    .fill(ChatMePalette.onlineGreen)
                    .frame(width: max(11, size * 0.25), height: max(11, size * 0.25))
                    .overlay(
                        Circle().stroke(Color(chatMeHex: "#081121"), lineWidth: 2.2)
                    )
                    .offset(x: 1, y: 1)
            }
        }
    }

    private var fallbackCircle: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(chatMeHex: colorHex),
                    Color(chatMeHex: colorHex).opacity(0.74)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if isGroup {
                Image(systemName: "person.3.fill")
                    .font(.system(size: size * 0.36, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Text(initials.isEmpty ? "VC" : initials)
                    .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }
}

// MARK: - Visualiseur d'Onde Vocale (Messages Vocaux Messenger / WhatsApp)

public struct ChatMeWaveformBarsView: View {
    public var samples: [Double]
    public var progress: Double
    public var activeColor: Color
    public var inactiveColor: Color

    public init(
        samples: [Double],
        progress: Double,
        activeColor: Color,
        inactiveColor: Color
    ) {
        self.samples = samples
        self.progress = progress
        self.activeColor = activeColor
        self.inactiveColor = inactiveColor
    }

    private var normalizedBars: [Double] {
        if samples.isEmpty {
            return [0.28, 0.52, 0.78, 0.44, 0.92, 0.65, 0.35, 0.84, 0.60, 0.40, 0.75, 0.95, 0.50, 0.32, 0.68, 0.82, 0.46, 0.62, 0.38, 0.54]
        }
        return samples.prefix(28).map { min(1.0, max(0.18, $0)) }
    }

    public var body: some View {
        let bars = normalizedBars
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(Array(bars.enumerated()), id: \.offset) { idx, level in
                let ratio = Double(idx) / Double(max(1, bars.count - 1))
                Capsule()
                    .fill(ratio <= progress ? activeColor : inactiveColor)
                    .frame(width: 3, height: CGFloat(6 + level * 20))
            }
        }
    }
}

// MARK: - Formatage des Dates Conversationnelles

public enum ChatMeDateFormatter {
    public static func shortRelativeTime(from isoString: String) -> String {
        guard let date = parseISO(isoString) else { return "" }
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "fr_FR")
            f.dateFormat = "HH:mm"
            return f.string(from: date)
        } else if cal.isDateInYesterday(date) {
            return "Hier"
        } else {
            let f = DateFormatter()
            f.locale = Locale(identifier: "fr_FR")
            f.dateFormat = "dd/MM"
            return f.string(from: date)
        }
    }

    public static func messageClockTime(from isoString: String) -> String {
        guard let date = parseISO(isoString) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    public static func durationLabel(seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }

    /// Retourne une mention « Vu … » UNIQUEMENT si la date provient réellement d'une activité synchronisée par l'API ; sinon `nil`.
    public static func realSyncedLastSeenText(from isoString: String) -> String? {
        let trimmed = isoString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let date = parseISO(trimmed) else { return nil }
        // Ignore toute date sentinelle invalide antérieure à 2024
        guard date.timeIntervalSince1970 > 1_704_067_200 else { return nil }

        let cal = Calendar.current
        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "fr_FR")
        timeFmt.dateFormat = "HH'h'mm"
        let hm = timeFmt.string(from: date)

        if cal.isDateInToday(date) {
            return "Vu \(hm)"
        } else if cal.isDateInYesterday(date) {
            return "Vu hier à \(hm)"
        } else {
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "fr_FR")
            dayFmt.dateFormat = "dd/MM"
            return "Vu le \(dayFmt.string(from: date)) à \(hm)"
        }
    }

    public static func parseISO(_ raw: String) -> Date? {
        guard !raw.isEmpty else { return nil }
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: raw) { return d }
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        return isoPlain.date(from: raw)
    }

    public static func toUTCISOString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0)
        f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return f.string(from: date)
    }

    public static func scheduledSummaryText(from isoString: String) -> String {
        guard let date = parseISO(isoString) else { return isoString }
        return scheduledSummaryText(for: date)
    }

    public static func scheduledSummaryText(for date: Date) -> String {
        let cal = Calendar.current
        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "fr_FR")
        timeFmt.dateFormat = "HH:mm"
        let hm = timeFmt.string(from: date)

        if cal.isDateInToday(date) {
            return "Aujourd'hui à \(hm)"
        } else if cal.isDateInTomorrow(date) {
            return "Demain à \(hm)"
        } else {
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "fr_FR")
            let sameYear = cal.component(.year, from: date) == cal.component(.year, from: Date())
            dayFmt.dateFormat = sameYear ? "EEE d MMM" : "d MMM yyyy"
            return "\(dayFmt.string(from: date)) à \(hm)"
        }
    }
}
