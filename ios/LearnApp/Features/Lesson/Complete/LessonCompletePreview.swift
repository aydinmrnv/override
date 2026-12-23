import Models

/// Summaries for previews and UI tests.
enum LessonCompletePreview {
    static let perfect = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 10, 10, 10, 10, 10], mistakes: 0, isReplay: false),
        correctCount: 6,
        answerCount: 6,
        duration: 252,
        heartsLeft: 5,
        isReplay: false,
        streak: .init(from: 7, to: 8),
        week: week(streakDays: 8),
        goal: DailyGoal(lessonsPerDay: 2).progress(lessonsDone: 2)
    )

    static let replay = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 0, 10, 0, 10, 0], mistakes: 3, isReplay: true),
        correctCount: 3,
        answerCount: 6,
        duration: 301,
        heartsLeft: nil,
        isReplay: true,
        goal: DailyGoal(lessonsPerDay: 3).progress(lessonsDone: 1)
    )

    private static func week(streakDays: Int) -> StreakWeek {
        let today = LocalDay(year: 2026, month: 12, day: 22)
        return StreakWeek(streak: Streak(current: streakDays, longest: streakDays, lastActiveDay: today), goalDays: [], today: today)
    }

    /// The last lesson of a unit, on the first day of a streak.
    static let unit = LessonCompleteSummary(
        xp: XPRules.lesson(exerciseXP: [10, 10, 0, 10], mistakes: 1, isReplay: false),
        correctCount: 3,
        answerCount: 4,
        duration: 136,
        heartsLeft: 4,
        isReplay: false,
        streak: .init(from: 0, to: 1),
        week: week(streakDays: 1),
        goal: DailyGoal(lessonsPerDay: 1).progress(lessonsDone: 1),
        completedUnit: 3
    )
}
