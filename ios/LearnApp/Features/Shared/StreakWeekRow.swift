import DesignSystem
import Models
import SwiftUI

/// One dot per day, in the streak sheet (S10) and on lesson complete (S29). The icon says the
/// state, never the color alone.
struct StreakWeekRow: View {
    let week: StreakWeek
    /// False draws today as not done yet, while lesson complete is about to fill it in.
    var isTodayFilled = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var dotSize = Spacing.lg

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.xxs) {
            ForEach(week.days) { day in
                VStack(spacing: Spacing.xxs) {
                    // Grows with the text size until the seven columns are full.
                    Image(systemName: icon(shownStatus(of: day)))
                        .resizable()
                        .scaledToFit()
                        .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                        .frame(maxWidth: dotSize)
                        .foregroundStyle(color(shownStatus(of: day)))
                    if let date = Models.Unit.date(fromDay: day.day.description) {
                        Text(date, format: .dateTime.weekday(.narrow))
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(day))
            }
        }
    }

    private func shownStatus(of day: StreakWeek.Day) -> StreakWeek.Status {
        !isTodayFilled && day.day == week.days.last?.day ? .today : day.status
    }

    private func icon(_ status: StreakWeek.Status) -> String {
        switch status {
        case .done: "checkmark.circle.fill"
        case .frozen: "snowflake.circle.fill"
        case .missed: "circle"
        case .today: "circle.dotted"
        }
    }

    private func color(_ status: StreakWeek.Status) -> Color {
        switch status {
        case .done: LearnColor.success
        case .frozen, .today: LearnColor.accent
        case .missed: LearnColor.textTertiary
        }
    }

    private func label(_ day: StreakWeek.Day) -> Text {
        let name = Models.Unit.date(fromDay: day.day.description)?
            .formatted(.dateTime.weekday(.wide)) ?? day.day.description
        return switch day.status {
        case .done: Text("\(name), done")
        case .frozen: Text("\(name), frozen")
        case .missed: Text("\(name), missed")
        case .today: Text("\(name), today, not done yet")
        }
    }
}
