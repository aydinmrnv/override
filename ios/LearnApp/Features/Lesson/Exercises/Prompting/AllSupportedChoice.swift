import DesignSystem
import SwiftUI

/// "All supported": the answer when the AI made nothing up. It is the learner's verdict, not one
/// of the AI's claims, so it is a centered accent button instead of another card. After checking
/// it shows the same result colors and icons as the claims.
struct AllSupportedChoice: View {
    let status: OptionCard.Status
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text("All supported")
                    .foregroundStyle(isGraded ? LearnColor.textPrimary : LearnColor.accent)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
            .font(LearnFont.button)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            .background(status == .idle ? Color.clear : tint.opacity(OptionCardMetrics.tintOpacity), in: shape)
            .overlay {
                shape.strokeBorder(
                    status == .idle ? LearnColor.border : tint,
                    lineWidth: status == .idle ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(status == .selected ? .isSelected : [])
        .accessibilityValue(value)
    }

    private var isGraded: Bool { status == .correct || status == .incorrect }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    private var tint: Color {
        switch status {
        case .idle, .selected: LearnColor.accent
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        }
    }

    private var icon: String {
        switch status {
        case .idle: "circle"
        case .selected, .correct: "checkmark.circle.fill"
        case .incorrect: "xmark.circle.fill"
        }
    }

    private var value: Text {
        switch status {
        case .idle, .selected: Text(verbatim: "")
        case .correct: Text("Correct")
        case .incorrect: Text("Incorrect")
        }
    }
}

#Preview("States") {
    VStack(spacing: Spacing.sm) {
        AllSupportedChoice(status: .idle) {}
        AllSupportedChoice(status: .selected) {}
        AllSupportedChoice(status: .correct) {}
        AllSupportedChoice(status: .incorrect) {}
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}

#Preview("Dark, largest type") {
    AllSupportedChoice(status: .selected) {}
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
