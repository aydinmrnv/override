import Foundation
import Models
import SwiftData
import Testing
@testable import LearnApp

/// A clock and time zone the tests move by hand.
private final class ProgressClock {
    var now: Date
    var timeZone: TimeZone

    init(_ iso: String, zone: String = "America/Los_Angeles") {
        now = try! Date(iso, strategy: .iso8601)
        timeZone = TimeZone(identifier: zone)!
    }

    func set(_ iso: String, zone: String? = nil) {
        now = try! Date(iso, strategy: .iso8601)
        if let zone { timeZone = TimeZone(identifier: zone)! }
    }
}

@MainActor
struct ProgressStoreTests {
    private func makeDefaults() -> UserDefaults {
        let name = "ProgressStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func makeStore(
        container: ModelContainer? = nil,
        defaults: UserDefaults? = nil,
        shared: UserDefaults? = nil,
        clock: ProgressClock,
        isPaid: Bool = false
    ) throws -> ProgressStore {
        ProgressStore(
            container: try container ?? ProgressSchema.container(inMemory: true),
            defaults: defaults ?? makeDefaults(),
            sharedDefaults: shared,
            isPaid: isPaid,
            now: { clock.now },
            timeZone: { clock.timeZone }
        )
    }

    @discardableResult
    private func complete(_ store: ProgressStore, _ lessonId: String = "u01-l01", xp: Int = 30, replay: Bool = false) -> ProgressStore.CompletionResult {
        store.recordLessonCompletion(lessonId: lessonId, xp: xp, accuracyPercent: 100, isReplay: replay)
    }

