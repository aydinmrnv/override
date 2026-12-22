import Models
import Testing

struct CalendarMonthTests {
    @Test func movesAcrossYears() {
        let december = CalendarMonth(year: 2026, month: 12)
        #expect(december.adding(months: 1) == CalendarMonth(year: 2027, month: 1))
        #expect(december.adding(months: -12) == CalendarMonth(year: 2025, month: 12))
        #expect(CalendarMonth(year: 2026, month: 1).adding(months: -1) == december.adding(months: -12))
        #expect(december.adding(months: 0) == december)
    }

    @Test(arguments: [(2026, 12, 31), (2026, 2, 28), (2028, 2, 29), (2026, 4, 30)])
    func hasEveryDay(year: Int, month: Int, count: Int) {
        let days = CalendarMonth(year: year, month: month).days
        #expect(days.count == count)
        #expect(days.first == LocalDay(year: year, month: month, day: 1))
        #expect(days.last == LocalDay(year: year, month: month, day: count))
    }

    /// 2026-12-01 is a Tuesday, 2026-02-01 a Sunday, and 2022-10-01 a Saturday.
    @Test func startsOnTheRightWeekday() {
        let december = CalendarMonth(year: 2026, month: 12)
        #expect(december.leadingBlanks(firstWeekday: 1) == 2)
        #expect(december.leadingBlanks(firstWeekday: 2) == 1)
        let february = CalendarMonth(year: 2026, month: 2)
        #expect(february.leadingBlanks(firstWeekday: 1) == 0)
        #expect(february.leadingBlanks(firstWeekday: 2) == 6)
        #expect(CalendarMonth(year: 2022, month: 10).leadingBlanks(firstWeekday: 7) == 0)
    }

    @Test func containsItsDay() {
        #expect(CalendarMonth(containing: LocalDay(year: 2026, month: 12, day: 22)) == CalendarMonth(year: 2026, month: 12))
    }
}
