import Foundation
import Models
import Observation
import SwiftData
import WidgetKit

/// The learner's progress on this device: completed lessons, XP, the streak, and the daily
/// goal (docs/14-gamification.md; docs/10-ios-app.md, Persistence). Injected through
/// `@Environment(ProgressStore.self)`.
///
/// Wraps the pure `Streak` and `DailyGoal` values with a clock, the device time zone, and
/// SwiftData, so everything survives a relaunch. Sync to the backend arrives with M7; rows
/// carry a `clientEventId` for it.
@Observable
final class ProgressStore {
    static let dailyGoalKey = "progress.dailyGoalLessons"
    /// Shared with the widget through the App Group (`WidgetKeys`).
    static let widgetStreakKey = WidgetKeys.streak
    static let widgetGoalMetKey = WidgetKeys.goalMetToday

    /// What a completed lesson changed, for the lesson complete screen.
    struct CompletionResult: Hashable {
        /// Set when this lesson met the daily goal and grew the streak.
        let streakGrowth: Streak.Growth?
        /// This lesson was the one that met today's goal.
        let metDailyGoal: Bool
        let goalProgress: DailyGoal.DayProgress
    }

    /// The streak as stored. Read `streakDays` for the value today.
    private(set) var streak: Streak
    /// Freezes used or a reset found by the last `refresh()`, for the Home status card.
    /// `nil` once shown or when nothing happened.
    var lastSettlement: Streak.Settlement?
    private(set) var dailyGoal: DailyGoal
    private(set) var lessonsToday = 0
    /// Local time (minutes after midnight) of the first lesson on each of the last 7 active
    /// days, newest first: the learned reminder time comes from these.
    private(set) var recentPracticeMinutes: [Int] = []
    /// Days with at least one finished lesson, for the streak calendar on Profile.
    private(set) var practiceDays: Set<LocalDay> = []
    private(set) var totalXP = 0
    /// Lessons done on each day, for the streak sheet's week.
    private var lessonsByDay: [String: Int] = [:]
    /// Lessons finished at least once, passed checkpoints, and lessons marked by a test out.
    private(set) var completedLessonIds: Set<String> = []
    /// The most recent completed lesson (never a checkpoint), for "Practice without hearts".
    private(set) var mostRecentCompletedLessonId: String?
    /// Paid entitlement: monthly freezes instead of milestone freezes. M6 calls `setPaid(_:)`.
    private(set) var isPaid: Bool

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let sharedDefaults: UserDefaults?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let timeZone: () -> TimeZone

    /// - Parameters:
    ///   - container: The SwiftData container. Tests pass an in-memory one.
    ///   - defaults: Where the daily goal setting is saved.
    ///   - sharedDefaults: App Group defaults the widget reads. `nil` skips the widget update.
    ///   - isPaid: Paid entitlement.
    ///   - now: The clock.
    ///   - timeZone: The learner's time zone. Read at every event, so travel moves the day.
    init(
        container: ModelContainer,
        defaults: UserDefaults = .standard,
        sharedDefaults: UserDefaults? = SharedContainer.sharedDefaults(),
        isPaid: Bool = false,
        now: @escaping () -> Date = Date.init,
        timeZone: @escaping () -> TimeZone = { TimeZone.current }
    ) {
        let context = ModelContext(container)
        self.context = context
        self.defaults = defaults
        self.sharedDefaults = sharedDefaults
        self.isPaid = isPaid
        self.now = now
        self.timeZone = timeZone
        let storedGoal = defaults.integer(forKey: Self.dailyGoalKey)
        self.dailyGoal = storedGoal > 0 ? DailyGoal(lessonsPerDay: storedGoal) : .default
        self.streak = (try? context.fetch(FetchDescriptor<StreakRecord>()))?.first?.streak ?? .empty
        refresh()
    }

    /// The app's store, saved on disk. Falls back to memory if the database cannot open, so
    /// lessons still work (progress is then lost at quit). `nil` only if both fail.
    /// - Parameter now: The clock (`DebugClock.now` in the app, so testers can skip days).
    static func live(now: @escaping () -> Date = Date.init) -> ProgressStore? {
        let container = (try? ProgressSchema.container()) ?? (try? ProgressSchema.container(inMemory: true))
        return container.map { ProgressStore(container: $0, now: now) }
    }

