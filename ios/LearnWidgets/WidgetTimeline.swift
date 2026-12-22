import SwiftUI
import WidgetKit

/// One timeline entry for both widgets.
struct LearnWidgetEntry: TimelineEntry {
    let date: Date
    let data: WidgetData
    /// Placeholder while the widget gallery loads: shown redacted.
    var isPlaceholder = false
}

/// Now, local midnight (a new day resets "Done today" and brings a new puzzle), and the
/// midnight an unattended streak ends. The app also reloads both widgets after lessons and Daily Catch results.
struct LearnWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> LearnWidgetEntry {
        LearnWidgetEntry(date: .now, data: .sample, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (LearnWidgetEntry) -> Void) {
        let data = WidgetData.load()
        completion(LearnWidgetEntry(date: .now, data: context.isPreview && data == .empty ? .sample : data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LearnWidgetEntry>) -> Void) {
        let dates = WidgetData.entryDates(from: .now)
        let entries = dates.map { LearnWidgetEntry(date: $0, data: .load(on: $0)) }
        completion(Timeline(entries: entries, policy: .after(dates[1])))
    }
}

extension WidgetData {
    /// For the gallery and previews.
    static let sample = WidgetData(
        streak: 12,
        goalMetToday: false,
        daily: Daily(day: "2026-12-18", number: 18, state: .unplayed, timeMs: nil, topPercent: nil,
                     teaser: "login.js: 4 lines added, 1 removed\nlogin.test.js: 22 lines added\nNo other files changed")
    )
}

enum WidgetLinks {
    static let path = URL(string: "learn://path")!
    static let daily = URL(string: "learn://daily")!
    static let dailyPlay = URL(string: "learn://daily/play")!
}
