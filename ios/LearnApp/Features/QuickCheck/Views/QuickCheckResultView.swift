import DesignSystem
import Models
import SwiftUI

/// Quick check result (docs/19-screens.md, S55), shown inside the lesson cover after the last item.
/// No celebration beyond the success haptic on a pass: it is a placement step, not a win.
struct QuickCheckResultView: View {
    let outcome: QuickCheckOutcome
    let unitNumber: Int
    /// Pass: closes the cover. Fail: "Back to the path".
    let onClose: () -> Void
    /// Fail: "Play Unit {n}". Closes the cover and opens the unit's first lesson.
    let onPlayUnit: () -> Void

    @AccessibilityFocusState private var titleFocused: Bool
    @State private var hasAppeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                header
                Text(scoreLine)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                if outcome.passed {
                    Text("You can still play its lessons any time.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                } else if !outcome.missedConcepts.isEmpty {
                    Text("To review: \(QuickCheckCopy.conceptList(outcome.missedConcepts))")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(Spacing.screen)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { buttons }
        .background(LearnColor.background)
        .haptic(.success, trigger: hasAppeared && outcome.passed)
        .onAppear {
            guard !hasAppeared else { return }
            hasAppeared = true
            titleFocused = true
            AccessibilityNotification.Announcement(announcement).post()
        }
    }

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: outcome.passed ? "checkmark.circle.fill" : "arrow.uturn.backward.circle")
                .font(LearnFont.largeTitle)
                .foregroundStyle(outcome.passed ? LearnColor.success : LearnColor.textSecondary)
                .accessibilityHidden(true)
            Text(title)
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
        }
        .padding(.top, Spacing.lg)
    }

    @ViewBuilder
    private var buttons: some View {
        VStack(spacing: Spacing.xs) {
            if outcome.passed {
                PrimaryButton("Continue", action: onClose)
            } else {
                PrimaryButton("Play Unit \(unitNumber)", action: onPlayUnit)
                SecondaryButton("Back to the path", action: onClose)
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.xs)
        .background(LearnColor.background)
    }

    private var title: LocalizedStringResource {
        outcome.passed ? "Unit \(unitNumber) skipped" : "Not quite"
    }

    private var scoreLine: LocalizedStringResource {
        outcome.passed
            ? "\(outcome.correct) of \(outcome.total) correct."
            : "\(outcome.correct) of \(outcome.total) correct. You need \(QuickCheck.correctToPass) to skip."
    }

    /// "Unit 2 skipped. 4 of 5 correct." or "Not quite. 3 of 5 correct. You need 4 to skip."
    private var announcement: String {
        "\(String(localized: title)) \(String(localized: scoreLine))"
    }
}

#Preview("Pass") {
    QuickCheckResultView(
        outcome: QuickCheckOutcome(unitId: "u01", answers: QuickCheckResultPreview.answers(correct: 4)),
        unitNumber: 1, onClose: {}, onPlayUnit: {}
    )
}

#Preview("Fail, dark") {
    QuickCheckResultView(
        outcome: QuickCheckOutcome(unitId: "u01", answers: QuickCheckResultPreview.answers(correct: 3)),
        unitNumber: 1, onClose: {}, onPlayUnit: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Fail, largest Dynamic Type") {
    QuickCheckResultView(
        outcome: QuickCheckOutcome(unitId: "u01", answers: QuickCheckResultPreview.answers(correct: 2)),
        unitNumber: 1, onClose: {}, onPlayUnit: {}
    )
    .dynamicTypeSize(.accessibility5)
}

private enum QuickCheckResultPreview {
    static func answers(correct: Int) -> [(exercise: Exercise, isCorrect: Bool)] {
        let exercise = Exercise.predictOutput(ExercisePreviewData.predictOutput)
        return (0..<QuickCheck.itemCount).map { (exercise: exercise, isCorrect: $0 < correct) }
    }
}