    /// The store for previews: in memory, nothing shared.
    static func preview(defaults: UserDefaults = UserDefaults()) -> ProgressStore? {
        guard let container = try? ProgressSchema.container(inMemory: true) else { return nil }
        return ProgressStore(container: container, defaults: defaults, sharedDefaults: nil)
    }

    // MARK: - Reads

    /// Today in the learner's time zone.
    var today: LocalDay { LocalDay(now(), in: timeZone()) }

    /// The streak length today: 0 when a missed day is not covered by freezes.
    var streakDays: Int { streak.length(on: today) }

    /// The last 7 days, for the streak sheet (S10).
    var streakWeek: StreakWeek {
        let goalDays = lessonsByDay.filter { dailyGoal.progress(lessonsDone: $0.value).isMet }.keys
        return StreakWeek(streak: streak, goalDays: Set(goalDays.compactMap { LocalDay($0) }), today: today)
    }

    var goalProgress: DailyGoal.DayProgress { dailyGoal.progress(lessonsDone: lessonsToday) }

    // MARK: - Writes

    /// Settles missed days (freezes or reset), gives paid monthly freezes, and recounts today.
    /// Called at launch and when the app becomes active.
    func refresh() {
        let today = self.today
        var updated = streak
        let settlement = updated.settle(today: today)
        if isPaid { updated.grantMonthlyFreezes(on: today) }
        if settlement != .unchanged { lastSettlement = settlement }
        if updated != streak { saveStreak(updated) }
        reload(today: today)
        publishToWidget()
    }

    /// Sets the paid entitlement and applies the monthly freezes it brings.
    func setPaid(_ paid: Bool) {
        guard paid != isPaid else { return }
        isPaid = paid
        refresh()
    }

    /// Changes the daily goal. Takes effect today; a goal already met stays met.
    func setDailyGoal(lessonsPerDay: Int) {
        dailyGoal = DailyGoal(lessonsPerDay: lessonsPerDay)
        defaults.set(dailyGoal.lessonsPerDay, forKey: Self.dailyGoalKey)
        updateStreakForGoal(on: self.today)
        publishToWidget()
    }

    /// Saves a completed lesson and its XP, then grows the streak if this met today's goal.
    /// Replays and reviews count toward the goal and the streak.
    @discardableResult
    func recordLessonCompletion(lessonId: String, xp: Int, accuracyPercent: Int, isReplay: Bool) -> CompletionResult {
        recordCompletion(lessonId: lessonId, xp: xp, accuracyPercent: accuracyPercent, isReplay: isReplay,
                         reason: isReplay ? XPReason.replay : XPReason.lesson)
    }

    private func recordCompletion(lessonId: String, xp: Int, accuracyPercent: Int, isReplay: Bool, reason: String) -> CompletionResult {
        let date = now()
        let day = LocalDay(date, in: timeZone())
        reload(today: day)
        let wasMet = goalProgress.isMet
        context.insert(LessonCompletionRecord(
            lessonId: lessonId,
            completedAt: date,
            day: day,
            xp: max(0, xp),
            accuracy: min(max(accuracyPercent, 0), 100),
            isReplay: isReplay
        ))
        if xp > 0 {
            context.insert(XPEventRecord(
                amount: xp,
                reason: reason,
                refId: lessonId,
                createdAt: date,
                day: day
            ))
        }
        try? context.save()
        reload(today: day)
        let growth = updateStreakForGoal(on: day)
        publishToWidget()
        return CompletionResult(
            streakGrowth: growth,
            metDailyGoal: !wasMet && goalProgress.isMet,
            goalProgress: goalProgress
        )
    }

