import DesignSystem
import SwiftUI
import WidgetKit

/// Small streak widget (docs/19-screens.md, S49). Data from the App Group.
struct StreakWidget: Widget {
    let kind = "StreakWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LearnWidgetProvider()) { entry in
            StreakWidgetView(data: entry.data)
                .redacted(reason: entry.isPlaceholder ? .placeholder : [])
                .containerBackground(LearnColor.surface, for: .widget)
                .widgetURL(WidgetLinks.path)
        }
        .configurationDisplayName("Streak")
        .description("Keep your streak going.")
        .supportedFamilies([.systemSmall])
    }
}

/// Flame, streak, and today's status. Also the left half of the medium widget.
struct StreakWidgetView: View {
    let data: WidgetData

    private var streak: Int { data.streak ?? 0 }

    private var status: Text {
        if data.goalMetToday { return Text("Done today") }
        return streak > 0 ? Text("Keep it going") : Text("Start a streak")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Image(systemName: "flame.fill")
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.celebration)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(streak, format: .number)
                .font(LearnFont.largeTitle)
                .foregroundStyle(LearnColor.textPrimary)
                .monospacedDigit()
            Text("day streak")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
            status
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(data.goalMetToday ? LearnColor.success : LearnColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: Text {
        if data.goalMetToday { return Text("\(streak) day streak, done today") }
        return Text("\(streak) day streak")
    }
}

#Preview("Light", as: .systemSmall) {
    StreakWidget()
} timeline: {
    LearnWidgetEntry(date: .now, data: .empty)
    LearnWidgetEntry(date: .now, data: .sample)
    LearnWidgetEntry(date: .now, data: WidgetData(streak: 12, goalMetToday: true, daily: nil))
}
