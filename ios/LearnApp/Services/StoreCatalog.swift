import Models

/// Every product id, offering id, and the entitlement id, in one place
/// (docs/19-screens.md, Money: owned by `PurchaseService`).
///
/// These ids must match App Store Connect, the RevenueCat dashboard, and
/// `ios/Config/Products.storekit`. Ids are neutral (bundle id prefix, never the
/// product name), so they survive a rename.
nonisolated enum StoreCatalog {
    /// The single RevenueCat entitlement every paid product unlocks.
    static let entitlementID = "pro"

    /// RevenueCat offerings: `founding` while founding spots remain, then `standard`.
    nonisolated enum Offering {
        static let founding = "founding"
        static let standard = "standard"
    }

    nonisolated enum Product: String, CaseIterable, Sendable {
        case monthly = "one.nullstack.learn.pro.monthly"
        case annual = "one.nullstack.learn.pro.annual"
        case foundingLifetime = "one.nullstack.learn.pro.lifetime.founding"
        case lifetime = "one.nullstack.learn.pro.lifetime"
        case sparks150 = "one.nullstack.learn.sparks.150"
        case sparks500 = "one.nullstack.learn.sparks.500"
        case sparks1500 = "one.nullstack.learn.sparks.1500"

        /// How this product grants paid access. Nil for Spark packs, which grant none.
        var accessKind: ActivePurchase.Kind? {
            switch self {
            case .monthly, .annual: .subscription
            case .foundingLifetime, .lifetime: .lifetime
            case .sparks150, .sparks500, .sparks1500: nil
            }
        }
    }

    /// Spark packs (consumables), smallest first.
    static let sparkPackIDs = [Product.sparks150.rawValue, Product.sparks500.rawValue, Product.sparks1500.rawValue]

    /// Sparks a pack credits (the backend credits them from the webhook; this is for display).
    static func sparks(forPack id: String) -> Int? {
        switch Product(rawValue: id) {
        case .sparks150: 150
        case .sparks500: 500
        case .sparks1500: 1_500
        default: nil
        }
    }

    /// Auto-renewable plans, annual first (the main plan on the paywall).
    static let subscriptionIDs = [Product.annual.rawValue, Product.monthly.rawValue]
}
