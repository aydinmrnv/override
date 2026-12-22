import Foundation

/// The plan questions while they are being answered (docs/19-screens.md, S3).
public struct PlanDraft: Codable, Hashable, Sendable {
    public var experience: BuildExperience?
    public var aiUse: AICodingUse?
    public var goal: PlanGoal?
    /// `nil` until answered. Empty means "None of these yet".
    public var knownTopics: Set<PlanTopic>?

    public init(
        experience: BuildExperience? = nil,
        aiUse: AICodingUse? = nil,
        goal: PlanGoal? = nil,
        knownTopics: Set<PlanTopic>? = nil
    ) {
        self.experience = experience
        self.aiUse = aiUse
        self.goal = goal
        self.knownTopics = knownTopics
    }

    /// The answers a plan was made from, to change them.
    public init(_ answers: PlanAnswers) {
        self.init(experience: answers.experience, aiUse: answers.aiUse, goal: answers.goal, knownTopics: Set(answers.knownTopics))
    }

    /// The answers, once every question has one.
    public var answers: PlanAnswers? {
        guard let experience, let aiUse, let goal, let knownTopics else { return nil }
        return PlanAnswers(experience: experience, aiUse: aiUse, goal: goal, knownTopics: knownTopics)
    }
}
