import Foundation
#if canImport(ActivityKit)
import ActivityKit

// MARK: - Attributs Partagés Live Activities & Dynamic Island (`ChatMeLiveActivityAttributes` • iOS 18 / Swift 6)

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

@MainActor
public final class ChatMeLiveActivityManager {
    public static let shared = ChatMeLiveActivityManager()

    private init() {}

    public func startOrUpdateCallActivity(peerName: String, isVideo: Bool, conversationId: Int) {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = ChatMeLiveActivityAttributes.ContentState(
            subtitle: isVideo ? "Appel vidéo Viple Visio en cours" : "Appel audio sécurisé en cours",
            statusBadge: isVideo ? "VIDÉO" : "AUDIO",
            progress: 1.0
        )

        if let existing = Activity<ChatMeLiveActivityAttributes>.activities.first(where: { $0.attributes.kind == "call" }) {
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }

        let attrs = ChatMeLiveActivityAttributes(
            kind: "call",
            title: peerName,
            conversationId: conversationId,
            accentHex: "#00C9B1"
        )
        _ = try? Activity.request(attributes: attrs, content: ActivityContent(state: state, staleDate: nil), pushType: nil)
        #endif
    }

    public func endCallActivities() {
        #if canImport(ActivityKit)
        for act in Activity<ChatMeLiveActivityAttributes>.activities where act.attributes.kind == "call" {
            Task { await act.end(nil, dismissalPolicy: .immediate) }
        }
        #endif
    }

    public func startOrUpdateDeliveryActivity(parcelLabel: String, statusText: String, locationText: String, conversationId: Int) {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let lower = statusText.lowercased()
        let prog: Double = lower.contains("livré") ? 1.0 : (lower.contains("cours de livraison") || lower.contains("tri") ? 0.72 : 0.38)
        let sub = locationText.isEmpty ? statusText : "\(statusText) · \(locationText)"
        let state = ChatMeLiveActivityAttributes.ContentState(
            subtitle: sub,
            statusBadge: prog >= 1.0 ? "LIVRÉ" : "EN TRANSIT",
            progress: prog
        )

        if let existing = Activity<ChatMeLiveActivityAttributes>.activities.first(where: { $0.attributes.kind == "delivery" }) {
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }

        let attrs = ChatMeLiveActivityAttributes(
            kind: "delivery",
            title: parcelLabel.isEmpty ? "Viple Delivery" : parcelLabel,
            conversationId: conversationId,
            accentHex: "#F59E0B"
        )
        _ = try? Activity.request(attributes: attrs, content: ActivityContent(state: state, staleDate: nil), pushType: nil)
        #endif
    }

    public func startOrUpdateLiveLocationActivity(label: String, durationMinutes: Int, conversationId: Int) {
        #if canImport(ActivityKit)
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = ChatMeLiveActivityAttributes.ContentState(
            subtitle: "Partage GPS actif (\(durationMinutes) min) · \(label)",
            statusBadge: "EN DIRECT",
            progress: 0.85
        )
        if let existing = Activity<ChatMeLiveActivityAttributes>.activities.first(where: { $0.attributes.kind == "location" }) {
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
            return
        }
        let attrs = ChatMeLiveActivityAttributes(
            kind: "location",
            title: "Position en direct",
            conversationId: conversationId,
            accentHex: "#1A66FF"
        )
        _ = try? Activity.request(attributes: attrs, content: ActivityContent(state: state, staleDate: nil), pushType: nil)
        #endif
    }

    public func endLocationActivities() {
        #if canImport(ActivityKit)
        for act in Activity<ChatMeLiveActivityAttributes>.activities where act.attributes.kind == "location" {
            Task { await act.end(nil, dismissalPolicy: .immediate) }
        }
        #endif
    }
}
