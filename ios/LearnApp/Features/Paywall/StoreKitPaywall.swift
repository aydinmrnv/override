import Brand
import DesignSystem
import StoreKit
import SwiftUI

/// Native StoreKit paywall used when RevenueCat is not configured
/// (local StoreKit testing and development builds). Same plans and rules:
/// annual first, trial terms and renewal price shown by the system, Restore,
/// close button always visible.
struct StoreKitPaywall: View {
    let trigger: PaywallTrigger
    /// Hidden in onboarding, where "Continue for free" is the way out.
    var showsCloseButton = true
    /// Called after a purchase that made the learner paid.
    var onFinish: () -> Void = {}

    @Environment(PurchaseService.self) private var purchases
    private let config = AppConfig.load()

    var body: some View {
        SubscriptionStoreView(productIDs: StoreCatalog.subscriptionIDs) {
            PaywallHeader(trigger: trigger)
        }
        .subscriptionStoreControlStyle(.prominentPicker)
        .storeButton(.visible, for: .restorePurchases)
        .storeButton(showsCloseButton ? .visible : .hidden, for: .cancellation)
        .modifier(PolicyLinks(config: config))
        .onInAppPurchaseCompletion { _, result in
            if case .success(.success(let verification)) = result,
               case .verified(let transaction) = verification {
                await transaction.finish()
            }
            await purchases.refresh()
            if purchases.isPaid { onFinish() }
        }
        .tint(LearnColor.accent)
        .background(LearnColor.background)
    }
}

/// Terms and Privacy links (App Store paywall rule). Terms is always shown: our page
/// from `WEBSITE_BASE_URL`, or Apple's standard EULA while that is empty. Privacy needs
/// the website, so it shows once `WEBSITE_BASE_URL` is set (required before review).
private struct PolicyLinks: ViewModifier {
    let config: AppConfig?

    func body(content: Content) -> some View {
        let terms = content.subscriptionStorePolicyDestination(
            url: AppConfig.paywallTermsURL(for: config),
            for: .termsOfService
        )
        if let privacy = config?.privacyURL {
            terms.subscriptionStorePolicyDestination(url: privacy, for: .privacyPolicy)
        } else {
            terms
        }
    }
}

/// Headline, trigger subline, and benefits (docs/19-screens.md S40).
private struct PaywallHeader: View {
    let trigger: PaywallTrigger

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("\(Brand.appName) \(Brand.paidPlanName)")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subline {
                subline
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            VStack(alignment: .leading, spacing: Spacing.sm) {
                benefit("heart.fill", Text("Unlimited hearts"))
                benefit("bolt.fill", Text("\(Self.monthlySparks) \(Brand.currencyName(for: Self.monthlySparks)) a month for live AI"))
                benefit("crown.fill", Text("Boss levels for every unit"))
                benefit("snowflake", Text("2 streak freezes a month and early access to new units"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.screen)
    }

    private static let monthlySparks = 1_500

    private var subline: Text? {
        switch trigger {
        case .hearts: Text("Out of hearts? Keep going with unlimited hearts.")
        case .sparks: Text("Get \(Self.monthlySparks) \(Brand.currencyName(for: Self.monthlySparks)) every month for live AI.")
        case .boss: Text("Finish the boss level and every one after it.")
        case .earlyAccess: Text("Play new units up to 2 weeks early.")
        case .archive: Text("Replay every past \(Brand.dailyPuzzleName).")
        case .onboarding, .settings, .profile: nil
        }
    }

    private func benefit(_ systemImage: String, _ label: Text) -> some View {
        Label {
            label
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(LearnColor.accent)
        }
    }
}

#Preview("Light") {
    StoreKitPaywall(trigger: .hearts).environment(PurchaseService())
}

#Preview("Dark") {
    StoreKitPaywall(trigger: .sparks).environment(PurchaseService()).preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    StoreKitPaywall(trigger: .profile).environment(PurchaseService()).dynamicTypeSize(.accessibility5)
}
