import DesignSystem
import SwiftUI

/// Whether a picked chip was right, after checking.
enum PickOutcome { case correct, incorrect }

/// A prompt slot that opens a menu to choose its chip. The whole card is the button. After
/// checking it is plain content with a result icon, never color alone.
struct PickerRow<MenuContent: View>: View {
    let text: String
    let choiceLabel: String?
    let isRequired: Bool
    let isGraded: Bool
    let outcome: PickOutcome?
    @ViewBuilder let menu: MenuContent

    var body: some View {
        Group {
            if isGraded {
                card.accessibilityElement(children: .ignore)
            } else {
                Menu { menu } label: { card }
                    .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(Text("\(text) slot"))
        .accessibilityValue(Text(verbatim: spokenState))
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Text(verbatim: text)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                Spacer(minLength: 0)
                if let outcome {
                    Image(systemName: outcome == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(outcome == .correct ? LearnColor.success : LearnColor.error)
                }
            }
            HStack(spacing: Spacing.xxs) {
                if let choiceLabel {
                    Text(verbatim: choiceLabel)
                } else {
                    isRequired ? Text("Choose") : Text("Optional")
                }
                if !isGraded { Image(systemName: "chevron.up.chevron.down") }
            }
            .font(LearnFont.callout.weight(.semibold))
            .foregroundStyle(isGraded ? LearnColor.textPrimary : LearnColor.accent)
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Spacing.card)
        .padding(.vertical, Spacing.sm)
        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
        .background(LearnColor.surfaceElevated, in: shape)
        .overlay(shape.strokeBorder(LearnColor.border, lineWidth: Size.borderWidth))
        .contentShape(shape)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    /// "empty, needed", or "filled with for my manager, Correct" once checked.
    private var spokenState: String {
        var state: String
        if let choiceLabel {
            state = String(localized: "filled with \(choiceLabel)", comment: "VoiceOver: a prompt slot and the chip in it.")
        } else if isRequired {
            state = String(localized: "empty, needed", comment: "VoiceOver: a prompt slot that must be filled.")
        } else {
            state = String(localized: "empty, optional", comment: "VoiceOver: a prompt slot that can stay empty.")
        }
        if let outcome {
            state += ", " + (outcome == .correct ? String(localized: "Correct") : String(localized: "Incorrect"))
        }
        return state
    }
}
