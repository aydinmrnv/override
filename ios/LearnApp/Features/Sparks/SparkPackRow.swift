import Brand
import DesignSystem
import SwiftUI

/// One pack row in the Spark store: amount and a price button (docs/19-screens.md S41).
struct SparkPackRow: View {
    let pack: SparkPack
    let isPurchasing: Bool
    let isDisabled: Bool
    let onBuy: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // Side by side, the amount and the price would break mid-word.
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    amount
                    // Disabled while buying, so the button is grey and the spinner keeps its own color.
                    Button(action: onBuy) { price(spinner: LearnColor.textTertiary) }
                        .buttonStyle(.learnPrimary)
                        .modifier(buyButton)
                }
            } else {
                HStack(spacing: Spacing.sm) {
                    amount
                    Spacer(minLength: Spacing.xs)
                    Button(action: onBuy) {
                        price(spinner: LearnColor.textOnAccent)
                            .font(LearnFont.button)
                            .foregroundStyle(LearnColor.textOnAccent)
                            .padding(.horizontal, Spacing.sm)
                            .frame(minWidth: Size.minTouchTarget * 2, minHeight: Size.minTouchTarget)
                            .background(LearnColor.accent, in: Capsule())
                            .opacity(isDisabled && !isPurchasing ? Opacity.disabled : 1)
                    }
                    .buttonStyle(.plain)
                    .modifier(buyButton)
                }
            }
        }
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
    }

    private var amount: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "bolt.fill")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text("\(pack.sparks.formatted()) \(Brand.currencyName(for: pack.sparks))")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
        }
    }

    /// Always one line: long prices in other currencies shrink instead of breaking.
    private func price(spinner: Color) -> some View {
        ZStack {
            Text(pack.displayPrice)
                .lineLimit(1)
                .minimumScaleFactor(PackRowMetrics.minimumPriceScale)
                .opacity(isPurchasing ? 0 : 1)
            if isPurchasing { ProgressView().tint(spinner) }
        }
    }

    private var buyButton: BuyButton { BuyButton(pack: pack, isDisabled: isDisabled) }
}

private enum PackRowMetrics {
    static let minimumPriceScale: CGFloat = 0.5
}

/// What both layouts of the price button share.
private struct BuyButton: ViewModifier {
    let pack: SparkPack
    let isDisabled: Bool

    func body(content: Content) -> some View {
        content
            .disabled(isDisabled)
            .accessibilityLabel(Text("Buy \(pack.sparks.formatted()) \(Brand.currencyName(for: pack.sparks)) for \(pack.displayPrice)"))
    }
}

/// Loading placeholder with the same height as a pack row.
struct SparkPackSkeletonRow: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
            .fill(LearnColor.surface)
            .frame(height: Size.minTouchTarget + Spacing.card * 2)
            .accessibilityHidden(true)
    }
}

#Preview("Rows") {
    VStack(spacing: Spacing.sm) {
        SparkPackRow(pack: SparkPack(id: "a", sparks: 150, displayPrice: "$0.99"), isPurchasing: false, isDisabled: false) {}
        SparkPackRow(pack: SparkPack(id: "b", sparks: 1_500, displayPrice: "$6.99"), isPurchasing: true, isDisabled: true) {}
        SparkPackSkeletonRow()
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}

#Preview("Dark, largest Dynamic Type") {
    SparkPackRow(pack: SparkPack(id: "a", sparks: 500, displayPrice: "$2.99"), isPurchasing: false, isDisabled: false) {}
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
