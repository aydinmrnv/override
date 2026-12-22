import DesignSystem
import SwiftUI

/// Checkpoint result (docs/19-screens.md, S31), shown inside the lesson cover after the last
/// question. Pass: one celebration (sparkles and the XP ticking up, under 2 seconds, a tap
/// skips it), the score and XP as tiles, and for a test out the units marked complete. Fail:
/// the score, the 80% mark, the lessons to go back to, Try again and Back to the path.
struct CheckpointResultView: View {
    let result: CheckpointResult
    let onContinue: () -> Void
    let onRetry: () -> Void
    /// Opens a lesson from `result.missedLessons` as a replay.
    let onReplay: (String) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var hasAppeared = false
    @State private var displayedXP: Double = 0
    @State private var isCelebrating = false
    /// Set by a tap during the celebration. The tiles take it as their identity, which drops
    /// the running count-up.
    @State private var isSkipped = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                header
                if result.passed {
                    tiles.id(isSkipped)
                } else {
                    Text("\(result.correct) of \(result.total) (\(result.percent)%). You need 80%.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                if let units = result.testOutUnits {
                    testOutCard(units)
                }
                if !result.missedLessons.isEmpty {
                    CheckpointMissedLessons(lessons: result.missedLessons, onReplay: onReplay)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(Spacing.screen)
        }
        // Centered when it fits, scrolled from the top when it does not.
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) { buttons }
        .contentShape(Rectangle())
        .onTapGesture { skipCelebration() }
        .background(LearnColor.background)
        .haptic(result.passed ? Haptics.Event.success : .impact, trigger: hasAppeared)
        .onAppear(perform: appear)
        .task(id: hasAppeared) {
            guard hasAppeared else { return }
            try? await Task.sleep(for: .seconds(CelebrationTiming.total))
            isCelebrating = false
        }
    }

    private var header: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: result.passed ? "flag.fill" : "arrow.counterclockwise")
                .font(LearnFont.largeTitle)
                .imageScale(.large)
                .foregroundStyle(result.passed ? LearnColor.celebration : LearnColor.textSecondary)
                .background { CelebrationBurst(isActive: isCelebrating) }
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
            .accessibilityAddTraits(.isHeader)
        }
    }

    private var tiles: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.xs))
        return layout {
            StatTile(
                systemImage: "target",
                tint: LearnColor.success,
                label: Text("\(result.correct) of \(result.total)"),
                accessibilityLabel: Text("\(result.correct) of \(result.total) (\(result.percent)%)")
            ) {
                Text(verbatim: "\(result.percent)%")
            } detail: {
                EmptyView()
            }
            StatTile(
                systemImage: "bolt.fill",
                tint: LearnColor.celebration,
                label: Text("XP"),
                accessibilityLabel: Text("+\(result.xp) XP")
            ) {
                CountingText(value: displayedXP)
            } detail: {
                EmptyView()
            }
        }
    }

    private func testOutCard(_ units: ClosedRange<Int>) -> some View {
        Group {
            if units.count == 1 {
                Text("Unit \(units.upperBound) marked complete.")
            } else {
                Text("Units \(units.lowerBound) to \(units.upperBound) marked complete.")
            }
        }
        .font(LearnFont.headline)
        .foregroundStyle(LearnColor.textPrimary)
        .frame(maxWidth: .infinity)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
    }

    // MARK: - Celebration

    private func appear() {
        guard !hasAppeared else { return }
        hasAppeared = true
        AccessibilityNotification.Announcement(announcement).post()
        guard result.passed else { return }
        isCelebrating = true
        withAnimation(reduceMotion ? nil : .easeOut(duration: CelebrationTiming.xpCount)) {
            displayedXP = Double(result.xp)
        }
    }

    /// Jumps to the final numbers and hides the sparkles. Later taps do nothing.
    private func skipCelebration() {
        guard isCelebrating else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isCelebrating = false
            isSkipped = true
            displayedXP = Double(result.xp)
        }
    }

    private var announcement: String {
        result.passed
            ? String(localized: "Checkpoint passed. \(result.percent) percent.")
            : String(localized: "Not this time. \(result.percent) percent.")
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

/// The lessons the missed questions came from. A finished lesson has a replay button; on a test
/// out the learner may not have reached it, so it shows by name only.
private struct CheckpointMissedLessons: View {
    let lessons: [MissedLesson]
    let onReplay: (String) -> Void

    var body: some View {
        VStack(spacing: Spacing.xs) {
            Text("What to go over")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(lessons) { lesson in
                if lesson.canReplay {
                    SecondaryButton("Replay lesson \(lesson.number): \(lesson.title)") { onReplay(lesson.id) }
                } else {
                    Text("Lesson \(lesson.number): \(lesson.title)")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
        }
    }
}

#Preview("Passed test out") {
    CheckpointResultView(
        result: CheckpointResult(
            correct: 12, total: 13,
            launch: CheckpointLaunch(unitId: "u06", unitNumber: 6, isTestOut: true,
                                     testOutLessonIds: ["u05-l01"], firstTestOutUnit: 5, isRetake: false)
        ),
        onContinue: {}, onRetry: {}, onReplay: { _ in }
    )
}

#Preview("Failed, dark") {
    CheckpointResultView(result: .previewFailed, onContinue: {}, onRetry: {}, onReplay: { _ in })
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    CheckpointResultView(result: CheckpointResult(correct: 11, total: 13, launch: nil), onContinue: {}, onRetry: {}, onReplay: { _ in })
        .dynamicTypeSize(.accessibility5)
}

extension CheckpointResult {
    /// A normal fail with two lessons to replay, for previews and UI tests.
    static let previewFailed = CheckpointResult(correct: 9, total: 13, launch: nil, missedLessons: [
        MissedLesson(id: "l02", number: 2, title: "Plan before code", canReplay: true),
        MissedLesson(id: "l04", number: 4, title: "Steer a long task", canReplay: true),
    ])
}
