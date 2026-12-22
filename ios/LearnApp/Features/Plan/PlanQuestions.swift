import Models

/// The questions a plan is built from, in order (docs/19-screens.md, S3).
enum PlanQuestion: Hashable, Sendable, CaseIterable {
    case experience
    case aiUse
    case goal
    case knownTopics

    /// The answer's option keys, for analytics. Never typed text.
    func answerKey(in draft: PlanDraft) -> String? {
        switch self {
        case .experience: draft.experience?.rawValue
        case .aiUse: draft.aiUse?.rawValue
        case .goal: draft.goal?.rawValue
        case .knownTopics:
            draft.knownTopics.map { known in
                known.isEmpty ? "none" : PlanTopic.askedAbout.filter(known.contains).map(\.rawValue).joined(separator: ",")
            }
        }
    }
}

/// The answer labels, in plain words.
enum PlanAnswerLabels {
    static func label(for experience: BuildExperience) -> String {
        switch experience {
        case .nothingYet: String(localized: "Nothing yet", comment: "Plan question: what you have built so far.")
        case .somethingSmall: String(localized: "Something small, for myself or a course", comment: "Plan question: what you have built so far.")
        case .usedByOthers: String(localized: "An app or site that other people use", comment: "Plan question: what you have built so far.")
        case .softwareJob: String(localized: "Building software is my job", comment: "Plan question: what you have built so far.")
        }
    }

    static func label(for aiUse: AICodingUse) -> String {
        switch aiUse {
        case .notYet: String(localized: "I don't yet", comment: "Plan question: how you use AI to write code.")
        case .chat: String(localized: "I copy code from a chat, like ChatGPT or Claude", comment: "Plan question: how you use AI to write code.")
        case .agent: String(localized: "An agent works in my project, like Claude Code or Cursor", comment: "Plan question: how you use AI to write code.")
        }
    }

    static func label(for goal: PlanGoal) -> String {
        switch goal {
        case .buildApp: String(localized: "Build and launch my own app", comment: "Plan question: what you want most.")
        case .codeWithAgents: String(localized: "Get more out of coding agents", comment: "Plan question: what you want most.")
        case .designSystems: String(localized: "Design systems that hold up", comment: "Plan question: what you want most.")
        case .learnFoundations: String(localized: "Understand how software works", comment: "Plan question: what you want most.")
        }
    }

    /// Something concrete per topic, so a learner can tell whether they know it. Only for
    /// `PlanTopic.askedAbout`.
    static func label(for topic: PlanTopic) -> String {
        switch topic {
        case .web: String(localized: "What happens when a browser loads a page", comment: "Plan question: what you could explain to a friend.")
        case .systemDesign: String(localized: "Why a busy site needs a cache or a load balancer", comment: "Plan question: what you could explain to a friend.")
        case .data: String(localized: "How to get data out of a database with SQL", comment: "Plan question: what you could explain to a friend.")
        case .computerScience: String(localized: "Why some code gets slow with a lot of data", comment: "Plan question: what you could explain to a friend.")
        case .git: String(localized: "What a commit, a branch, and a pull request are", comment: "Plan question: what you could explain to a friend.")
        case .agents, .operations, .security, .aiFeatures: ""
        }
    }
}
