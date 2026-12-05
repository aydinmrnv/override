import DesignSystem
import SwiftUI

/// One Sort It item (docs/05-exercise-types.md, Sort It). Only shows state: where an item
/// goes and whether it is right is decided by the exercise view and grading.
struct SortItChip: View {
    enum Status: Hashable {
        /// Not selected, not checked.
        case idle
        /// Picked up, waiting for a group (accent outline).
        case selected
        /// In its correct group, after checking.
        case correct
        /// In the wrong group, after checking. Holds the group it belongs in.
        case misplaced(belongsIn: String)
    }

    let text: String
    let status: Status
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Text(verbatim: text)
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(LearnFont.headline)
                            .foregroundStyle(tint)
                    }
                }
                if case .misplaced(let group) = status {
                    Text("Belongs in \(group)", comment: "Sort It: under a misplaced item after checking. The value is a group label, for example Backend.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget, alignment: .leading)
            .background(background, in: shape)
            .overlay { shape.strokeBorder(tint, lineWidth: borderWidth) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: status)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
    }

    private var tint: Color {
        switch status {
        case .idle: LearnColor.border
        case .selected: LearnColor.accent
        case .correct: LearnColor.success
        case .misplaced: LearnColor.error
        }
    }

    private var systemImage: String? {
        switch status {
        case .idle, .selected: nil
        case .correct: "checkmark.circle.fill"
        case .misplaced: "xmark.circle.fill"
        }
    }

    private var background: Color {
        status == .idle ? LearnColor.surfaceElevated : tint.opacity(OptionCardMetrics.tintOpacity)
    }

    private var borderWidth: CGFloat {
        status == .idle ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth
    }
}
