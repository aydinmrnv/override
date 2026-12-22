import DesignSystem
import SwiftUI

/// One stat: icon, big value, label, and optional detail lines. One VoiceOver element. Used by
/// lesson complete and the streak milestone.
struct StatTile<Value: View, Detail: View>: View {
    let systemImage: String
    let tint: Color
    let label: Text
    let accessibilityLabel: Text
    @ViewBuilder let value: Value
    @ViewBuilder let detail: Detail

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: systemImage)
                .font(LearnFont.headline)
                .foregroundStyle(tint)
            value
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
            label
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
            detail
                .font(LearnFont.caption)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }
}
