import DesignSystem
import Models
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
/// The offering follows `GET /founding-remaining` (`FoundingStore`): `founding` while spots
/// remain, with the spots strip on top, then `standard`. With no count (offline) it shows
/// the dashboard's current offering and no strip.
struct PaywallScreen: View {
    let trigger: PaywallTrigger
    /// Onboarding only: shows "Continue for free" instead of a close button and is
    /// called on any exit, purchase included.
    var onContinueFree: (() -> Void)?

    @Environment(PurchaseService.self) private var purchases
    @Environment(FoundingStore.self) private var founding
    @Environment(\.dismiss) private var dismiss
    @Environment(\.analytics) private var analytics
    /// The RevenueCat offering to show, picked once per presentation.
    @State private var offering: Offering?
    @State private var offeringReady = false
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
            Group {
                if offeringReady {
                    revenueCatPaywall
                        .onPurchaseCompleted { info in
                            purchases.apply(info)
                            finish()
                        }
                        .onRestoreCompleted { info in
                            purchases.apply(info)
                            if purchases.isPaid { finish() }
                        }
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(LearnColor.background)
                }
            }
            .safeAreaInset(edge: .top) {
                if offeringReady, offering?.identifier == StoreCatalog.Offering.founding,
                   let spots = founding.spots, spots.isOfferLive {
                    FoundingSpotsStrip(spots: spots)
                }
            }
            .task {
                await founding.refresh()
                offering = await Self.offering(for: founding.offeringChoice)
                offeringReady = true
            }
        case .storeKit:
            StoreKitPaywall(trigger: trigger, showsCloseButton: onContinueFree == nil, onFinish: finish)
        }
    }

    /// The chosen offering's paywall, or the dashboard's current one.
    @ViewBuilder
    private var revenueCatPaywall: some View {
        if let offering {
            PaywallView(offering: offering, displayCloseButton: onContinueFree == nil)
        } else {
            PaywallView(displayCloseButton: onContinueFree == nil)
        }
    }

    /// The offering for the choice, or nil for the dashboard's current one (also when the
    /// named offering is missing, so a dashboard mistake never blanks the paywall).
    private static func offering(for choice: PaywallOfferingChoice) async -> Offering? {
        let id: String
        switch choice {
        case .founding: id = StoreCatalog.Offering.founding
        case .standard: id = StoreCatalog.Offering.standard
        case .current: return nil
        }
        return try? await Purchases.shared.offerings().all[id]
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
