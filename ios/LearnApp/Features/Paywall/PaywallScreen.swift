import RevenueCat
import RevenueCatUI
import SwiftUI

/// S40 Paywall (docs/19-screens.md). Present with `fullScreenCover`.
///
/// In production this wraps the RevenueCat Paywall, which is built in the
/// RevenueCat dashboard (copy, plan order, and A/B tests change without an app
/// update). Without a RevenueCat key it shows `StoreKitPaywall`, so purchase,
/// trial, restore, and expiry can be tested with `Products.storekit`.
///
/// Not built yet: offering choice (`founding` vs `standard`) from
/// `GET /founding-remaining`, the founding spots strip, and analytics.
struct PaywallScreen: View {
    let trigger: PaywallTrigger

    @Environment(PurchaseService.self) private var purchases
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        switch purchases.backend {
        case .revenueCat:
            PaywallView(displayCloseButton: true)
                .onPurchaseCompleted { info in
                    purchases.apply(info)
                    dismiss()
                }
                .onRestoreCompleted { info in
                    purchases.apply(info)
                    if purchases.isPaid { dismiss() }
                }
        case .storeKit:
            StoreKitPaywall(trigger: trigger)
        }
    }
}
