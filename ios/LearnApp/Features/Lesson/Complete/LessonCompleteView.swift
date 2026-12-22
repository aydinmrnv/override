import DesignSystem
import Models
import SwiftUI

/// Lesson complete (docs/19-screens.md, S29), shown inside the lesson cover after the last step.
///
/// One celebration moment under 2 seconds: sparkles in the `celebration` color and the XP
/// ticking up. Tapping anywhere skips to the final numbers. Under Reduce Motion the sparkles
/// only fade and the XP shows its final value at once.
struct LessonCompleteView: View {
    let summary: LessonCompleteSummary
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedXP: Double = 0
    @State private var displayedStreak: Double = 0
    @State private var displayedGoal: Double = 0
    @State private var isTodayFilled = false
    @State private var isCelebrating = false
    /// Set by a tap during the celebration. The counting views take it as their identity, so
    /// flipping it drops the running count-up and shows the final numbers at once.
    @State private var isSkipped = false
    @State private var hasAppeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                header
                LessonCompleteStats(summary: summary, displayedXP: displayedXP, isShown: hasAppeared)
                    .id(isSkipped)
                if let streak = summary.streak {
                    streakRow(streak)
                        .id(isSkipped)
                }
                if let goal = summary.goal {
                    DailyGoalStrip(progress: goal, ringFraction: displayedGoal)
                        .id(isSkipped)
                }
                reactionLine
            }
            .padding(Spacing.screen)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            PrimaryButton("Continue", action: onContinue)
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.xs)
                .background(LearnColor.background)
        }
        .contentShape(Rectangle())
        .onTapGesture { skipCelebration() }
        .background(LearnColor.background)
        .haptic(.success, trigger: hasAppeared)
        .onAppear(perform: celebrate)
        .task(id: hasAppeared) {
            guard hasAppeared else { return }
            try? await Task.sleep(for: .seconds(CelebrationTiming.total))
            isCelebrating = false
        }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: "checkmark.seal.fill")
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.celebration)
                .symbolEffect(.bounce, value: hasAppeared && !reduceMotion)
                .background { CelebrationBurst(isActive: isCelebrating) }
                .accessibilityHidden(true)
            Group {
                if summary.isBoss {
                    Text("Boss level beaten")
                } else if let unit = summary.completedUnit {
                    Text("Unit \(unit) complete")
                } else {
                    Text("Lesson complete")
                }
            }
            .font(LearnFont.largeTitle)
            .foregroundStyle(LearnColor.textPrimary)
            .multilineTextAlignment(.center)
            .accessibilityAddTraits(.isHeader)
            if summary.isReplay {
                Text("Replay: half XP")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
        .padding(.top, Spacing.sm)
    }

    /// Streak row (S29, item 3). Only shown when this lesson grew the streak; the flame counts
    /// from the old value to the new one, but never shows 0 days, and today fills in on the week.
    private func streakRow(_ streak: LessonCompleteSummary.StreakChange) -> some View {
        VStack(spacing: Spacing.sm) {
            streakCount(streak)
            if let week = summary.week {
                StreakWeekRow(week: week, isTodayFilled: isTodayFilled)
            }
        }
        .frame(maxWidth: .infinity)
        .learnCard()
    }

    private func streakCount(_ streak: LessonCompleteSummary.StreakChange) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "flame.fill")
                .foregroundStyle(LearnColor.celebration)
                .symbolEffect(.bounce, value: hasAppeared && !reduceMotion)
            StreakCountText(value: displayedStreak)
                .monospacedDigit()
        }
        .font(LearnFont.headline)
        .foregroundStyle(LearnColor.textPrimary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Streak: \(streak.to) days"))
    }

    private var reactionLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            AIBadge()
                .accessibilityHidden(true)
            Text(reactionText)
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private var reactionText: LocalizedStringKey {
        switch summary.reaction {
        case .perfect: "I couldn't sneak a single bug past you."
        case .good: "You caught most of my bugs. I'll try harder."
        case .rough: "Tough one. Replays are half XP and free of hearts."
        }
    }

    // MARK: - Celebration

    private func celebrate() {
        guard !hasAppeared else { return }
        hasAppeared = true
        displayedStreak = Double(summary.streak?.countsFrom ?? 0)
        displayedGoal = summary.goalFractionBefore
        let finalXP = Double(summary.xp.total)
        let finalStreak = Double(summary.streak?.to ?? 0)
        let finalGoal = summary.goal?.fraction ?? 0
        // The sparkles show in both cases; CelebrationBurst only fades them under Reduce Motion.
        isCelebrating = true
        if reduceMotion {
            displayedXP = finalXP
            displayedStreak = finalStreak
            displayedGoal = finalGoal
            isTodayFilled = true
        } else {
            withAnimation(.easeOut(duration: CelebrationTiming.xpCount)) {
                displayedXP = finalXP
                displayedStreak = finalStreak
                displayedGoal = finalGoal
            }
            // Lands with the end of the count.
            withAnimation(.spring(duration: Motion.quick * 2, bounce: 0.4).delay(CelebrationTiming.todayDelay)) {
                isTodayFilled = true
            }
        }
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// Jumps to the final numbers and hides the sparkles. Taps after the celebration do nothing.
    private func skipCelebration() {
        guard isCelebrating else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isCelebrating = false
            isSkipped = true
            isTodayFilled = true
            displayedXP = Double(summary.xp.total)
            displayedStreak = Double(summary.streak?.to ?? 0)
            displayedGoal = summary.goal?.fraction ?? 0
        }
    }

    /// "Lesson complete. 120 XP. 92 percent. Streak 8 days. Goal done. Streak safe." (S29, A11y)
    private var announcement: String {
        var text = String(localized: "Lesson complete. \(summary.xp.total) XP. \(summary.accuracyPercent) percent.")
        if let unit = summary.completedUnit {
            text = String(localized: "Unit \(unit) complete. \(summary.xp.total) XP. \(summary.accuracyPercent) percent.")
        }
        if let streak = summary.streak {
            text += " " + String(localized: "Streak \(streak.to) days.")
        }
        if let goal = summary.goal {
            text += " " + (goal.isMet
                ? String(localized: "Goal done. Streak safe.")
                : String(localized: "Today: \(goal.done) of \(goal.target) lessons") + ".")
        }
        return text
    }
}

