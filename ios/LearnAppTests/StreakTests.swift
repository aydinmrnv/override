import Foundation
import Models
import Testing

private func day(_ string: String) -> LocalDay {
    LocalDay(string)!
}

private func zone(_ identifier: String) -> TimeZone {
    TimeZone(identifier: identifier)!
}

/// A date from an ISO 8601 string with an offset, for example "2026-12-17T23:59:59-08:00".
private func date(_ string: String) -> Date {
    try! Date(string, strategy: .iso8601)
}

/// A streak with the goal met on each day from `first`, `count` days in a row.
private func metGoal(from first: String, days count: Int, isPaid: Bool = false) -> Streak {
    var streak = Streak.empty
    let start = day(first)
    for offset in 0..<count {
        streak.recordGoalMet(on: start.adding(days: offset), isPaid: isPaid)
    }
    return streak
}

struct LocalDayTests {
    @Test func parsesAndPrints() {
        #expect(day("2026-12-17") == LocalDay(year: 2026, month: 12, day: 17))
        #expect(day("2026-01-05").description == "2026-01-05")
        #expect(day("2026-01-05").monthKey == "2026-01")
        #expect(LocalDay("2026-13-01") == nil)
        #expect(LocalDay("yesterday") == nil)
    }

    @Test func dayMathCrossesMonthsYearsAndLeapDays() {
        #expect(day("2026-12-31").adding(days: 1) == day("2027-01-01"))
        #expect(day("2028-02-28").adding(days: 1) == day("2028-02-29"))
        #expect(day("2027-03-01").adding(days: -1) == day("2027-02-28"))
        #expect(day("2026-12-17").days(to: day("2026-12-18")) == 1)
        #expect(day("2026-12-18").days(to: day("2026-12-17")) == -1)
        #expect(day("2026-12-25").days(to: day("2027-01-04")) == 10)
    }

    @Test func midnightIsTheDayBoundary() {
        let la = zone("America/Los_Angeles")
        #expect(LocalDay(date("2026-12-17T23:59:59-08:00"), in: la) == day("2026-12-17"))
        #expect(LocalDay(date("2026-12-18T00:00:00-08:00"), in: la) == day("2026-12-18"))
    }

    @Test func theSameMomentIsADifferentDayInAnotherZone() {
        let moment = date("2026-12-17T20:00:00-08:00") // 20:00 in Los Angeles
        #expect(LocalDay(moment, in: zone("America/Los_Angeles")) == day("2026-12-17"))
        #expect(LocalDay(moment, in: zone("Asia/Tokyo")) == day("2026-12-18"))
    }

    @Test func daylightSavingDoesNotChangeDayMath() {
        // Spring forward in Europe on 2027-03-28: that day has 23 hours.
        let lisbon = zone("Europe/Lisbon")
        let before = LocalDay(date("2027-03-27T23:30:00+00:00"), in: lisbon)
        let after = LocalDay(date("2027-03-29T00:30:00+01:00"), in: lisbon)
        #expect(before.days(to: after) == 2)
    }
}

struct StreakTests {
    @Test func startsEmpty() {
        let streak = Streak.empty
        #expect(streak.current == 0)
        #expect(streak.longest == 0)
        #expect(streak.freezes == 0)
        #expect(streak.lastActiveDay == nil)
        #expect(streak.nextMilestone == 7)
    }

    @Test func consecutiveDaysGrowTheStreak() {
        var streak = Streak.empty
        let first = streak.recordGoalMet(on: day("2026-12-17"), isPaid: false)
        #expect(first?.from == 0)
        #expect(first?.to == 1)
        let second = streak.recordGoalMet(on: day("2026-12-18"), isPaid: false)
        #expect(second?.from == 1)
        #expect(second?.to == 2)
        #expect(streak.longest == 2)
        #expect(streak.lastActiveDay == day("2026-12-18"))
    }

    @Test func theSameDayCountsOnce() {
        var streak = Streak.empty
        streak.recordGoalMet(on: day("2026-12-17"), isPaid: false)
        let result1 = streak.recordGoalMet(on: day("2026-12-17"), isPaid: false)
        #expect(result1 == nil)
        #expect(streak.current == 1)
        #expect(streak.counts(day("2026-12-17")))
        #expect(!streak.counts(day("2026-12-18")))
    }

    @Test func goalAtMidnightCountsForTheNewDay() {
        let la = zone("America/Los_Angeles")
        var streak = Streak.empty
        streak.recordGoalMet(on: LocalDay(date("2026-12-17T23:59:59-08:00"), in: la), isPaid: false)
        let next = streak.recordGoalMet(on: LocalDay(date("2026-12-18T00:00:00-08:00"), in: la), isPaid: false)
        #expect(next?.to == 2)
    }

