import DesignSystem
import Models
import SwiftUI

/// The daily goal strip on Home (docs/19-screens.md, S8 item 4): "Today: 1 of 2 lessons" with a
/// small progress ring. When the goal is met: "Goal done. Streak safe." Also on lesson
/// complete (S29), where the ring fills up.
struct DailyGoalStrip: View {
    let progress: DailyGoal.DayProgress
    /// Draws the ring at this fraction (0 to 1) instead of the progress, while it animates.
    var ringFraction: Double?

    var body: some View {
        HStack(spacing: Spacing.sm) {
            ring
            label
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Spacing.sm)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: Text {
        if progress.isMet {
            Text("Goal done. Streak safe.")
        } else {
            Text("Today: \(progress.done) of \(progress.target) lessons")
        }
    }

    /// The ring is decorative: the label says the same thing, and a check mark (not only the
    /// color) shows a met goal.
    private var ring: some View {
        ZStack {
            Circle()
                .stroke(LearnColor.border, lineWidth: Spacing.xxs)
            Circle()
                .trim(from: 0, to: ringFraction ?? progress.fraction)
                .stroke(
                    progress.isMet ? LearnColor.success : LearnColor.accent,
                    style: StrokeStyle(lineWidth: Spacing.xxs, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            if progress.isMet {
                Image(systemName: "checkmark")
                    .font(LearnFont.footnote.weight(.bold))
                    .foregroundStyle(LearnColor.success)
            }
        }
        .frame(width: Size.minTouchTarget, height: Size.minTouchTarget)
        .accessibilityHidden(true)
    }
}

#Preview("Light") {
    VStack(spacing: Spacing.sm) {
        DailyGoalStrip(progress: DailyGoal(lessonsPerDay: 2).progress(lessonsDone: 1))
        DailyGoalStrip(progress: DailyGoal(lessonsPerDay: 1).progress(lessonsDone: 1))
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}

#Preview("Dark") {
    DailyGoalStrip(progress: DailyGoal(lessonsPerDay: 3).progress(lessonsDone: 0))
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    DailyGoalStrip(progress: DailyGoal(lessonsPerDay: 2).progress(lessonsDone: 1))
        .padding(Spacing.screen)
        .background(LearnColor.background)
        .dynamicTypeSize(.accessibility5)
}
