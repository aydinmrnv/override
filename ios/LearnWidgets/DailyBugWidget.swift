import Brand
import DesignSystem
import SwiftUI
import WidgetKit

/// Medium widget: the streak and today's Daily Catch (docs/19-screens.md, S50).
struct DailyBugWidget: Widget {
    let kind = "DailyBugWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LearnWidgetProvider()) { entry in
            DailyBugWidgetView(data: entry.data)
                .redacted(reason: entry.isPlaceholder ? .placeholder : [])
                .containerBackground(LearnColor.surface, for: .widget)
                .widgetURL(entry.data.daily?.state == .unplayed || entry.data.daily == nil ? WidgetLinks.dailyPlay : WidgetLinks.daily)
        }
        .configurationDisplayName(Text(verbatim: Brand.dailyPuzzleName))
        .description(Text("Your streak and today's puzzle."))
        .supportedFamilies([.systemMedium])
    }
}

struct DailyBugWidgetView: View {
    let data: WidgetData

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            StreakWidgetView(data: data)
                .frame(maxWidth: 110)
            Divider()
            daily
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder private var daily: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let daily = data.daily {
                Text(verbatim: "\(Brand.dailyPuzzleName) #\(daily.number)")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                switch daily.state {
                case .unplayed:
                    Text("Unsolved. Tap to play.")
                        .font(LearnFont.footnote.weight(.semibold))
                        .foregroundStyle(LearnColor.accent)
                    if let teaser = daily.teaser {
                        Text(verbatim: teaser)
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                            .lineLimit(3)
                    } else {
                        Text("New puzzle ready. Open to play.")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                case .solved:
                    Text("Caught in \(Self.time(daily.timeMs ?? 0))")
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                        .minimumScaleFactor(0.7)
                    if let pct = daily.topPercent {
                        Text("Top \(pct)%")
                            .font(LearnFont.footnote.weight(.semibold))
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                case .missed:
                    Text("Got away today.")
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            } else {
                Text(verbatim: Brand.dailyPuzzleName)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                Text("New puzzle ready. Open to play.")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
    }

    /// "14s" under a minute, "1:05" after (same as `DailyCatchFormat.time` in the app).
    static func time(_ ms: Int) -> String {
        let seconds = max(0, ms) / 1_000
        return seconds < 60 ? "\(seconds)s" : String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private var accessibilityText: Text {
        let streak = data.streak ?? 0
        guard let daily = data.daily else { return Text("\(streak) day streak.") }
        switch daily.state {
        case .unplayed:
            return Text("\(Brand.dailyPuzzleName) \(daily.number), unsolved. \(streak) day streak.")
        case .solved:
            return Text("\(Brand.dailyPuzzleName) \(daily.number), caught in \(Self.time(daily.timeMs ?? 0)). \(streak) day streak.")
        case .missed:
            return Text("\(Brand.dailyPuzzleName) \(daily.number), got away. \(streak) day streak.")
        }
    }
}

#Preview("Light", as: .systemMedium) {
    DailyBugWidget()
} timeline: {
    LearnWidgetEntry(date: .now, data: .sample)
    LearnWidgetEntry(date: .now, data: WidgetData(
        streak: 12, goalMetToday: true,
        daily: .init(day: "2026-12-18", number: 18, state: .solved, timeMs: 14_000, topPercent: 12, teaser: nil)
    ))
    LearnWidgetEntry(date: .now, data: .empty)
}