    /// Saves a passed checkpoint (docs/19-screens.md, S31): a completion that counts toward the
    /// daily goal and the streak, its XP, and the unit's `unit_progress` row. A test out also
    /// marks `testOutLessonIds` complete. A failed checkpoint saves nothing.
    @discardableResult
    func recordCheckpointPass(
        lessonId: String,
        unitId: String,
        xp: Int,
        accuracyPercent: Int,
        isRetake: Bool,
        testOutLessonIds: [String]
    ) -> CompletionResult {
        let date = now()
        let unitRecord = (try? context.fetch(FetchDescriptor<UnitProgressRecord>(
            predicate: #Predicate { $0.unitId == unitId }
        )))?.first
        if let unitRecord {
            unitRecord.checkpointPassedAt = date
            if !testOutLessonIds.isEmpty {
                unitRecord.testedOut = true
                unitRecord.testedOutLessonIds = Array(Set(unitRecord.testedOutLessonIds + testOutLessonIds)).sorted()
            }
        } else {
            context.insert(UnitProgressRecord(
                unitId: unitId,
                checkpointLessonId: lessonId,
                checkpointPassedAt: date,
                testedOut: !testOutLessonIds.isEmpty,
                testedOutLessonIds: testOutLessonIds
            ))
        }
        try? context.save()
        return recordCompletion(lessonId: lessonId, xp: xp, accuracyPercent: accuracyPercent,
                                isReplay: isRetake, reason: XPReason.checkpoint)
    }

    /// Adds XP that is not a lesson (a solved Daily Catch): it counts toward total XP, never
    /// toward the daily goal or the streak. A second call with the same reason and `refId`
    /// adds nothing. Returns true when XP was added.
    @discardableResult
    func recordBonusXP(_ amount: Int, reason: String, refId: String) -> Bool {
        guard amount > 0 else { return false }
        let ref: String? = refId
        let existing = (try? context.fetch(FetchDescriptor<XPEventRecord>(
            predicate: #Predicate { $0.reason == reason && $0.refId == ref }
        ))) ?? []
        guard existing.isEmpty else { return false }
        let date = now()
        context.insert(XPEventRecord(amount: amount, reason: reason, refId: refId, createdAt: date, day: LocalDay(date, in: timeZone())))
        try? context.save()
        reload(today: today)
        return true
    }

    /// Fills this device from the account's progress when a returning learner signs in (S1, S5).
    /// Does nothing when the device already has progress, so nothing is counted twice.
    ///
    /// The server stores which checkpoints were passed, not what a test out marked complete. A
    /// checkpoint only passes when everything before it is done or marked, so every lesson before
    /// the last passed checkpoint is marked here. Two exceptions, as on the path: a checkpoint
    /// outside the plan says nothing about other units, and optional lessons were never needed.
    /// - Parameter path: Every unit, in the order this learner's path shows them.
    /// - Returns: Whether anything was restored.
    @discardableResult
    func restore(_ snapshot: ProgressSnapshot, path: [PathOrder.Entry]) -> Bool {
        guard completedLessonIds.isEmpty, totalXP == 0, !snapshot.lessons.isEmpty else { return false }
        for lesson in snapshot.lessons {
            context.insert(LessonCompletionRecord(
                lessonId: lesson.lessonId,
                completedAt: lesson.completedAt,
                day: LocalDay(lesson.completedAt, in: timeZone()),
                xp: lesson.xp,
                accuracy: Int(((lesson.accuracy ?? 1) * 100).rounded()),
                isReplay: false
            ))
        }
        if snapshot.xp.total > 0 {
            let date = now()
            context.insert(XPEventRecord(amount: snapshot.xp.total, reason: XPReason.restored, refId: nil,
                                         createdAt: date, day: LocalDay(date, in: timeZone())))
        }
        let done = Dictionary(snapshot.lessons.map { ($0.lessonId, $0.completedAt) }, uniquingKeysWith: max)
        var before: [String] = []
        for entry in path {
            let unit = entry.unit
            if !entry.isInPlan { before = [] }
            before += entry.requiredLessonIds
            guard let checkpoint = unit.checkpointLessonId else { continue }
            if let passedAt = done[checkpoint] {
                let marked = before.filter { done[$0] == nil }
                context.insert(UnitProgressRecord(
                    unitId: unit.id,
                    checkpointLessonId: checkpoint,
                    checkpointPassedAt: passedAt,
                    testedOut: !marked.isEmpty,
                    testedOutLessonIds: marked
                ))
            }
            before.append(checkpoint)
        }
        try? context.save()
        saveStreak(Streak(
            current: snapshot.streak.current,
            longest: snapshot.streak.longest,
            lastActiveDay: snapshot.streak.lastActiveDate.flatMap { LocalDay($0) },
            freezes: snapshot.streak.freezes
        ))
        refresh()
        return true
    }

