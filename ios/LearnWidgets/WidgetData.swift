import Foundation

/// What the app shared through the App Group. Keys mirror `WidgetKeys` in LearnKit's Models
/// (the extension links only `Brand` and `DesignSystem`).
struct WidgetData: Hashable {
    enum DailyState: String { case unplayed, solved, missed }

    struct Daily: Hashable {
        let day: String
        let number: Int
        let state: DailyState
        let timeMs: Int?
        let topPercent: Int?
        let teaser: String?
    }

    /// Nil on a fresh install (the app has never run).
    var streak: Int?
    var goalMetToday: Bool
    var daily: Daily?

    static let empty = WidgetData(streak: nil, goalMetToday: false, daily: nil)

    /// Reads the shared values, as they stand on `date` in the current time zone: a goal or
    /// puzzle from an earlier day no longer counts as today's.
    static func load(on date: Date = .now, from defaults: UserDefaults? = shared) -> WidgetData {
        guard let defaults, defaults.object(forKey: "widget.streak") != nil || defaults.object(forKey: "widget.daily.number") != nil else {
            return .empty
        }
        let today = dayString(date)
        let goalDay = defaults.string(forKey: "widget.goalDay")
        var data = WidgetData(
            streak: defaults.object(forKey: "widget.streak") as? Int,
            goalMetToday: defaults.bool(forKey: "widget.goalMetToday") && (goalDay == nil || goalDay == today),
            daily: nil
        )
        if let day = defaults.string(forKey: "widget.daily.day"),
           let number = defaults.object(forKey: "widget.daily.number") as? Int,
           let state = defaults.string(forKey: "widget.daily.state").flatMap(DailyState.init(rawValue:)) {
            data.daily = day == today
                ? Daily(day: day, number: number, state: state,
                        timeMs: defaults.object(forKey: "widget.daily.timeMs") as? Int,
                        topPercent: defaults.object(forKey: "widget.daily.topPercent") as? Int,
                        teaser: defaults.string(forKey: "widget.daily.teaser"))
                // A new day: the next number, not played, no teaser until the app runs.
                : Daily(day: today, number: number + max(1, daysBetween(day, today)), state: .unplayed,
                        timeMs: nil, topPercent: nil, teaser: nil)
        }
        return data
    }

    private static var shared: UserDefaults? {
        (Bundle.main.object(forInfoDictionaryKey: "AppGroupIdentifier") as? String).flatMap(UserDefaults.init(suiteName:))
    }

    static func dayString(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 1970, parts.month ?? 1, parts.day ?? 1)
    }

    private static func daysBetween(_ from: String, _ to: String) -> Int {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let a = formatter.date(from: from), let b = formatter.date(from: to) else { return 1 }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }
}
