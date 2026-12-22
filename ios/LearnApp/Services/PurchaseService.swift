import Foundation
import Models
import Observation
import RevenueCat
import StoreKit

/// Purchases and the `pro` entitlement (docs/09-architecture.md, docs/10-ios-app.md).
///
/// With a RevenueCat key (`REVENUECAT_API_KEY`), RevenueCat handles purchases and
/// `customerInfoStream` drives the entitlement. Without one (local StoreKit testing,
/// CI, previews) it reads `Transaction.currentEntitlements` directly, so the paid
/// experience can be tested against `ios/Config/Products.storekit`.
///
/// The app never credits Sparks: the backend does that from RevenueCat's webhook.
@MainActor
@Observable
final class PurchaseService {
    enum Backend: Equatable { case revenueCat, storeKit }

    private(set) var entitlement: Entitlement
    private(set) var backend: Backend = .storeKit

    var isPaid: Bool { entitlement.isPaid }

    @ObservationIgnored private var listener: Task<Void, Never>?

    init(entitlement: Entitlement = .free) {
        self.entitlement = entitlement
    }

    /// Call once at launch.
    func start(config: AppConfig?) {
        guard listener == nil else { return }
        if let apiKey = config?.revenueCatAPIKey {
            #if DEBUG
            Purchases.logLevel = .info
            #endif
            // Starts anonymous; `identify(userId:)` logs in with the Supabase user id so
            // the webhook can match purchases to learners.
            Purchases.configure(withAPIKey: apiKey)
            backend = .revenueCat
            listener = Task { [weak self] in
                for await info in Purchases.shared.customerInfoStream {
                    self?.apply(info)
                }
            }
        } else {
            backend = .storeKit
            listener = Task { [weak self] in
                await self?.refresh()
                for await update in Transaction.updates {
                    if case .verified(let transaction) = update {
                        await transaction.finish()
                    }
                    await self?.refresh()
                }
            }
        }
    }

    /// Uses the Supabase user id as the RevenueCat app user id (docs/09-architecture.md).
    /// Guests have one too, and linking Apple keeps it, so no aliasing is needed. `nil`
    /// (signed out, deleted) goes back to an anonymous RevenueCat id.
    func identify(userId: String?) async {
        guard backend == .revenueCat, Purchases.isConfigured else { return }
        if let userId {
            guard Purchases.shared.appUserID != userId,
                  let (info, _) = try? await Purchases.shared.logIn(userId)
            else { return }
            apply(info)
        } else if !Purchases.shared.isAnonymous, let info = try? await Purchases.shared.logOut() {
            apply(info)
        }
    }

    /// Re-reads the entitlement, for example when the app returns to the foreground
    /// (a subscription can expire while the app is closed). `ignoringCache` skips RevenueCat's
    /// cached answer, for right after the learner changed their subscription.
    func refresh(ignoringCache: Bool = false) async {
        switch backend {
        case .revenueCat:
            guard Purchases.isConfigured,
                  let info = try? await Purchases.shared.customerInfo(fetchPolicy: ignoringCache ? .fetchCurrent : .default)
            else { return }
            apply(info)
        case .storeKit:
            // Previews and UI tests never call `start` and keep the plan they were given.
            guard listener != nil else { return }
            entitlement = Entitlement.resolve(await Self.storeKitPurchases(), now: .now)
        }
    }

    /// Restores purchases for the current Apple ID. Returns whether the learner is paid afterwards.
    func restore() async throws -> Bool {
        switch backend {
        case .revenueCat:
            apply(try await Purchases.shared.restorePurchases())
        case .storeKit:
            try await AppStore.sync()
            await refresh()
        }
        return isPaid
    }

    func apply(_ info: CustomerInfo) {
        entitlement = Entitlement.resolve(Self.purchases(from: info), now: .now)
    }

    // MARK: - Mapping

    /// The `pro` entitlement from RevenueCat, as an `ActivePurchase`.
    nonisolated static func purchases(from info: CustomerInfo) -> [ActivePurchase] {
        guard let pro = info.entitlements[StoreCatalog.entitlementID], pro.isActive else { return [] }
        let kind = StoreCatalog.Product(rawValue: pro.productIdentifier)?.accessKind
            ?? (pro.expirationDate == nil ? .lifetime : .subscription)
        return [ActivePurchase(
            productID: pro.productIdentifier,
            kind: kind,
            expiresAt: pro.expirationDate,
            isTrial: pro.periodType == .trial,
            willRenew: pro.willRenew
        )]
    }

    /// Verified, paid-access purchases from StoreKit.
    nonisolated static func storeKitPurchases() async -> [ActivePurchase] {
        var purchases: [ActivePurchase] = []
        for await result in Transaction.currentEntitlements {
            guard
                case .verified(let transaction) = result,
                let kind = StoreCatalog.Product(rawValue: transaction.productID)?.accessKind
            else { continue }
            // Unknown (offline, or nothing to renew) counts as renewing, the state every
            // subscription starts in.
            var willRenew = true
            if kind == .subscription, case .verified(let renewal)? = await transaction.subscriptionStatus?.renewalInfo {
                willRenew = renewal.willAutoRenew
            }
            purchases.append(ActivePurchase(
                productID: transaction.productID,
                kind: kind,
                expiresAt: transaction.expirationDate,
                isTrial: transaction.offer?.paymentMode == .freeTrial,
                willRenew: willRenew,
                isRevoked: transaction.revocationDate != nil
            ))
        }
        return purchases
    }
}