/// "Streak: 8 days", with the number ticking up as `value` animates.
private struct StreakCountText: View, Animatable {
    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text("Streak: \(Int(value.rounded(.down))) days")
    }
}

#Preview("Light") {
    LessonCompleteView(summary: LessonCompletePreview.perfect) {}
}

#Preview("Unit complete") {
    LessonCompleteView(summary: LessonCompletePreview.unit) {}
}

#Preview("Dark, replay") {
    LessonCompleteView(summary: LessonCompletePreview.replay) {}
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    LessonCompleteView(summary: LessonCompletePreview.perfect) {}
        .dynamicTypeSize(.accessibility5)
}

/// Summaries for previews and UI tests.
enum LessonCompletePreview {
    static let perfect = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 10, 10, 10, 10, 10], mistakes: 0, isReplay: false),
        correctCount: 6,
        answerCount: 6,
        duration: 252,
        heartsLeft: 5,
        isReplay: false,
        streak: .init(from: 7, to: 8),
        week: week(streakDays: 8),
        goal: DailyGoal(lessonsPerDay: 2).progress(lessonsDone: 2)
    )

    static let replay = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 0, 10, 0, 10, 0], mistakes: 3, isReplay: true),
        correctCount: 3,
        answerCount: 6,
        duration: 301,
        heartsLeft: nil,
        isReplay: true,
        goal: DailyGoal(lessonsPerDay: 3).progress(lessonsDone: 1)
    )

    private static func week(streakDays: Int) -> StreakWeek {
        let today = LocalDay(year: 2026, month: 12, day: 22)
        return StreakWeek(streak: Streak(current: streakDays, longest: streakDays, lastActiveDay: today), goalDays: [], today: today)
    }

    /// The last lesson of a unit, on the first day of a streak.
    static let unit = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 10, 0, 10], mistakes: 1, isReplay: false),
        correctCount: 3,
        answerCount: 4,
        duration: 136,
        heartsLeft: 4,
        isReplay: false,
        streak: .init(from: 0, to: 1),
        week: week(streakDays: 1),
        goal: DailyGoal(lessonsPerDay: 1).progress(lessonsDone: 1),
        completedUnit: 3
    )
}
