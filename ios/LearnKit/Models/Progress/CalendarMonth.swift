import Foundation

/// One month of the streak calendar on Profile (docs/19-screens.md, S38 item 3). A pure value:
/// it lays days out in weeks and never reads the clock.
public struct CalendarMonth: Hashable, Sendable {
    public let year: Int
    public let month: Int

    public init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    /// The month `day` is in.
    public init(containing day: LocalDay) {
        self.init(year: day.year, month: day.month)
    }

    /// The month `count` months later (earlier when negative).
    public func adding(months count: Int) -> CalendarMonth {
        let index = year * 12 + (month - 1) + count
        return CalendarMonth(year: index / 12, month: index % 12 + 1)
    }

    public var firstDay: LocalDay { LocalDay(year: year, month: month, day: 1) }

    /// Every day of the month, in order.
    public var days: [LocalDay] {
        let count = firstDay.days(to: adding(months: 1).firstDay)
        return (0..<count).map { LocalDay(year: year, month: month, day: $0 + 1) }
    }

    /// Empty cells before day 1 when weeks start on `firstWeekday` (1 is Sunday, 2 is Monday, as
    /// in `Calendar.firstWeekday`).
    public func leadingBlanks(firstWeekday: Int) -> Int {
        // 2023-01-01 was a Sunday.
        let sinceSunday = LocalDay(year: 2023, month: 1, day: 1).days(to: firstDay)
        let weekday = ((sinceSunday % 7) + 7) % 7
        return (weekday - (firstWeekday - 1) + 7) % 7
    }
}
