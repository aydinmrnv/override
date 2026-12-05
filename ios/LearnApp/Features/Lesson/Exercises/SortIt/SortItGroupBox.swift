import DesignSystem
import SwiftUI

/// One labeled group of a Sort It exercise (docs/05-exercise-types.md, Sort It). Tapping the
/// box places the selected item here. VoiceOver reads the label and count ("Backend, 2 items").
struct SortItGroupBox<Chips: View>: View {
    let label: String
    let count: Int
    /// An item is selected and can be placed here.
    let canPlace: Bool
    let onPlace: () -> Void
    @ViewBuilder let chips: Chips

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Button(action: onPlace) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Text(verbatim: label)
                        .font(LearnFont.headline)
                        .foregroundStyle(LearnColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: Spacing.xs)
                    Text(count, format: .number)
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(
                "\(label), ^[\(count) item](inflect: true)",
                comment: "Sort It: VoiceOver label of a group, for example Backend, 2 items."
            ))
            .accessibilityHint(canPlace ? Text("Places the selected item here.", comment: "Sort It: VoiceOver hint on a group while an item is selected.") : Text(verbatim: ""))
            chips
            if canPlace && count == 0 {
                Text("Tap to place here", comment: "Sort It: shown in an empty group while an item is selected.")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(LearnColor.surface, in: shape)
        .overlay {
            shape.strokeBorder(
                canPlace ? LearnColor.accent : LearnColor.border,
                lineWidth: canPlace ? OptionCardMetrics.emphasisBorderWidth : Size.borderWidth
            )
        }
        .contentShape(shape)
        .onTapGesture { if canPlace { onPlace() } }
        .accessibilityElement(children: .contain)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }
}
