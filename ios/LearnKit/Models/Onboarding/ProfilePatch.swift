import Foundation

/// The `PATCH /me` body (`PatchMeBodySchema` in `backend/supabase/functions/_shared/schemas/me.ts`,
/// docs/13-backend-api.md): the daily goal, the time zone, and the learner's plan. Fields that
/// are `nil` are left out, so the server keeps what it has.
public struct ProfilePatch: Codable, Hashable, Sendable {
    public var dailyGoalMinutes: Int?
    /// IANA time zone name.
    public var timezone: String?
    /// The plan with the answers it was built from.
    public var learningPlan: LearningPlan?

    public init(dailyGoalMinutes: Int? = nil, timezone: String? = nil, learningPlan: LearningPlan? = nil) {
        self.dailyGoalMinutes = dailyGoalMinutes
        self.timezone = timezone
        self.learningPlan = learningPlan
    }

    /// The patch for the learner's daily goal and the device time zone.
    public init(answers: OnboardingAnswers, timeZone: TimeZone) {
        self.init(dailyGoalMinutes: answers.dailyGoal.minutes, timezone: timeZone.identifier)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(dailyGoalMinutes, forKey: .dailyGoalMinutes)
        try container.encodeIfPresent(timezone, forKey: .timezone)
        try container.encodeIfPresent(learningPlan, forKey: .learningPlan)
    }

    private enum CodingKeys: String, CodingKey {
        case dailyGoalMinutes, timezone, learningPlan
    }
}
