import DesignSystem
import SwiftUI

/// Whether a picked chip was right, after checking.
enum PickOutcome { case correct, incorrect }

/// A row of content text with a menu to choose its chip. Shows a result icon after checking,
/// never color alone.
struct PickerRow<MenuContent: View>: View {
    let text: String
    let choiceLabel: String?
    let placeholder: Text
    let outcome: PickOutcome?
    @ViewBuilder let menu: MenuContent

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(verbatim: text)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let outcome {
                    Image(systemName: outcome == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(outcome == .correct ? LearnColor.success : LearnColor.error)
                        .accessibilityLabel(outcome == .correct ? Text("Correct") : Text("Incorrect"))
                }
            }
            Menu {
                menu
            } label: {
                HStack(spacing: Spacing.xxs) {
                    if let choiceLabel {
                        Text(verbatim: choiceLabel)
                    } else {
                        placeholder
                    }
                    Image(systemName: "chevron.up.chevron.down")
                        .accessibilityHidden(true)
                }
                .font(LearnFont.callout.weight(.semibold))
                .foregroundStyle(LearnColor.accent)
                .frame(minHeight: Size.minTouchTarget)
            }
        }
        .padding(.horizontal, Spacing.card)
        .padding(.vertical, Spacing.xs)
        .background(LearnColor.surfaceElevated, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
    }
}
