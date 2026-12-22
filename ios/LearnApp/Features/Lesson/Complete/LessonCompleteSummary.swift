import Foundation
import Models

/// What the lesson complete screen shows (docs/19-screens.md, S29): XP with its bonuses,
/// accuracy, time, hearts left, and the streak change. Built once when the lesson finishes so
/// the numbers do not move while the screen is up.
nonisolated struct LessonCompleteSummary: Hashable, Sendable {
    /// The AI reaction line under the stats (S29, item 6).
    enum Reaction: Hashable, Sendable {
        /// No wrong answer.
        case perfect
        /// At least `goodAccuracyPercent` right.
        case good
        /// Below `goodAccuracyPercent`.
        case rough
    }

    /// The streak before and after this lesson, from `ProgressStore`. `nil` (the goal was not
    /// met yet, or was already met today) hides the streak row.
    struct StreakChange: Hashable, Sendable {
        let from: Int
        let to: Int

        /// Where the count on screen starts: a new streak shows 1 day from the start.
        var countsFrom: Int { max(1, from) }
    }

    /// Lowest accuracy that still gets the "good" reaction.
    static let goodAccuracyPercent = 70

    let xp: LessonXP
    let correctCount: Int
    let answerCount: Int
    /// Time from the first step to the last, in seconds.
    let duration: TimeInterval
    /// Hearts left, or `nil` when hearts are not tracked (paid, replay, review).
    let heartsLeft: Int?
    /// Replay or review: half XP, no perfect bonus (S29, replay variant).
    let isReplay: Bool
    /// Only set when this lesson grew the streak.
    let streak: StreakChange?
    /// The last 7 days, today included. Only set together with `streak`.
    let week: StreakWeek?
    /// Today's lessons toward the daily goal, this one included. `nil` hides the goal strip.
    let goal: DailyGoal.DayProgress?
    /// A boss level: the title reads "Boss level beaten" (S29, `.boss` variant).
    var isBoss = false
    /// The unit's number when this lesson was the last one of its unit to be finished: the
    /// title reads "Unit 3 complete" (S29, `.unitComplete` variant).
    let completedUnit: Int?

    init(
        xp: LessonXP,
        correctCount: Int,
        answerCount: Int,
        duration: TimeInterval,
        heartsLeft: Int?,
        isReplay: Bool,
        streak: StreakChange? = nil,
        week: StreakWeek? = nil,
        goal: DailyGoal.DayProgress? = nil,
        isBoss: Bool = false,
        completedUnit: Int? = nil
    ) {
        self.xp = xp
        self.answerCount = max(0, answerCount)
        self.correctCount = max(0, min(correctCount, self.answerCount))
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.heartsLeft = heartsLeft
        self.isReplay = isReplay
        self.streak = streak.flatMap { $0.to > $0.from ? $0 : nil }
        self.week = self.streak == nil ? nil : week
        self.goal = goal
        self.completedUnit = completedUnit
        self.isBoss = isBoss
    }

    /// Reads the numbers of a lesson that just finished.
    @MainActor
    init(
        session: LessonSession, duration: TimeInterval, streak: StreakChange? = nil, week: StreakWeek? = nil,
        goal: DailyGoal.DayProgress? = nil, completedUnit: Int? = nil
    ) {
        self.init(
            xp: session.lessonXP,
            correctCount: session.correctCount,
            answerCount: session.answers.count,
            duration: duration,
            heartsLeft: session.hearts,
            isReplay: session.mode != .lesson,
            streak: streak,
            week: week,
            goal: goal,
            isBoss: session.isBoss,
            completedUnit: completedUnit
        )
    }

    /// The number of the unit that `lessonId` finishes: every lesson the unit needs is now
    /// complete, and this one was the last. `nil` otherwise. Units count in path order
    /// (`PathOrder`, like `PathModel`).
    static func unitCompleted(
        by lessonId: String, completedBefore: Set<String>, units: [Models.Unit], plan: LearningPlan? = nil,
        topics: [String: PlanTopic] = [:]
    ) -> Int? {
        let entries = PathOrder(units: units, plan: plan, topics: topics).entries
        guard !completedBefore.contains(lessonId),
              let index = entries.firstIndex(where: { $0.requiredLessonIds.contains(lessonId) }),
              completedBefore.union([lessonId]).isSuperset(of: entries[index].requiredLessonIds)
        else { return nil }
        return index + 1
    }

    var mistakes: Int { answerCount - correctCount }

    /// Percent of graded answers that were right, rounded down so one mistake never shows
    /// as 100%. A lesson with no graded answer counts as 100%.
    var accuracyPercent: Int {
        answerCount == 0 ? 100 : correctCount * 100 / answerCount
    }

    /// How full the goal ring was before this lesson, 0 to 1. The ring fills from here.
    var goalFractionBefore: Double {
        guard let goal, goal.target > 0 else { return 0 }
        return min(1, max(0, Double(goal.done - 1) / Double(goal.target)))
    }

    var reaction: Reaction {
        if mistakes == 0 { return .perfect }
        return accuracyPercent >= Self.goodAccuracyPercent ? .good : .rough
    }

    /// Whole seconds, rounded down.
    var durationSeconds: Int { Int(duration) }

    /// "4:12": minutes and two-digit seconds. Minutes keep counting past an hour ("75:03").
    var formattedDuration: String {
        let seconds = durationSeconds
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
