import Foundation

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
    /// The questions the learner's plan is built from.
    public var plan: PlanDraft
    public var dailyGoal: DailyGoal
    /// Whether the learner caught the made-up claim in the first puzzle (on any try).
    public var solvedFirstPuzzle: Bool?

    public init(plan: PlanDraft = PlanDraft(), dailyGoal: DailyGoal = .default, solvedFirstPuzzle: Bool? = nil) {
        self.plan = plan
        self.dailyGoal = dailyGoal
        self.solvedFirstPuzzle = solvedFirstPuzzle
    }

    /// Answers saved before the plan questions existed have no `plan`.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plan = try container.decodeIfPresent(PlanDraft.self, forKey: .plan) ?? PlanDraft()
        dailyGoal = try container.decodeIfPresent(DailyGoal.self, forKey: .dailyGoal) ?? .default
        solvedFirstPuzzle = try container.decodeIfPresent(Bool.self, forKey: .solvedFirstPuzzle)
    }

    private enum CodingKeys: String, CodingKey {
        case plan, dailyGoal, solvedFirstPuzzle
    }
}
