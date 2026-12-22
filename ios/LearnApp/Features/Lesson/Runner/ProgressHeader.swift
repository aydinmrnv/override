import DesignSystem
import SwiftUI

/// Lesson header (docs/19-screens.md, S13): close button, progress bar, and hearts.
/// Hearts are hidden when `hearts` is `nil` (paid, replay, review).
struct ProgressHeader: View {
    let completedSteps: Int
    let totalSteps: Int
    /// The step on screen, one-based, for VoiceOver ("Step 4 of 12").
    let currentStep: Int
    let hearts: Int?
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textSecondary)
                    .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Quit lesson"))

            ProgressView(value: fraction)
                .tint(LearnColor.accent)
                .animation(reduceMotion ? nil : .easeOut(duration: Motion.quick), value: fraction)
                // As tall as the row, so VoiceOver has a full-size element to land on.
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Lesson progress"))
                .accessibilityValue(Text("Step \(currentStep) of \(totalSteps)"))

            if let hearts {
                StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts left"))
            }
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.vertical, Spacing.xxs)
        .background(LearnColor.background)
    }

    private var fraction: Double {
        totalSteps > 0 ? min(1, Double(completedSteps) / Double(totalSteps)) : 0
    }
}

#Preview("Light") {
    ProgressHeader(completedSteps: 3, totalSteps: 8, currentStep: 4, hearts: 4) {}
}

#Preview("Dark") {
    ProgressHeader(completedSteps: 3, totalSteps: 8, currentStep: 4, hearts: nil) {}
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ProgressHeader(completedSteps: 3, totalSteps: 8, currentStep: 4, hearts: 2) {}
        .dynamicTypeSize(.accessibility5)
}
