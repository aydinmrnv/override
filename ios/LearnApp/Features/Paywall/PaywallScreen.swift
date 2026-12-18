import DesignSystem
import RevenueCat
import RevenueCatUI
import SwiftUI

/// S40 Paywall (docs/19-screens.md). Present with `fullScreenCover`, or push it as the
/// last onboarding step (S6) by passing `onContinueFree`.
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
    /// Onboarding only: shows "Continue for free" instead of a close button and is
    /// called on any exit, purchase included.
    var onContinueFree: (() -> Void)?

    @Environment(PurchaseService.self) private var purchases
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analytics) private var analytics
    /// A purchase can report through more than one callback; finish once.
    @State private var finished = false

    init(trigger: PaywallTrigger, onContinueFree: (() -> Void)? = nil) {
        self.trigger = trigger
        self.onContinueFree = onContinueFree
    }

    var body: some View {
        content
            .safeAreaInset(edge: .bottom) {
                if let onContinueFree {
                    SecondaryButton("Continue for free", action: finish)
                        .padding(.horizontal, Spacing.screen)
                        .padding(.vertical, Spacing.sm)
                        .background(LearnColor.background)
                }
            }
            // Never shown to paid learners: a purchase or restore closes it.
            .onChange(of: purchases.isPaid) { _, isPaid in
                if isPaid {
                    let entitlement = purchases.entitlement
                    analytics.track(.purchase(productId: entitlement.productID ?? "unknown", isTrial: entitlement.isTrial))
                    finish()
                }
            }
            .onAppear { analytics.track(.paywallView(trigger: trigger.rawValue)) }
    }

    @ViewBuilder
    private var content: some View {
        switch purchases.backend {
        case .revenueCat:
            PaywallView(displayCloseButton: onContinueFree == nil)
                .onPurchaseCompleted { info in
                    purchases.apply(info)
                    finish()
                }
                .onRestoreCompleted { info in
                    purchases.apply(info)
                    if purchases.isPaid { finish() }
                }
        case .storeKit:
            StoreKitPaywall(trigger: trigger, showsCloseButton: onContinueFree == nil, onFinish: finish)
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        if let onContinueFree {
            onContinueFree()
        } else {
            dismiss()
        }
    }
}
