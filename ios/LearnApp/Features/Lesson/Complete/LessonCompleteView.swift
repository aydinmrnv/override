import DesignSystem
import Models
import SwiftUI

/// Lesson complete (docs/19-screens.md, S29), shown inside the lesson cover after the last step.
///
/// The ring on the blue field is today's goal. One celebration moment under 2 seconds: its next
/// part fills, sparkles fly out, and the XP ticks up. Tapping anywhere skips to the final numbers.
/// Under Reduce Motion the sparkles only fade and the XP shows its final value at once.
struct LessonCompleteView: View {
    let summary: LessonCompleteSummary
    let onContinue: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayedXP: Double = 0
    @State private var displayedStreak: Double = 0
    /// Parts of the goal ring that are full.
    @State private var ringDone = 0
    @State private var isTodayFilled = false
    @State private var isCelebrating = false
    /// Set by a tap during the celebration. The counting views take it as their identity, so
    /// flipping it drops the running count-up and shows the final numbers at once.
    @State private var isSkipped = false
    @State private var hasAppeared = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                RewardHero(title: title, isCelebrating: isCelebrating) {
                    RewardRing(done: ringDone, total: summary.goal?.target ?? 1, systemImage: "checkmark")
                        .id(isSkipped)
                } detail: {
                    heroDetail
                }
                VStack(spacing: Spacing.md) {
                    LessonCompleteStats(summary: summary, displayedXP: displayedXP, isShown: hasAppeared)
                        .id(isSkipped)
                    if let streak = summary.streak {
                        streakRow(streak)
                            .id(isSkipped)
                    }
                    // On a replay, "Replay: half XP" above already says what the rough line would.
                    if !(summary.isReplay && summary.reaction == .rough) { reactionLine }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.md)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .heroStatusBar()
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
        .onAppear(perform: appear)
        // No `id`: a change of it cancels the task, and its waits then end at once.
        .task { await celebrate() }
    }

    // MARK: - Sections

    private var title: Text {
        if summary.isBoss {
            Text("Boss level beaten")
        } else if let unit = summary.completedUnit {
            Text("Unit \(unit) complete")
        } else {
            Text("Lesson complete")
        }
    }

    /// Today's goal in words, unless the streak below already says it is met.
    @ViewBuilder
    private var heroDetail: some View {
        if summary.isReplay {
            Text("Replay: half XP")
        }
        if let goal = summary.goal, summary.streak == nil {
            if goal.isMet {
                Text("Goal done. Streak safe.")
            } else {
                Text("Today: \(goal.done) of \(goal.target) lessons")
            }
        }
    }

    /// Streak row (S29, item 3). Only shown when this lesson grew the streak; the flame counts
    /// from the old value to the new one, but never shows 0 days, and today fills in on the week.
    private func streakRow(_ streak: LessonCompleteSummary.StreakChange) -> some View {
        VStack(spacing: Spacing.xs) {
            streakCount(streak)
            if let week = summary.week {
                StreakWeekRow(week: week, isTodayFilled: isTodayFilled)
            }
        }
    }

    private func streakCount(_ streak: LessonCompleteSummary.StreakChange) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "flame.fill")
                .foregroundStyle(LearnColor.celebration)
                .symbolEffect(.bounce, value: hasAppeared && !reduceMotion)
            StreakCountText(value: displayedStreak)
                .monospacedDigit()
        }
        .font(LearnFont.title)
        .foregroundStyle(LearnColor.textPrimary)
        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .leading)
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
        case .perfect: "I couldn't sneak a single thing past you."
        case .good: "You caught most of my mistakes. I'll try harder."
        case .rough: "Tough one. Replays are half XP and free of hearts."
        }
    }

    // MARK: - Celebration

    private func appear() {
        guard !hasAppeared else { return }
        hasAppeared = true
        displayedStreak = Double(summary.streak?.countsFrom ?? 0)
        ringDone = summary.goalDoneBefore
        AccessibilityNotification.Announcement(announcement).post()
    }

    private func celebrate() async {
        if !reduceMotion { try? await Task.sleep(for: .seconds(CelebrationTiming.arrival)) }
        let finalXP = Double(summary.xp.total)
        let finalStreak = Double(summary.streak?.to ?? 0)
        let finalRing = summary.goal?.done ?? 1
        // The sparkles show in both cases; CelebrationBurst only fades them under Reduce Motion.
        isCelebrating = true
        if reduceMotion {
            displayedXP = finalXP
            displayedStreak = finalStreak
            ringDone = finalRing
            isTodayFilled = true
            try? await Task.sleep(for: .seconds(CelebrationTiming.total))
        } else {
            withAnimation(.easeOut(duration: CelebrationTiming.xpCount)) {
                displayedXP = finalXP
                displayedStreak = finalStreak
                ringDone = finalRing
            }
            // Lands with the end of the count.
            try? await Task.sleep(for: .seconds(CelebrationTiming.todayDelay))
            withAnimation(.spring(duration: Motion.quick * 2, bounce: 0.4)) { isTodayFilled = true }
            try? await Task.sleep(for: .seconds(CelebrationTiming.total - CelebrationTiming.todayDelay))
        }
        isCelebrating = false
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
            ringDone = summary.goal?.done ?? 1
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
