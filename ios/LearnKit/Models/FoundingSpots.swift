import Foundation

/// Founding lifetime spots (`GET /founding-remaining`, docs/13-backend-api.md, Purchases).
public struct FoundingSpots: Codable, Equatable, Sendable {
    public let total: Int
    public let remaining: Int
    public let live: Bool

    public init(total: Int, remaining: Int, live: Bool) {
        self.total = total
        self.remaining = remaining
        self.live = live
    }

    /// Never shows a number below 0 or above the total, whatever the server sends.
    public var shownRemaining: Int { min(max(remaining, 0), max(total, 0)) }

    /// The offer is on only while the server says so and a spot is left.
    public var isOfferLive: Bool { live && shownRemaining > 0 }
}

/// Which RevenueCat offering the paywall shows (docs/19-screens.md S40).
public enum PaywallOfferingChoice: Equatable, Sendable {
    /// Founding lifetime card, while spots remain.
    case founding
    /// Standard lifetime card, after the founding offer ends.
    case standard
    /// The count is unknown (offline, server error): the dashboard's current offering decides.
    case current

    public static func choose(for spots: FoundingSpots?) -> PaywallOfferingChoice {
        guard let spots else { return .current }
        return spots.isOfferLive ? .founding : .standard
    }
}
