import DesignSystem
import Models
import SwiftUI

/// Streak details from the streak pill (docs/19-screens.md, S10): the count, the longest one,
/// the last 7 days, freezes, and the next milestone.
struct StreakDetailSheet: View {
    let streakDays: Int
    let streak: Streak
    let week: StreakWeek
    let isPaid: Bool
    let onClose: () -> Void

    var body: some View {
        ScrollingSheetContent(opensAtHalfHeight: true) {
            VStack(alignment: .leading, spacing: Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(LearnColor.celebration)
                        .accessibilityHidden(true)
                    Text("\(streakDays) day streak")
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                .font(LearnFont.largeTitle)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Last 7 days")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                    StreakWeekRow(week: week)
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Longest: \(streak.longest)")
                    if let next = streak.nextMilestone {
                        Text("Next milestone: \(next) days")
                    }
                    Text("Streak freezes: \(streak.freezes)")
                    freezeNote
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                SecondaryButton("Close", action: onClose)
            }
        }
    }

    private var freezeNote: Text {
        if isPaid {
            Text("You get 2 freezes every month. They're used automatically.")
        } else {
            Text("You earn a freeze at 7 and 30 days. A freeze saves your streak on a missed day.")
        }
    }
}

private struct StreakDetailPreview: View {
    var isPaid = false

    private let today = LocalDay(year: 2026, month: 12, day: 22)

    var body: some View {
        let streak = Streak(current: 4, longest: 12, lastActiveDay: today.adding(days: -1), freezes: 1,
                            frozenDays: [today.adding(days: -3)])
        StreakDetailSheet(streakDays: 4, streak: streak,
                          week: StreakWeek(streak: streak, goalDays: [], today: today),
                          isPaid: isPaid, onClose: {})
    }
}

#Preview("Light") { StreakDetailPreview() }

#Preview("Dark, paid") { StreakDetailPreview(isPaid: true).preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { StreakDetailPreview().dynamicTypeSize(.accessibility5) }