    /// Deletes every lesson, XP event and the streak on this device, and puts the daily goal
    /// back to the default (account deletion and guest reset, S45). Sync rows go with them.
    func reset() {
        try? context.delete(model: LessonCompletionRecord.self)
        try? context.delete(model: XPEventRecord.self)
        try? context.delete(model: StreakRecord.self)
        try? context.delete(model: UnitProgressRecord.self)
        try? context.save()
        defaults.removeObject(forKey: Self.dailyGoalKey)
        dailyGoal = .default
        streak = .empty
        lastSettlement = nil
        reload(today: today)
        publishToWidget()
    }

    // MARK: - Private

    enum XPReason {
        static let lesson = "lesson"
        static let replay = "replay"
        static let checkpoint = "checkpoint"
        static let dailyBug = "daily_bug"
        /// The account's XP so far, as one row, on a device that restored it.
        static let restored = "restored"
    }

    /// Counts `day` for the streak when its goal is met.
    @discardableResult
    private func updateStreakForGoal(on day: LocalDay) -> Streak.Growth? {
        guard goalProgress.isMet else { return nil }
        var updated = streak
        let growth = updated.recordGoalMet(on: day, isPaid: isPaid)
        if updated != streak { saveStreak(updated) }
        return growth
    }

    private func saveStreak(_ value: Streak) {
        streak = value
        if let record = (try? context.fetch(FetchDescriptor<StreakRecord>()))?.first {
            record.streak = value
            record.updatedAt = now()
        } else {
            context.insert(StreakRecord(streak: value, updatedAt: now()))
        }
        try? context.save()
    }

    /// Recomputes the totals from SwiftData.
    private func reload(today: LocalDay) {
        let todayKey = today.description
        let completions = (try? context.fetch(FetchDescriptor<LessonCompletionRecord>(
            sortBy: [SortDescriptor(\.completedAt)]
        ))) ?? []
        lessonsByDay = completions.reduce(into: [:]) { $0[$1.day, default: 0] += 1 }
        lessonsToday = lessonsByDay[todayKey] ?? 0
        practiceDays = Set(Set(completions.map(\.day)).compactMap { LocalDay($0) })
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone()
        var firstByDay: [String: Date] = [:]
        for completion in completions where firstByDay[completion.day] == nil {
            firstByDay[completion.day] = completion.completedAt
        }
        recentPracticeMinutes = firstByDay.sorted { $0.key > $1.key }.prefix(7).map { _, date in
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
        let units = (try? context.fetch(FetchDescriptor<UnitProgressRecord>())) ?? []
        let checkpointIds = Set(units.map(\.checkpointLessonId))
        completedLessonIds = Set(completions.map(\.lessonId)).union(units.flatMap(\.testedOutLessonIds))
        mostRecentCompletedLessonId = completions.last { !checkpointIds.contains($0.lessonId) }?.lessonId
        let events = (try? context.fetch(FetchDescriptor<XPEventRecord>())) ?? []
        totalXP = events.reduce(0) { $0 + $1.amount }
    }

    /// Writes the numbers the widget shows and asks it to reload when they changed.
    private func publishToWidget() {
        guard let sharedDefaults else { return }
        let days = streakDays
        let goalMet = goalProgress.isMet
        let day = today.description
        let aliveThrough = streak.aliveThrough?.description
        let changed = sharedDefaults.object(forKey: Self.widgetStreakKey) as? Int != days
            || sharedDefaults.object(forKey: Self.widgetGoalMetKey) as? Bool != goalMet
            || sharedDefaults.string(forKey: WidgetKeys.goalDay) != day
            || sharedDefaults.string(forKey: WidgetKeys.streakAliveThrough) != aliveThrough
        guard changed else { return }
        sharedDefaults.set(days, forKey: Self.widgetStreakKey)
        sharedDefaults.set(goalMet, forKey: Self.widgetGoalMetKey)
        sharedDefaults.set(day, forKey: WidgetKeys.goalDay)
        sharedDefaults.set(aliveThrough, forKey: WidgetKeys.streakAliveThrough)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
