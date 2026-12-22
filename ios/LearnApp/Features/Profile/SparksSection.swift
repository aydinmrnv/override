import Brand
import DesignSystem
import Models
import SwiftUI

/// Profile Sparks card (docs/19-screens.md, S38 item 4): balance, allowance, and "Get more".
struct SparksSection: View {
    @Environment(SparksStore.self) private var sparks: SparksStore?
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    /// Opens `SparkStoreView`.
    let onGetMore: () -> Void

    var body: some View {
        if let sparks {
            Section {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                        Image(systemName: "bolt.fill")
                            .foregroundStyle(LearnColor.accent)
                            .accessibilityHidden(true)
                        balanceText(sparks.balance)
                            .foregroundStyle(LearnColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(LearnFont.headline)
                    allowanceText(sparks.allowance)
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    SecondaryButton("Get more", action: onGetMore)
                        .accessibilityLabel(Text("Get more \(Brand.currencyName)"))
                }
                .padding(.vertical, Spacing.xs)
            } header: {
                Text(verbatim: Brand.currencyName)
            }
            .listRowBackground(LearnColor.surface)
        }
    }

    /// An unknown balance never reads as 0, which would look used up.
    private func balanceText(_ balance: Int?) -> Text {
        if let balance {
            Text("\(balance.formatted()) \(Brand.currencyName(for: balance))")
        } else {
            Text("Balance unavailable")
        }
    }

    private func allowanceText(_ allowance: SparkAllowance?) -> Text {
        guard purchases?.isPaid == true else {
            return Text("Free \(Brand.currencyName) refill to 10 every day.")
        }
        let monthly = SparkStoreView.monthlySparks.formatted()
        guard let allowance, allowance.kind == .monthly, let next = allowance.nextPeriodStart() else {
            return Text("\(monthly) \(Brand.currencyName) every month.")
        }
        return Text("\(monthly) \(Brand.currencyName) every month. Next grant \(next, format: .dateTime.month().day()).")
    }
}

#Preview("Light") {
    List { SparksSection {} }.environment(SparksStore()).environment(PurchaseService())
}

#Preview("Dark") {
    List { SparksSection {} }
        .environment(SparksStore())
        .environment(PurchaseService())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    List { SparksSection {} }
        .environment(SparksStore())
        .environment(PurchaseService())
        .dynamicTypeSize(.accessibility5)
}
