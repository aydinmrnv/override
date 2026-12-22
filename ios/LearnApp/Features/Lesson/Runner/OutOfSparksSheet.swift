import Brand
import DesignSystem
import Models
import SwiftUI

/// Out of Sparks (docs/19-screens.md, S43). Medium sheet shown when a live step or a pool
/// item needs more Sparks than the learner has, or a call returns `OUT_OF_SPARKS`.
///
/// It never blocks a lesson: the main button always carries on, with the saved version
/// (live steps) or by skipping the item (pool items). Free learners can open the paywall
/// (trigger `sparks`). Once the balance covers the cost again, for example after a plan
/// purchase and its monthly grant, the main button becomes "Keep going" in live mode.
struct OutOfSparksSheet: View {
    enum Context: Hashable {
        /// A live AI step. Carrying on uses its saved (fallback) version, no Sparks.
        case live
        /// A pool item (Spot the Hallucination, Spot the Bug, Code Review). It has no
        /// fallback, so carrying on skips it: no XP, no heart lost.
        case pool
    }

    let context: Context
    /// What the step costs.
    let cost: Int
    /// Carry on without Sparks: the saved version or skip.
    let onContinueWithout: () -> Void
    /// Carry on in live mode once the balance covers `cost`.
    let onKeepGoing: () -> Void
    /// Opens the Spark store (`SparkStoreView`, S41). Nil hides "Get Sparks".
    var onGetSparks: (() -> Void)?

    /// Optional so previews and tests can show the sheet without these services.
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(SparksStore.self) private var sparks: SparksStore?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showsPaywall = false

    private var isPaid: Bool { purchases?.isPaid ?? false }
    private var canPayNow: Bool {
        guard let balance = sparks?.balance else { return false }
        return balance >= cost
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                VStack(spacing: Spacing.xs) {
                    Image(systemName: canPayNow ? "bolt.fill" : "bolt.slash")
                        .font(LearnFont.largeTitle)
                        .foregroundStyle(canPayNow ? LearnColor.accent : LearnColor.textTertiary)
                        .accessibilityHidden(true)
                    title
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    if !canPayNow {
                        message
                            .font(LearnFont.body)
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                }
                .multilineTextAlignment(.center)

                if !dynamicTypeSize.isAccessibilitySize { mainButton }
                if !canPayNow {
                    if let onGetSparks {
                        SecondaryButton("Get \(Brand.currencyName)", action: onGetSparks)
                    }
                    if !isPaid, purchases != nil {
                        Button {
                            showsPaywall = true
                        } label: {
                            Text("Try \(Brand.appName) \(Brand.paidPlanName)")
                                .font(LearnFont.button)
                                .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(LearnColor.accent)
                    }
                }
            }
            .padding(Spacing.screen)
        }
        .largeTextSheet { mainButton }
        .background(LearnColor.background)
        // Swiping away would leave the step with no way forward.
        .interactiveDismissDisabled()
        .fullScreenCover(isPresented: $showsPaywall) {
            PaywallScreen(trigger: .sparks)
        }
        .onChange(of: isPaid) { _, isPaid in
            // A new plan comes with its monthly grant.
            guard isPaid, let sparks else { return }
            Task { await sparks.refresh() }
        }
    }

    private var title: Text {
        canPayNow
            ? Text("You have \(Brand.currencyName) again.")
            : Text("Out of \(Brand.currencyName)")
    }

    private var message: Text {
        if isPaid, let date = sparks?.allowance?.nextPeriodStart() {
            Text("You've used this month's \(Brand.currencyName). Get a pack or wait for \(date.formatted(.dateTime.month(.wide).day())).")
        } else if isPaid {
            Text("You've used this month's \(Brand.currencyName). Get a pack or wait for next month.")
        } else {
            Text("The AI is out of energy for today. Get more \(Brand.currencyName) or come back tomorrow.")
        }
    }

    /// Always carries on. Pinned to the bottom at accessibility text sizes.
    @ViewBuilder
    private var mainButton: some View {
        if canPayNow {
            PrimaryButton("Keep going", action: onKeepGoing)
        } else {
            switch context {
            case .live: PrimaryButton("Use the saved version", action: onContinueWithout)
            case .pool: PrimaryButton("Skip this one", action: onContinueWithout)
            }
        }
    }
}

#Preview("Live, free") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfSparksSheet(context: .live, cost: 1, onContinueWithout: {}, onKeepGoing: {}, onGetSparks: {})
            .environment(PurchaseService())
            .environment(SparksStore(defaults: UserDefaults(suiteName: "preview.sparks.empty") ?? .standard))
    }
}

#Preview("Dark, pool item") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfSparksSheet(context: .pool, cost: 1, onContinueWithout: {}, onKeepGoing: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    Color.clear.sheet(isPresented: .constant(true)) {
        OutOfSparksSheet(context: .live, cost: 1, onContinueWithout: {}, onKeepGoing: {}, onGetSparks: {})
            .environment(PurchaseService())
    }
    .dynamicTypeSize(.accessibility5)
}
