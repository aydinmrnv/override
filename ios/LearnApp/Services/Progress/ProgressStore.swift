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
    /// Shared with the widget through the App Group (M10 reads it).
    static let widgetStreakKey = "widget.streak"
    static let widgetGoalMetKey = "widget.goalMetToday"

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
    private(set) var totalXP = 0
    private(set) var completedLessonIds: Set<String> = []
    /// The most recent completed lesson, for "Practice without hearts".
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
    static func live() -> ProgressStore? {
        let container = (try? ProgressSchema.container()) ?? (try? ProgressSchema.container(inMemory: true))
        return container.map { ProgressStore(container: $0) }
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
                reason: isReplay ? XPReason.replay : XPReason.lesson,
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

    /// Deletes every lesson, XP event and the streak on this device, and puts the daily goal
    /// back to the default (account deletion and guest reset, S45). Sync rows go with them.
    func reset() {
        try? context.delete(model: LessonCompletionRecord.self)
        try? context.delete(model: XPEventRecord.self)
        try? context.delete(model: StreakRecord.self)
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
        lessonsToday = completions.filter { $0.day == todayKey }.count
        completedLessonIds = Set(completions.map(\.lessonId))
        mostRecentCompletedLessonId = completions.last?.lessonId
        let events = (try? context.fetch(FetchDescriptor<XPEventRecord>())) ?? []
        totalXP = events.reduce(0) { $0 + $1.amount }
    }

    /// Writes the numbers the widget shows and asks it to reload when they changed.
    private func publishToWidget() {
        guard let sharedDefaults else { return }
        let days = streakDays
        let goalMet = goalProgress.isMet
        let changed = sharedDefaults.object(forKey: Self.widgetStreakKey) as? Int != days
            || sharedDefaults.object(forKey: Self.widgetGoalMetKey) as? Bool != goalMet
        guard changed else { return }
        sharedDefaults.set(days, forKey: Self.widgetStreakKey)
        sharedDefaults.set(goalMet, forKey: Self.widgetGoalMetKey)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
