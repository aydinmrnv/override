import Foundation

/// The learner's plan, mirroring `entitlements.plan` in docs/12-data-models.md.
public enum PaidPlan: String, Codable, Sendable, CaseIterable {
    case free, subscription, lifetime
}

/// One purchase that the store reports as granting paid access, before it is
/// turned into an `Entitlement`. Built from RevenueCat `CustomerInfo` or from
/// StoreKit `Transaction.currentEntitlements`.
public struct ActivePurchase: Equatable, Sendable {
    public enum Kind: Sendable { case subscription, lifetime }

    public var productID: String
    public var kind: Kind
    /// Nil for lifetime purchases.
    public var expiresAt: Date?
    /// True during the annual plan's free trial (introductory offer).
    public var isTrial: Bool
    /// False once the learner cancelled: access stays until `expiresAt`, then stops.
    public var willRenew: Bool
    /// True when Apple refunded or revoked the purchase.
    public var isRevoked: Bool

    public init(
        productID: String,
        kind: Kind,
        expiresAt: Date? = nil,
        isTrial: Bool = false,
        willRenew: Bool = true,
        isRevoked: Bool = false
    ) {
        self.productID = productID
        self.kind = kind
        self.expiresAt = expiresAt
        self.isTrial = isTrial
        self.willRenew = willRenew
        self.isRevoked = isRevoked
    }

    /// Lifetime purchases never expire; subscriptions are active until `expiresAt`.
    public func isActive(at now: Date) -> Bool {
        guard !isRevoked else { return false }
        switch kind {
        case .lifetime: return true
        case .subscription: return expiresAt.map { $0 > now } ?? false
        }
    }
}

/// What the app knows about the learner's paid access right now
/// (the `pro` entitlement, docs/09-architecture.md). The backend stays the
/// source of truth for server-side checks; this drives the UI only.
public struct Entitlement: Equatable, Sendable {
    public var plan: PaidPlan
    public var productID: String?
    public var expiresAt: Date?
    public var isTrial: Bool
    /// False for a cancelled subscription that still runs until `expiresAt`.
    public var willRenew: Bool

    public init(
        plan: PaidPlan,
        productID: String? = nil,
        expiresAt: Date? = nil,
        isTrial: Bool = false,
        willRenew: Bool = true
    ) {
        self.plan = plan
        self.productID = productID
        self.expiresAt = expiresAt
        self.isTrial = isTrial
        self.willRenew = willRenew
    }

    public static let free = Entitlement(plan: .free)

    /// Any active entitlement counts as paid: monthly, annual, trial, or lifetime (docs/19-screens.md).
    public var isPaid: Bool { plan != .free }

    /// What happens to a subscription at `expiresAt`, for the Profile plan card.
    public enum Term: Equatable, Sendable {
        case trialEnds(Date), renews(Date), ends(Date)
    }

    /// Nil for free and lifetime.
    public var term: Term? {
        guard plan == .subscription, let expiresAt else { return nil }
        if isTrial { return .trialEnds(expiresAt) }
        return willRenew ? .renews(expiresAt) : .ends(expiresAt)
    }

    /// When a free trial turns into a paid plan. Nil once the trial is cancelled, so nobody is
    /// reminded about a charge that won't come.
    public var trialConvertsAt: Date? { isTrial && willRenew ? expiresAt : nil }

    /// Picks the strongest access among the purchases: lifetime beats any
    /// subscription, and among subscriptions the one that runs longest wins.
    /// Expired and revoked purchases are ignored.
    public static func resolve(_ purchases: [ActivePurchase], now: Date) -> Entitlement {
        let active = purchases.filter { $0.isActive(at: now) }
        if let lifetime = active.first(where: { $0.kind == .lifetime }) {
            return Entitlement(plan: .lifetime, productID: lifetime.productID)
        }
        let longest = active
            .filter { $0.kind == .subscription }
            .max { ($0.expiresAt ?? .distantPast) < ($1.expiresAt ?? .distantPast) }
        guard let subscription = longest else { return .free }
        return Entitlement(
            plan: .subscription,
            productID: subscription.productID,
            expiresAt: subscription.expiresAt,
            isTrial: subscription.isTrial,
            willRenew: subscription.willRenew
        )
    }
}
