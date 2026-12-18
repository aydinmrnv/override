import Foundation

/// A calendar day in the learner's time zone ("2026-12-17"). Streaks and the daily goal count
/// days, not 24-hour periods (docs/14-gamification.md, Streaks: day boundaries use the
/// learner's time zone).
///
/// A day is fixed when it is recorded: a lesson done at 23:59 in Lisbon stays on that day even
/// if the learner later flies to Tokyo. Day math (`days(to:)`, `adding(days:)`) runs on the
/// Gregorian calendar in UTC, so it never depends on daylight saving or the device zone.
public struct LocalDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// The day `date` falls on in `timeZone`.
    public init(_ date: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Parses "yyyy-MM-dd". Returns `nil` for anything else.
    public init?(_ string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    /// "2026-12-17".
    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    /// "2026-12": the month this day is in, for monthly grants.
    public var monthKey: String {
        String(format: "%04d-%02d", year, month)
    }

    /// Whole days from this day to `other`: 1 when `other` is the next day, negative when it
    /// is earlier.
    public func days(to other: LocalDay) -> Int {
        let calendar = Self.utcCalendar
        guard let from = calendar.date(from: components), let to = calendar.date(from: other.components) else {
            return 0
        }
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }

    /// The day `count` days later (earlier when negative).
    public func adding(days count: Int) -> LocalDay {
        let calendar = Self.utcCalendar
        guard let date = calendar.date(from: components),
              let moved = calendar.date(byAdding: .day, value: count, to: date)
        else { return self }
        return LocalDay(moved, in: calendar.timeZone)
    }

    public static func < (lhs: LocalDay, rhs: LocalDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    private var components: DateComponents {
        DateComponents(year: year, month: month, day: day, hour: 12)
    }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }
}