    @Test func aMissedDayWithoutFreezeResetsTheStreak() {
        var streak = metGoal(from: "2026-12-10", days: 3) // through 12-12
        #expect(streak.length(on: day("2026-12-13")) == 3)
        #expect(streak.length(on: day("2026-12-14")) == 0)
        let settlement = streak.settle(today: day("2026-12-14"))
        #expect(settlement == .lost(previous: 3))
        #expect(streak.current == 0)
        #expect(streak.longest == 3)
        // Settling again the same day changes nothing.
        let result2 = streak.settle(today: day("2026-12-14"))
        #expect(result2 == .unchanged)
        // A new streak starts at 1.
        let result3 = streak.recordGoalMet(on: day("2026-12-14"), isPaid: false)
        #expect(result3?.to == 1)
    }

    @Test func aFreezeSavesOneMissedDay() {
        var streak = metGoal(from: "2026-12-01", days: 7) // through 12-07, earned 1 freeze
        #expect(streak.freezes == 1)
        let settlement = streak.settle(today: day("2026-12-09")) // missed 12-08
        #expect(settlement == .freezesUsed(count: 1, streak: 7))
        #expect(streak.freezes == 0)
        #expect(streak.current == 7)
        #expect(streak.frozenDays == [day("2026-12-08")])
        let result4 = streak.recordGoalMet(on: day("2026-12-09"), isPaid: false)
        #expect(result4?.to == 8)
    }

    @Test func aFrozenStreakSurvivesWithoutPlayingToday() {
        var streak = metGoal(from: "2026-12-01", days: 7)
        _ = streak.settle(today: day("2026-12-09"))
        // Not played on 12-09: on 12-10 that day is missed and no freeze is left.
        #expect(streak.length(on: day("2026-12-09")) == 7)
        let result5 = streak.settle(today: day("2026-12-10"))
        #expect(result5 == .lost(previous: 7))
    }

    @Test func tooFewFreezesResetsAndKeepsThem() {
        var streak = metGoal(from: "2026-12-01", days: 7) // 1 freeze
        let settlement = streak.settle(today: day("2026-12-10")) // missed 12-08 and 12-09
        #expect(settlement == .lost(previous: 7))
        #expect(streak.freezes == 1)
        #expect(streak.frozenDays.isEmpty)
    }

    @Test func twoFreezesCoverTwoMissedDays() {
        var streak = Streak(current: 5, longest: 5, lastActiveDay: day("2026-12-05"), freezes: 2)
        let result6 = streak.settle(today: day("2026-12-08"))
        #expect(result6 == .freezesUsed(count: 2, streak: 5))
        #expect(streak.freezes == 0)
        #expect(streak.frozenDays == [day("2026-12-06"), day("2026-12-07")])
        let result7 = streak.recordGoalMet(on: day("2026-12-08"), isPaid: false)
        #expect(result7?.to == 6)
    }

    @Test func recordingAfterAGapSettlesFirst() {
        var streak = Streak(current: 5, longest: 9, lastActiveDay: day("2026-12-05"), freezes: 0)
        let growth = streak.recordGoalMet(on: day("2026-12-09"), isPaid: false)
        #expect(growth?.from == 0)
        #expect(growth?.to == 1)
        #expect(streak.longest == 9)
    }

    @Test func freeMilestonesEarnFreezes() {
        var streak = metGoal(from: "2026-01-01", days: 6)
        let seventh = streak.recordGoalMet(on: day("2026-01-07"), isPaid: false)
        #expect(seventh?.milestone == 7)
        #expect(seventh?.earnedFreeze == true)
        #expect(streak.freezes == 1)
        #expect(streak.nextMilestone == 30)
        streak = metGoal(from: "2026-01-01", days: 30)
        #expect(streak.freezes == 2)
        streak = metGoal(from: "2026-01-01", days: 100)
        #expect(streak.freezes == 2) // 100 has no freeze
        #expect(streak.nextMilestone == nil)
    }

    @Test func paidMilestonesEarnNoFreezes() {
        var streak = metGoal(from: "2026-01-01", days: 6, isPaid: true)
        let seventh = streak.recordGoalMet(on: day("2026-01-07"), isPaid: true)
        #expect(seventh?.milestone == 7)
        #expect(seventh?.earnedFreeze == false)
        #expect(streak.freezes == 0)
    }

    @Test func paidGetsTwoFreezesOncePerMonth() {
        var streak = Streak.empty
        let result8 = streak.grantMonthlyFreezes(on: day("2026-12-01"))
        #expect(result8)
        #expect(streak.freezes == 2)
        let result9 = streak.grantMonthlyFreezes(on: day("2026-12-20"))
        #expect(!result9)
        #expect(streak.freezes == 2)
        // Freezes do not stack past 2 in the next month.
        let result10 = streak.grantMonthlyFreezes(on: day("2027-01-01"))
        #expect(!result10)
        #expect(streak.freezes == 2)
        #expect(streak.freezesGrantedMonth == "2027-01")
    }

