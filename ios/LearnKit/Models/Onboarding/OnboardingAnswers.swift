import Foundation

/// How often the learner codes with AI (docs/19-screens.md, S3 question 1).
///
/// Personalizes copy and analytics only. It never changes the path (no placement at launch,
/// docs/00-decisions.md, Pivot follow-ups).
public enum AIUseFrequency: String, Codable, Hashable, Sendable, CaseIterable {
    case everyDay
    case fewTimesAWeek
    case nowAndThen
    case hardlyEver
}

/// What the learner wants to build (docs/19-screens.md, S3 question 2). Copy only.
public enum AIUsePurpose: String, Codable, Hashable, Sendable, CaseIterable {
    case work
    case school
    case writing
    case coding
    case everyday
}

/// Lessons per day (docs/19-screens.md, S3 question 3). About 5 minutes per lesson.
public enum DailyGoal: Int, Codable, Hashable, Sendable, CaseIterable {
    case one = 1
    case two = 2
    case three = 3

    /// The default selection in onboarding.
    public static let `default` = DailyGoal.one

    /// Minutes a lesson takes, for `daily_goal_minutes` (docs/12-data-models.md, profiles).
    public static let minutesPerLesson = 5

    public var lessons: Int { rawValue }
    public var minutes: Int { rawValue * Self.minutesPerLesson }
}

/// Everything onboarding asks, kept on the device until accounts sync it with `PATCH /me`.
public struct OnboardingAnswers: Codable, Hashable, Sendable {
    public var frequency: AIUseFrequency?
    public var purpose: AIUsePurpose?
    public var dailyGoal: DailyGoal
    /// Whether the learner caught the made-up claim in the first puzzle (on any try).
    public var solvedFirstPuzzle: Bool?

    public init(
        frequency: AIUseFrequency? = nil,
        purpose: AIUsePurpose? = nil,
        dailyGoal: DailyGoal = .default,
        solvedFirstPuzzle: Bool? = nil
    ) {
        self.frequency = frequency
        self.purpose = purpose
        self.dailyGoal = dailyGoal
        self.solvedFirstPuzzle = solvedFirstPuzzle
    }
}
