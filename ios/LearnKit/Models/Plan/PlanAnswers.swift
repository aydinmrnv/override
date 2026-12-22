import Foundation

/// A group of units in the lesson pool (`topic` in `content/plans.json`).
public enum PlanTopic: String, Codable, Hashable, Sendable, CaseIterable {
    case web
    case agents
    case systemDesign
    case data
    case computerScience
    case git
    case operations
    case security
    case aiFeatures

    /// The topics onboarding asks about, few enough for one screen. `agents` comes from
    /// `AICodingUse` instead, and the others count as new to the learner.
    public static let askedAbout: [PlanTopic] = [.web, .systemDesign, .data, .computerScience, .git]
}

/// "What have you built so far?" (docs/19-screens.md, S3)
public enum BuildExperience: String, Codable, Hashable, Sendable, CaseIterable {
    case nothingYet
    case somethingSmall
    case usedByOthers
    case softwareJob

    /// Whether the learner has put software in front of other people.
    public var hasShipped: Bool { self == .usedByOthers || self == .softwareJob }
}

/// "How do you use AI to write code?" (docs/19-screens.md, S3)
public enum AICodingUse: String, Codable, Hashable, Sendable, CaseIterable {
    case notYet
    case chat
    case agent
}

/// "What do you want most?" (docs/19-screens.md, S3). Picks the plan template.
public enum PlanGoal: String, Codable, Hashable, Sendable, CaseIterable {
    case buildApp
    case codeWithAgents
    case designSystems
    case learnFoundations
}

/// The onboarding answers a plan is built from (docs/04-curriculum.md, Tailored plans).
public struct PlanAnswers: Codable, Hashable, Sendable {
    public var experience: BuildExperience
    public var aiUse: AICodingUse
    public var goal: PlanGoal
    /// Topics the learner says they could explain to a friend, without repeats, in a fixed order.
    public private(set) var knownTopics: [PlanTopic]

    public init(experience: BuildExperience, aiUse: AICodingUse, goal: PlanGoal, knownTopics: Set<PlanTopic> = []) {
        self.experience = experience
        self.aiUse = aiUse
        self.goal = goal
        self.knownTopics = PlanTopic.askedAbout.filter(knownTopics.contains)
    }

    /// The lesson level that is still new to the learner in `topic`, 1 to 3.
    ///
    /// Only the learner's own answer about a topic raises it. A software job alone doesn't:
    /// plenty of working developers never needed a load balancer.
    public func startLevel(in topic: PlanTopic) -> Int {
        let knows = topic == .agents ? aiUse == .agent : knownTopics.contains(topic)
        guard knows else { return 1 }
        return experience.hasShipped ? 3 : 2
    }
}
