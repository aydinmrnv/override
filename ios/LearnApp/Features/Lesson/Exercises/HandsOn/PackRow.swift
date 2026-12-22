import DesignSystem
import Grading
import Models
import SwiftUI

/// One thing that can go in: tap to add, tap again to take out. After checking it is no longer a
/// button: it says whether it was in or out, whether that was right, and why.
struct PackRow: View {
    let item: PackContextPayload.Item
    let unit: PackContextPayload.Unit
    let isIncluded: Bool
    let isGraded: Bool
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if isGraded {
            card
                .accessibilityElement(children: .combine)
                .accessibilityValue(outcomeLabel)
        } else {
            Button(action: action) { card }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityValue(isIncluded ? Text("In") : Text("Out"))
                .accessibilityAddTraits(isIncluded ? .isSelected : [])
        }
    }

    private var card: some View {
        content
            .padding(.horizontal, Spacing.card)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
            .background(isIncluded || isGraded ? tint.opacity(OptionCardMetrics.tintOpacity) : LearnColor.surface, in: shape)
            .overlay { shape.strokeBorder(isIncluded || isGraded ? tint : LearnColor.border, lineWidth: Size.borderWidth) }
            .contentShape(shape)
    }

    /// The name gets the full width at accessibility sizes, with the icon and the cost above it.
    @ViewBuilder private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                    statusIcon
                    Spacer(minLength: 0)
                    cost
                }
                details
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
                statusIcon
                details
                cost
            }
        }
    }

    private var statusIcon: some View {
        Image(systemName: icon)
            .font(LearnFont.headline)
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(verbatim: shownTitle)
                .font(unit == .lines ? LearnFont.codeLineNumber : LearnFont.body)
                .strikethrough(unit == .lines && !isIncluded)
                .foregroundStyle(isIncluded || unit == .tokens ? LearnColor.textPrimary : LearnColor.textSecondary)
                .accessibilityLabel(Text(verbatim: item.title))
            if isGraded {
                outcomeLabel
                    .font(LearnFont.footnote.weight(.semibold))
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityHidden(true)
                Text(verbatim: item.why)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            } else if let detail = item.detail {
                Text(verbatim: detail)
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cost: some View {
        Text(verbatim: item.cost.formatted())
            .font(LearnFont.footnote)
            .monospacedDigit()
            .foregroundStyle(LearnColor.textSecondary)
            .lineLimit(1)
            .fixedSize()
    }

    private var shownTitle: String {
        dynamicTypeSize.isAccessibilitySize ? item.title.breakingAtPathSeparators : item.title
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    // MARK: State

    private var outcome: PackOutcome { PackOutcome(item.keep, isIncluded: isIncluded) }

    private var icon: String {
        if isGraded { return outcome.isRight ? "checkmark.circle.fill" : "xmark.circle.fill" }
        return isIncluded ? "checkmark.square.fill" : "square"
    }

    private var tint: Color {
        if isGraded { return outcome.isRight ? LearnColor.success : LearnColor.error }
        return isIncluded ? LearnColor.accent : LearnColor.textTertiary
    }

    private var outcomeLabel: Text {
        let isContext = unit == .tokens
        return switch outcome {
        case .included: isContext ? Text("You packed it") : Text("You kept it")
        case .leftOut: isContext ? Text("You left it out") : Text("You cut it")
        case .missing: isContext ? Text("Left out, was needed") : Text("Cut, was needed")
        case .unwanted: isContext ? Text("Packed, should be out") : Text("Kept, should be cut")
        }
    }
}

nonisolated extension String {
    /// Lets a long file name wrap after a dot or slash ("login.", "test.ts") instead of in the
    /// middle of a word, by adding zero-width spaces there. For display only.
    var breakingAtPathSeparators: String {
        var out = ""
        for (character, next) in zip(self, dropFirst().map(Optional.some) + [nil]) {
            out.append(character)
            if "./".contains(character), next?.isLetter == true { out.append("\u{200B}") }
        }
        return out
    }
}