    @Test func practiceDaysAreTheDaysWithAFinishedLesson() throws {
        let clock = ProgressClock("2026-12-17T09:00:00-08:00")
        let store = try makeStore(clock: clock)
        #expect(store.practiceDays.isEmpty)
        complete(store)
        complete(store, "u01-l02")
        clock.set("2026-12-19T09:00:00-08:00")
        complete(store, "u01-l03")
        #expect(store.practiceDays == [
            LocalDay(year: 2026, month: 12, day: 17), LocalDay(year: 2026, month: 12, day: 19),
        ])
        store.reset()
        #expect(store.practiceDays.isEmpty)
    }

    private func snapshot(_ ids: [String], xp: Int = 200) -> ProgressSnapshot {
        ProgressSnapshot(
            lessons: ids.map {
                .init(lessonId: $0, completedAt: Date(timeIntervalSince1970: 1_797_494_400), xp: 60, accuracy: 0.8)
            },
            streak: StreakSummary(current: 3, longest: 8, lastActiveDate: "2026-12-17", freezes: 1),
            xp: .init(total: xp),
            dailyGoalMinutes: 10
        )
    }

    private let units = [
        Models.Unit(id: "u01", title: "One", concepts: [], basedOn: [], lessonIds: ["u01-l01", "u01-l02"],
                    checkpointLessonId: "u01-cp", bossLessonId: "u01-boss"),
        Models.Unit(id: "u02", title: "Two", concepts: [], basedOn: [], lessonIds: ["u02-l01", "u02-l02"],
                    checkpointLessonId: "u02-cp", bossLessonId: "u02-boss"),
    ]

    private func path(_ units: [Models.Unit]) -> [PathOrder.Entry] {
        units.map { PathOrder.Entry(unit: $0, isInPlan: true, topic: nil, optionalLessonIds: []) }
    }

    @Test func restoresAnAccountsProgress() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(store.restore(snapshot(["u01-l01"]), path: path(units)))
        #expect(store.completedLessonIds == ["u01-l01"])
        #expect(store.totalXP == 200)
        #expect(store.streakDays == 3)
        #expect(store.streak.longest == 8)
        #expect(store.streak.freezes == 1)
        #expect(store.mostRecentCompletedLessonId == "u01-l01")
        #expect(snapshot([]).dailyGoal == .two)
    }

    @Test func aRestoredCheckpointMarksEverythingBeforeIt() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(store.restore(snapshot(["u02-cp"]), path: path(units)))
        #expect(store.completedLessonIds == ["u01-l01", "u01-l02", "u01-cp", "u02-l01", "u02-l02", "u02-cp"])
        #expect(store.mostRecentCompletedLessonId == nil)
    }

    @Test func aRestoredCheckpointFollowsPathOrderNotIds() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(store.restore(snapshot(["u02-cp"]), path: path(units.reversed())))
        #expect(store.completedLessonIds == ["u02-l01", "u02-l02", "u02-cp"])
    }

    @Test func aRestoredCheckpointFollowsThePlan() throws {
        let entries = [
            PathOrder.Entry(unit: units[1], isInPlan: true, topic: nil, optionalLessonIds: ["u02-l01"]),
            PathOrder.Entry(unit: units[0], isInPlan: false, topic: .web, optionalLessonIds: []),
        ]
        let inPlan = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(inPlan.restore(snapshot(["u02-cp"]), path: entries))
        #expect(inPlan.completedLessonIds == ["u02-l02", "u02-cp"])
        // Outside the plan a checkpoint says nothing about the plan's units.
        let outside = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(outside.restore(snapshot(["u01-cp"]), path: entries))
        #expect(outside.completedLessonIds == ["u01-l01", "u01-l02", "u01-cp"])
    }

    @Test func restoreNeverAddsToADeviceWithProgress() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        complete(store, xp: 30)
        #expect(!store.restore(snapshot(["u01-l02"]), path: path(units)))
        #expect(store.completedLessonIds == ["u01-l01"])
        #expect(store.totalXP == 30)
        let empty = try makeStore(clock: ProgressClock("2026-12-18T09:00:00-08:00"))
        #expect(!empty.restore(snapshot([]), path: path(units)))
    }

    @Test func snapshotDecodesTheServerShape() throws {
        let json = """
        {"lessons":[{"lessonId":"u01-l01","completedAt":"2026-12-17T08:00:00.000Z","xp":60,"accuracy":null}],
         "streak":{"current":1,"longest":1,"lastActiveDate":"2026-12-17","freezes":0},
         "xp":{"total":60},"dailyGoalMinutes":null}
        """
        let decoded = try JSONDecoder().decode(ProgressSnapshot.self, from: Data(json.utf8))
        #expect(decoded.lessons.first?.completedAt == Date(timeIntervalSince1970: 1_797_494_400))
        #expect(decoded.dailyGoal == nil)
    }

    @Test func startsEmpty() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        #expect(store.streakDays == 0)
        #expect(store.lessonsToday == 0)
        #expect(store.totalXP == 0)
        #expect(store.completedLessonIds.isEmpty)
        #expect(store.mostRecentCompletedLessonId == nil)
        #expect(store.dailyGoal == .default)
        #expect(!store.goalProgress.isMet)
    }

    @Test func firstLessonMeetsTheDefaultGoalAndStartsTheStreak() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        let result = complete(store, xp: 40)
        #expect(result.metDailyGoal)
        #expect(result.streakGrowth?.from == 0)
        #expect(result.streakGrowth?.to == 1)
        #expect(store.streakDays == 1)
        #expect(store.lessonsToday == 1)
        #expect(store.totalXP == 40)
        #expect(store.completedLessonIds == ["u01-l01"])
        #expect(store.mostRecentCompletedLessonId == "u01-l01")
        // A second lesson the same day adds XP but not streak.
        let second = complete(store, "u01-l02", xp: 20)
        #expect(second.streakGrowth == nil)
        #expect(!second.metDailyGoal)
        #expect(store.streakDays == 1)
        #expect(store.totalXP == 60)
        #expect(store.mostRecentCompletedLessonId == "u01-l02")
    }

    @Test func aTwoLessonGoalGrowsTheStreakOnTheSecondLesson() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        store.setDailyGoal(lessonsPerDay: 2)
        let first = complete(store)
        #expect(first.streakGrowth == nil)
        #expect(first.goalProgress.done == 1)
        #expect(store.streakDays == 0)
        let second = complete(store, "u01-l02")
        #expect(second.metDailyGoal)
        #expect(second.streakGrowth?.to == 1)
    }

    @Test func replaysCountTowardTheGoalAndStreak() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        let result = complete(store, xp: 15, replay: true)
        #expect(result.streakGrowth?.to == 1)
        #expect(store.totalXP == 15)
    }

    @Test func todayResetsAtLocalMidnight() throws {
        let clock = ProgressClock("2026-12-17T23:59:00-08:00")
        let store = try makeStore(clock: clock)
        complete(store)
        #expect(store.lessonsToday == 1)
        clock.set("2026-12-18T00:01:00-08:00")
        store.refresh()
        #expect(store.lessonsToday == 0)
        #expect(store.streakDays == 1)
        #expect(complete(store, "u01-l02").streakGrowth?.to == 2)
    }

    @Test func aMissedDayResetsTheStreakOnRefresh() throws {
        let clock = ProgressClock("2026-12-17T09:00:00-08:00")
        let store = try makeStore(clock: clock)
        complete(store)
        clock.set("2026-12-19T09:00:00-08:00")
        store.refresh()
        #expect(store.streakDays == 0)
        #expect(store.lastSettlement == .lost(previous: 1))
        #expect(store.streak.longest == 1)
    }

    @Test func paidLearnersGetMonthlyFreezesThatSaveAMissedDay() throws {
        let clock = ProgressClock("2026-12-17T09:00:00-08:00")
        let store = try makeStore(clock: clock, isPaid: true)
        #expect(store.streak.freezes == 2)
        complete(store)
        clock.set("2026-12-19T09:00:00-08:00")
        store.refresh()
        #expect(store.streakDays == 1)
        #expect(store.streak.freezes == 1)
        #expect(store.lastSettlement == .freezesUsed(count: 1, streak: 1))
    }

    @Test func becomingPaidGrantsFreezes() throws {
        let store = try makeStore(clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        #expect(store.streak.freezes == 0)
        store.setPaid(true)
        #expect(store.streak.freezes == 2)
    }

    @Test func travelUsesTheTimeZoneAtEachLesson() throws {
        let clock = ProgressClock("2026-12-17T20:00:00-08:00")
        let store = try makeStore(clock: clock)
        complete(store) // 12-17 in Los Angeles
        // Two hours later in Tokyo: already 12-18 there, a new day.
        clock.set("2026-12-18T15:00:00+09:00", zone: "Asia/Tokyo")
        store.refresh()
        #expect(store.lessonsToday == 0)
        #expect(complete(store, "u01-l02").streakGrowth?.to == 2)
    }

    @Test func progressSurvivesRelaunch() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("progress-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let defaults = makeDefaults()
        let clock = ProgressClock("2026-12-17T09:00:00-08:00")

        do {
            let store = try makeStore(container: try ProgressSchema.container(url: url), defaults: defaults, clock: clock)
            store.setDailyGoal(lessonsPerDay: 2)
            complete(store, xp: 30)
            complete(store, "u01-l02", xp: 20)
            #expect(store.streakDays == 1)
        }

        clock.set("2026-12-18T08:00:00-08:00")
        let relaunched = try makeStore(container: try ProgressSchema.container(url: url), defaults: defaults, clock: clock)
        #expect(relaunched.dailyGoal.lessonsPerDay == 2)
        #expect(relaunched.streakDays == 1)
        #expect(relaunched.streak.longest == 1)
        #expect(relaunched.totalXP == 50)
        #expect(relaunched.completedLessonIds == ["u01-l01", "u01-l02"])
        #expect(relaunched.mostRecentCompletedLessonId == "u01-l02")
        #expect(relaunched.lessonsToday == 0)
    }

    @Test func publishesTheStreakForTheWidget() throws {
        let shared = makeDefaults()
        let store = try makeStore(shared: shared, clock: ProgressClock("2026-12-17T09:00:00-08:00"))
        #expect(shared.integer(forKey: ProgressStore.widgetStreakKey) == 0)
        #expect(!shared.bool(forKey: ProgressStore.widgetGoalMetKey))
        complete(store)
        #expect(shared.integer(forKey: ProgressStore.widgetStreakKey) == 1)
        #expect(shared.bool(forKey: ProgressStore.widgetGoalMetKey))
    }

    @Test func resetDeletesEverythingAndSurvivesRelaunch() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("reset-\(UUID().uuidString).store")
        defer { try? FileManager.default.removeItem(at: url) }
        let defaults = makeDefaults()
        let shared = makeDefaults()
        let clock = ProgressClock("2026-12-17T09:00:00-08:00")
        do {
            let store = try makeStore(container: try ProgressSchema.container(url: url), defaults: defaults, shared: shared, clock: clock)
            store.setDailyGoal(lessonsPerDay: 1)
            complete(store)
            #expect(store.streakDays == 1)
            store.setDailyGoal(lessonsPerDay: 3)
            store.reset()
            #expect(store.streakDays == 0)
            #expect(store.totalXP == 0)
            #expect(store.lessonsToday == 0)
            #expect(store.completedLessonIds.isEmpty)
            #expect(store.mostRecentCompletedLessonId == nil)
            #expect(store.dailyGoal == .default)
            #expect(shared.integer(forKey: ProgressStore.widgetStreakKey) == 0)
            #expect(!shared.bool(forKey: ProgressStore.widgetGoalMetKey))
        }
        let relaunched = try makeStore(container: try ProgressSchema.container(url: url), defaults: defaults, clock: clock)
        #expect(relaunched.streakDays == 0)
        #expect(relaunched.totalXP == 0)
        #expect(relaunched.completedLessonIds.isEmpty)
        #expect(relaunched.dailyGoal == .default)
    }
}