    @Test func travelWestAcrossMidnightNeverDoubleCounts() {
        // Goal met at 08:00 on 12-18 in Tokyo, which is still 12-17 in Los Angeles.
        let tokyo = zone("Asia/Tokyo")
        let la = zone("America/Los_Angeles")
        var streak = Streak.empty
        streak.recordGoalMet(on: LocalDay(date("2026-12-18T08:00:00+09:00"), in: tokyo), isPaid: false)
        // Landing in Los Angeles: it is 12-17 there. The streak is safe and does not grow.
        let landed = LocalDay(date("2026-12-17T18:00:00-08:00"), in: la)
        #expect(streak.length(on: landed) == 1)
        let result11 = streak.recordGoalMet(on: landed, isPaid: false)
        #expect(result11 == nil)
        // 12-18 in Los Angeles already counted in Tokyo.
        let result12 = streak.recordGoalMet(on: day("2026-12-18"), isPaid: false)
        #expect(result12 == nil)
        let result13 = streak.recordGoalMet(on: day("2026-12-19"), isPaid: false)
        #expect(result13?.to == 2)
    }

    @Test func travelEastKeepsAStreakPlayedEveryLocalDay() {
        // 12-17 at 22:00 in Los Angeles, then 12-19 morning in Tokyo (less than a day later,
        // but 12-18 in Tokyo was never played). With a freeze, the streak survives.
        let la = zone("America/Los_Angeles")
        let tokyo = zone("Asia/Tokyo")
        var streak = Streak(current: 7, longest: 7, lastActiveDay: day("2026-12-16"), freezes: 1)
        streak.recordGoalMet(on: LocalDay(date("2026-12-17T22:00:00-08:00"), in: la), isPaid: false)
        #expect(streak.current == 8)
        let tokyoDay = LocalDay(date("2026-12-19T08:00:00+09:00"), in: tokyo)
        #expect(tokyoDay == day("2026-12-19"))
        let growth = streak.recordGoalMet(on: tokyoDay, isPaid: false)
        #expect(growth?.to == 9)
        #expect(streak.freezes == 0)
        #expect(streak.frozenDays == [day("2026-12-18")])
    }

    @Test func roundTripsThroughJSON() throws {
        let streak = metGoal(from: "2026-12-01", days: 8)
        let data = try JSONEncoder().encode(streak)
        #expect(try JSONDecoder().decode(Streak.self, from: data) == streak)
    }
}

struct StreakWeekTests {
    @Test func showsTheRunningStreakWithItsFrozenDay() {
        let streak = Streak(current: 4, longest: 4, lastActiveDay: day("2026-12-21"), frozenDays: [day("2026-12-19")])
        let week = StreakWeek(streak: streak, goalDays: [], today: day("2026-12-22"))
        #expect(week.days.map(\.day.day) == [16, 17, 18, 19, 20, 21, 22])
        #expect(week.days.map(\.status) == [.missed, .done, .done, .frozen, .done, .done, .today])
    }

    @Test func keepsDaysOfAnEarlierStreakAndTodayOnceDone() {
        let today = day("2026-12-22")
        let streak = Streak(current: 1, longest: 9, lastActiveDay: today)
        let week = StreakWeek(streak: streak, goalDays: [day("2026-12-18")], today: today)
        #expect(week.days.map(\.status) == [.missed, .missed, .done, .missed, .missed, .missed, .done])
    }

    @Test func aNewLearnerHasNoDaysDone() {
        let week = StreakWeek(streak: .empty, goalDays: [], today: day("2026-12-22"))
        #expect(week.days.filter { $0.status == .done }.isEmpty)
        #expect(week.days.last?.status == .today)
    }
}

struct DailyGoalTests {
    @Test func defaultIsOneLesson() {
        #expect(DailyGoal.default.lessonsPerDay == 1)
        #expect(DailyGoal.default.minutes == 5)
        #expect(DailyGoal.allCases.map(\.lessonsPerDay) == [1, 2, 3])
    }

    @Test func clampsToTheOptions() {
        #expect(DailyGoal(lessonsPerDay: 0).lessonsPerDay == 1)
        #expect(DailyGoal(lessonsPerDay: 9).lessonsPerDay == 3)
    }

    @Test func progressCountsLessons() {
        let goal = DailyGoal(lessonsPerDay: 2)
        let none = goal.progress(lessonsDone: 0)
        #expect(!none.isMet)
        #expect(none.fraction == 0)
        let half = goal.progress(lessonsDone: 1)
        #expect(!half.isMet)
        #expect(half.fraction == 0.5)
        let done = goal.progress(lessonsDone: 3)
        #expect(done.isMet)
        #expect(done.fraction == 1)
        #expect(done.done == 3)
    }
}
