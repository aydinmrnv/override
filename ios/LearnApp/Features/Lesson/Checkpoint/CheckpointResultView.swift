import DesignSystem
import SwiftUI

/// Checkpoint result (docs/19-screens.md, S31), shown inside the lesson cover after the last
/// question. Pass: the score, XP, and for a test out the units marked complete. Fail: the
/// score, the 80% mark, Try again and Back to the path.
struct CheckpointResultView: View {
    let result: CheckpointResult
    let onContinue: () -> Void
    let onRetry: () -> Void

    @State private var hasAppeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                Image(systemName: result.passed ? "flag.fill" : "arrow.counterclockwise")
                    .font(LearnFont.largeTitle)
                    .foregroundStyle(result.passed ? LearnColor.celebration : LearnColor.textSecondary)
                    .accessibilityHidden(true)
                Group {
                    if result.passed {
                        Text("Checkpoint passed")
                    } else {
                        Text("Not this time")
                    }
                }
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                score
                if result.passed {
                    Text("+\(result.xp) XP")
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                }
                if let units = result.testOutUnits {
                    testOutLine(units)
                }
            }
            .multilineTextAlignment(.center)
            .padding(Spacing.screen)
            .padding(.top, Spacing.lg)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { buttons }
        .background(LearnColor.background)
        .haptic(result.passed ? Haptics.Event.success : .impact, trigger: hasAppeared)
        .onAppear { hasAppeared = true }
    }

    private var score: some View {
        Group {
            if result.passed {
                Text("\(result.correct) of \(result.total) (\(result.percent)%)")
            } else {
                Text("\(result.correct) of \(result.total) (\(result.percent)%). You need 80%.")
            }
        }
        .font(LearnFont.body)
        .foregroundStyle(LearnColor.textSecondary)
    }

    private func testOutLine(_ units: ClosedRange<Int>) -> some View {
        Group {
            if units.count == 1 {
                Text("Unit \(units.upperBound) marked complete.")
            } else {
                Text("Units \(units.lowerBound) to \(units.upperBound) marked complete.")
            }
        }
        .font(LearnFont.callout)
        .foregroundStyle(LearnColor.textPrimary)
    }

    private var buttons: some View {
        VStack(spacing: Spacing.xs) {
            if result.passed {
                PrimaryButton("Continue", action: onContinue)
            } else {
                PrimaryButton("Try again", action: onRetry)
                SecondaryButton("Back to the path", action: onContinue)
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.xs)
        .background(LearnColor.background)
    }
}

#Preview("Passed test out") {
    CheckpointResultView(
        result: CheckpointResult(
            correct: 12, total: 13,
            launch: CheckpointLaunch(unitId: "u06", unitNumber: 6, isTestOut: true,
                                     testOutLessonIds: ["u05-l01"], firstTestOutUnit: 5, isRetake: false)
        ),
        onContinue: {}, onRetry: {}
    )
}

#Preview("Failed, dark") {
    CheckpointResultView(result: CheckpointResult(correct: 9, total: 13, launch: nil), onContinue: {}, onRetry: {})
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    CheckpointResultView(result: CheckpointResult(correct: 11, total: 13, launch: nil), onContinue: {}, onRetry: {})
        .dynamicTypeSize(.accessibility5)
}
