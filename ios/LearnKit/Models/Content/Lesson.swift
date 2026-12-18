import Foundation

/// A lesson: an ordered list of exercise refs (docs/12-data-models.md, Lesson).
public struct Lesson: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let unitId: String
    public let title: String
    public let step: LessonStep
    public let estimatedMinutes: Int
    /// The lesson's primary source (docs/18-lesson-plan.md). Optional.
    public let basedOn: [BasedOn]?
    public let exercises: [LessonExerciseRef]
    /// Boss levels: graded steps a free learner can play before the paywall (S33). Teach
    /// cards don't count. `nil` for other lessons.
    public let freePreviewSteps: Int?

    public init(
        id: String,
        unitId: String,
        title: String,
        step: LessonStep,
        estimatedMinutes: Int,
        basedOn: [BasedOn]? = nil,
        exercises: [LessonExerciseRef],
        freePreviewSteps: Int? = nil
    ) {
        self.id = id
        self.unitId = unitId
        self.title = title
        self.step = step
        self.estimatedMinutes = estimatedMinutes
        self.basedOn = basedOn
        self.exercises = exercises
        self.freePreviewSteps = freePreviewSteps
    }
}

/// The lesson's place in the 4-step rhythm, or a checkpoint or boss level.
/// `learnIdea` and `fixFollowUp` are the prompting steps (docs/18-lesson-plan.md); `learnByHand` and
/// `fixByHand` are the pre-pivot names and still decode.
public enum LessonStep: String, Codable, Hashable, Sendable, CaseIterable {
    case learnIdea, directAI, checkAI, fixFollowUp, checkpoint, boss
    case learnByHand, fixByHand
}

/// One entry in a lesson's `exercises` array, keyed by `kind`.
///
/// Unknown kinds decode to `.unknown` so newer content never breaks an older app.
public enum LessonExerciseRef: Codable, Hashable, Sendable {
    /// A hand-authored item, by id. `explain` adds the live Explain step (Spot the Bug).
    case staticExercise(id: String, explain: Bool = false)
    /// An item drawn from a generated pool.
    case pool(PoolRef)
    /// A teach card, by id.
    case teachCard(id: String)
    /// A live AI exercise with its pre-generated fallback.
    case live(LiveRef)
    /// A kind this build doesn't know. Skipped by the lesson runner.
    case unknown(kind: String)

    public struct PoolRef: Codable, Hashable, Sendable {
        /// The exercise type of the pool (`spotTheBug`, `codeReview`, ...).
        public let pool: String
        public let concept: String
        public let difficulty: Int
        public let explain: Bool?

        public init(pool: String, concept: String, difficulty: Int, explain: Bool? = nil) {
            self.pool = pool
            self.concept = concept
            self.difficulty = difficulty
            self.explain = explain
        }
    }

    public struct LiveRef: Codable, Hashable, Sendable {
        /// The live exercise type (`promptDuel`, `teachItBack`, `buildChallenge`). The id field
        /// that goes with each type is `LIVE_REF_ID_FIELDS` in `pipeline/src/pack.ts`.
        public let type: String
        /// Prompt Duel goal id.
        public let goalId: String?
        public let challengeId: String?
        /// Teach It Back item id.
        public let exerciseId: String?
        public let fallbackId: String

        public init(
            type: String,
            goalId: String? = nil,
            challengeId: String? = nil,
            exerciseId: String? = nil,
            fallbackId: String
        ) {
            self.type = type
            self.goalId = goalId
            self.challengeId = challengeId
            self.exerciseId = exerciseId
            self.fallbackId = fallbackId
        }
    }

    private enum CodingKeys: String, CodingKey {
        case kind, id, explain
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try container.decode(String.self, forKey: .kind)
        switch kind {
        case "static":
            self = .staticExercise(
                id: try container.decode(String.self, forKey: .id),
                explain: try container.decodeIfPresent(Bool.self, forKey: .explain) ?? false
            )
        case "pool":
            self = .pool(try PoolRef(from: decoder))
        case "teachCard":
            self = .teachCard(id: try container.decode(String.self, forKey: .id))
        case "live":
            self = .live(try LiveRef(from: decoder))
        default:
            self = .unknown(kind: kind)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .staticExercise(let id, let explain):
            try container.encode("static", forKey: .kind)
            try container.encode(id, forKey: .id)
            if explain { try container.encode(true, forKey: .explain) }
        case .pool(let ref):
            try container.encode("pool", forKey: .kind)
            try ref.encode(to: encoder)
        case .teachCard(let id):
            try container.encode("teachCard", forKey: .kind)
            try container.encode(id, forKey: .id)
        case .live(let ref):
            try container.encode("live", forKey: .kind)
            try ref.encode(to: encoder)
        case .unknown(let kind):
            try container.encode(kind, forKey: .kind)
        }
    }
}
