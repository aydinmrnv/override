import Brand
import DesignSystem
import SwiftUI

/// One pack row in the Spark store: amount and a price button (docs/19-screens.md S41).
struct SparkPackRow: View {
    let pack: SparkPack
    let isPurchasing: Bool
    let isDisabled: Bool
    let onBuy: () -> Void

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: "bolt.fill")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text("\(pack.sparks.formatted()) \(Brand.currencyName(for: pack.sparks))")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
            Spacer(minLength: Spacing.xs)
            Button(action: onBuy) {
                ZStack {
                    Text(pack.displayPrice).opacity(isPurchasing ? 0 : 1)
                    if isPurchasing { ProgressView().tint(LearnColor.textOnAccent) }
                }
                .font(LearnFont.button)
                .foregroundStyle(LearnColor.textOnAccent)
                .padding(.horizontal, Spacing.sm)
                .frame(minWidth: Size.minTouchTarget * 2, minHeight: Size.minTouchTarget)
                .background(LearnColor.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .opacity(isDisabled && !isPurchasing ? Opacity.disabled : 1)
            .accessibilityLabel(Text("Buy \(pack.sparks.formatted()) \(Brand.currencyName(for: pack.sparks)) for \(pack.displayPrice)"))
        }
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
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
