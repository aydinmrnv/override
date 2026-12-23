import DesignSystem
import SwiftUI

/// Lesson header on the dark stage (docs/19-screens.md, S13): close button, a bar with one part
/// for each step, and hearts.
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
                    // The same color as `CloseButton` on other screens.
                    .foregroundStyle(LearnColor.textPrimary)
                    .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Quit lesson"))

            bar
                .animation(reduceMotion ? nil : .easeOut(duration: Motion.quick), value: completedSteps)
                // The bar is a thin line. VoiceOver gets a full size target to land on.
                .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                .contentShape(.accessibility, Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.updatesFrequently)
                .accessibilityLabel(Text("Lesson progress"))
                .accessibilityValue(Text("Step \(currentStep) of \(totalSteps)"))

            if let hearts {
                StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts left"))
            }
        }
        .padding(.leading, Spacing.xs)
        .padding(.trailing, Spacing.screen)
        .padding(.vertical, Spacing.xxs)
        .statPillOnHero()
        .onStage()
        .background { LearnColor.stage.ignoresSafeArea(edges: .top) }
    }

    /// One part for each step: full when done, half lit for the one on screen.
    private var bar: some View {
        HStack(spacing: Spacing.xxs) {
            ForEach(0..<max(totalSteps, 1), id: \.self) { step in
                Capsule()
                    .fill(LearnColor.textPrimary.opacity(opacity(of: step)))
                    .frame(height: Size.progressBar)
            }
        }
    }

    private func opacity(of step: Int) -> Double {
        if step < completedSteps { return 1 }
        return step == currentStep - 1 ? Opacity.current : Opacity.track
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
