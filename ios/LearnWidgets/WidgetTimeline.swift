import SwiftUI
import WidgetKit

/// One timeline entry for both widgets.
struct LearnWidgetEntry: TimelineEntry {
    let date: Date
    let data: WidgetData
    /// Placeholder while the widget gallery loads: shown redacted.
    var isPlaceholder = false
}

/// Now and local midnight (a new day resets "Done today" and brings a new puzzle). The app
/// also reloads both widgets after lessons and Daily Catch results.
struct LearnWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> LearnWidgetEntry {
        LearnWidgetEntry(date: .now, data: .sample, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (LearnWidgetEntry) -> Void) {
        let data = WidgetData.load()
        completion(LearnWidgetEntry(date: .now, data: context.isPreview && data == .empty ? .sample : data))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LearnWidgetEntry>) -> Void) {
        let now = Date.now
        let midnight = Calendar.current.nextDate(
            after: now, matching: DateComponents(hour: 0, minute: 0, second: 5), matchingPolicy: .nextTime
        ) ?? now.addingTimeInterval(86_400)
        let entries = [
            LearnWidgetEntry(date: now, data: .load(on: now)),
            LearnWidgetEntry(date: midnight, data: .load(on: midnight)),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight)))
    }
}

extension WidgetData {
    /// For the gallery and previews.
    static let sample = WidgetData(
        streak: 12,
        goalMetToday: false,
        daily: Daily(day: "2026-12-18", number: 18, state: .unplayed, timeMs: nil, topPercent: nil,
                     teaser: "We picked Saturday, May 10 for the party. We talked about Friday too, but dropped it.")
    )
}

enum WidgetLinks {
    static let path = URL(string: "learn://path")!
    static let daily = URL(string: "learn://daily")!
    static let dailyPlay = URL(string: "learn://daily/play")!
}
