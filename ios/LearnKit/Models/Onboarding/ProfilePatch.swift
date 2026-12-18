import Foundation

/// The `PATCH /me` body (`PatchMeBodySchema` in `backend/supabase/functions/_shared/schemas/me.ts`,
/// docs/13-backend-api.md): onboarding answers, the daily goal, and the time zone. Fields that
/// are `nil` are left out, so the server keeps what it has.
public struct ProfilePatch: Codable, Hashable, Sendable {
    /// How often the learner uses AI: `daily`, `weekly`, `sometimes`, or `rarely`.
    public var experienceLevel: String?
    /// What the learner uses AI for most: `work`, `school`, `writing`, `coding`, or `everyday`.
    public var goal: String?
    public var dailyGoalMinutes: Int?
    /// IANA time zone name.
    public var timezone: String?

    public init(experienceLevel: String? = nil, goal: String? = nil, dailyGoalMinutes: Int? = nil, timezone: String? = nil) {
        self.experienceLevel = experienceLevel
        self.goal = goal
        self.dailyGoalMinutes = dailyGoalMinutes
        self.timezone = timezone
    }

    /// The patch for the learner's onboarding answers and the device time zone.
    public init(answers: OnboardingAnswers, timeZone: TimeZone) {
        self.init(
            experienceLevel: answers.frequency?.apiValue,
            goal: answers.purpose?.rawValue,
            dailyGoalMinutes: answers.dailyGoal.minutes,
            timezone: timeZone.identifier
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(experienceLevel, forKey: .experienceLevel)
        try container.encodeIfPresent(goal, forKey: .goal)
        try container.encodeIfPresent(dailyGoalMinutes, forKey: .dailyGoalMinutes)
        try container.encodeIfPresent(timezone, forKey: .timezone)
    }

    private enum CodingKeys: String, CodingKey {
        case experienceLevel, goal, dailyGoalMinutes, timezone
    }
}

extension AIUseFrequency {
    /// The value stored in `profiles.experience_level` (docs/13-backend-api.md).
    public var apiValue: String {
        switch self {
        case .everyDay: "daily"
        case .fewTimesAWeek: "weekly"
        case .nowAndThen: "sometimes"
        case .hardlyEver: "rarely"
        }
    }
}
