import Foundation

// Payloads for the prompting exercise types (docs/12-data-models.md, "Prompting payloads
// (pivot)"). The pipeline validates every item before it ships, so decoding here stays
// lenient (synthesized Codable) and grading treats any out-of-range key as wrong, never a crash.

/// A Multiple Choice item.
public typealias MultipleChoice = ExerciseEnvelope<MultipleChoicePayload>
/// A Sort It item.
public typealias SortIt = ExerciseEnvelope<SortItPayload>
/// A Tap the Part item.
public typealias TapThePart = ExerciseEnvelope<TapThePartPayload>
/// A Pick the Better Prompt item.
public typealias PickBetterPrompt = ExerciseEnvelope<PickBetterPromptPayload>
/// A Build the Prompt item.
public typealias BuildThePrompt = ExerciseEnvelope<BuildThePromptPayload>
/// A Predict What the AI Will Say item.
public typealias PredictAISays = ExerciseEnvelope<PredictAISaysPayload>
/// A Spot the Hallucination item.
public typealias SpotHallucination = ExerciseEnvelope<SpotHallucinationPayload>

/// Who a piece of text comes from.
public enum SpanRole: String, Codable, Hashable, Sendable {
    case user, ai, source
}

/// A tappable piece of text: a sentence or phrase of a prompt, an AI answer, or a source.
public struct TextSpan: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let text: String
    public let role: SpanRole
    /// Starts a new paragraph (`break` in JSON).
    public let startsParagraph: Bool?

    public init(id: String, text: String, role: SpanRole, startsParagraph: Bool? = nil) {
        self.id = id
        self.text = text
        self.role = role
        self.startsParagraph = startsParagraph
    }

    private enum CodingKeys: String, CodingKey {
        case id, text, role
        case startsParagraph = "break"
    }
}

/// `multipleChoice` payload.
public struct MultipleChoicePayload: ExercisePayload {
    public static let exerciseType = ExerciseType.multipleChoice

    public let prompt: String
    public let options: [String]
    public let answerIndex: Int

    public init(prompt: String, options: [String], answerIndex: Int) {
        self.prompt = prompt
        self.options = options
        self.answerIndex = answerIndex
    }
}

/// `sortIt` payload: every item belongs in exactly one group.
public struct SortItPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.sortIt

    public struct Group: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let label: String

        public init(id: String, label: String) {
            self.id = id
            self.label = label
        }
    }

    public struct Item: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let text: String
        /// The id of the correct group.
        public let group: String

        public init(id: String, text: String, group: String) {
            self.id = id
            self.text = text
            self.group = group
        }
    }

    public let prompt: String
    public let groups: [Group]
    public let items: [Item]

    public init(prompt: String, groups: [Group], items: [Item]) {
        self.prompt = prompt
        self.groups = groups
        self.items = items
    }
}

/// `tapThePart` payload.
public struct TapThePartPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.tapThePart

    public let prompt: String
    public let spans: [TextSpan]
    public let answerSpanIds: [String]
    public let allowsMultiple: Bool

    public init(prompt: String, spans: [TextSpan], answerSpanIds: [String], allowsMultiple: Bool) {
        self.prompt = prompt
        self.spans = spans
        self.answerSpanIds = answerSpanIds
        self.allowsMultiple = allowsMultiple
    }
}

/// One turn of a short chat, for follow-up mode.
public struct ChatTurn: Codable, Hashable, Sendable {
    public let role: SpanRole
    public let text: String

    public init(role: SpanRole, text: String) {
        self.role = role
        self.text = text
    }
}

/// A real recorded output for one option, shown after answering.
public struct RecordedOptionOutput: Codable, Hashable, Sendable {
    public let option: Int
    public let text: String

    public init(option: Int, text: String) {
        self.option = option
        self.text = text
    }
}

/// `pickBetterPrompt` payload, with optional follow-up mode.
public struct PickBetterPromptPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.pickBetterPrompt

    public enum Mode: String, Codable, Hashable, Sendable {
        case single, followUp
    }

    public let mode: Mode?
    public let conversation: [ChatTurn]?
    public let goal: String
    public let options: [String]
    public let answerIndex: Int
    public let whyBetter: String
    public let recordedOutputs: [RecordedOptionOutput]?

    public init(
        mode: Mode? = nil,
        conversation: [ChatTurn]? = nil,
        goal: String,
        options: [String],
        answerIndex: Int,
        whyBetter: String,
        recordedOutputs: [RecordedOptionOutput]? = nil
    ) {
        self.mode = mode
        self.conversation = conversation
        self.goal = goal
        self.options = options
        self.answerIndex = answerIndex
        self.whyBetter = whyBetter
        self.recordedOutputs = recordedOutputs
    }

    public var isFollowUp: Bool { mode == .followUp }
}

/// `buildThePrompt` payload: fill labeled slots from a chip bank.
public struct BuildThePromptPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.buildThePrompt

    public struct Slot: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let label: String
        public let required: Bool
        /// Chip ids accepted in this slot.
        public let accepted: [String]

        public init(id: String, label: String, required: Bool, accepted: [String]) {
            self.id = id
            self.label = label
            self.required = required
            self.accepted = accepted
        }
    }

    public struct Chip: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let text: String
        /// A chip that must never be used (for example, pasting private data).
        public let never: Bool?

        public init(id: String, text: String, never: Bool? = nil) {
            self.id = id
            self.text = text
            self.never = never
        }

        public var isNever: Bool { never == true }
    }

    public struct RecordedOutput: Codable, Hashable, Sendable {
        public let chipIds: [String]
        public let text: String

        public init(chipIds: [String], text: String) {
            self.chipIds = chipIds
            self.text = text
        }
    }

    public let goal: String
    public let slots: [Slot]
    public let chips: [Chip]
    public let recordedOutputs: [RecordedOutput]?

    public init(goal: String, slots: [Slot], chips: [Chip], recordedOutputs: [RecordedOutput]? = nil) {
        self.goal = goal
        self.slots = slots
        self.chips = chips
        self.recordedOutputs = recordedOutputs
    }

    public func chip(id: String) -> Chip? { chips.first { $0.id == id } }
}

/// A real recorded model response.
public struct RecordedResponse: Codable, Hashable, Sendable {
    public let model: String
    public let text: String

    public init(model: String, text: String) {
        self.model = model
        self.text = text
    }
}

/// `predictAISays` payload.
public struct PredictAISaysPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.predictAISays

    public let spans: [TextSpan]
    public let question: String
    public let options: [String]
    public let answerIndex: Int
    public let recordedOutput: RecordedResponse

    public init(spans: [TextSpan], question: String, options: [String], answerIndex: Int, recordedOutput: RecordedResponse) {
        self.spans = spans
        self.question = question
        self.options = options
        self.answerIndex = answerIndex
        self.recordedOutput = recordedOutput
    }
}

/// `spotHallucination` payload. The source is part of the exercise, so the key is checkable.
public struct SpotHallucinationPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.spotHallucination

    public struct AnswerSpan: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let text: String
        public let role: SpanRole
        /// Source span ids that support this claim. Empty means unsupported.
        public let supportedBy: [String]

        public init(id: String, text: String, role: SpanRole = .ai, supportedBy: [String]) {
            self.id = id
            self.text = text
            self.role = role
            self.supportedBy = supportedBy
        }
    }

    public struct AIVoice: Codable, Hashable, Sendable {
        public let claim: String
        public let caughtLine: String?

        public init(claim: String, caughtLine: String? = nil) {
            self.claim = claim
            self.caughtLine = caughtLine
        }
    }

    public let task: String
    public let source: [TextSpan]
    public let answer: [AnswerSpan]
    public let hasHallucination: Bool
    public let hallucinationSpanIds: [String]
    public let hallucinationType: String?
    public let diagnosisOptions: [String]?
    public let diagnosisAnswerIndex: Int?
    public let fixOptions: [String]?
    public let fixAnswerIndex: Int?
    public let ai: AIVoice?

    public init(
        task: String,
        source: [TextSpan],
        answer: [AnswerSpan],
        hasHallucination: Bool,
        hallucinationSpanIds: [String],
        hallucinationType: String? = nil,
        diagnosisOptions: [String]? = nil,
        diagnosisAnswerIndex: Int? = nil,
        fixOptions: [String]? = nil,
        fixAnswerIndex: Int? = nil,
        ai: AIVoice? = nil
    ) {
        self.task = task
        self.source = source
        self.answer = answer
        self.hasHallucination = hasHallucination
        self.hallucinationSpanIds = hallucinationSpanIds
        self.hallucinationType = hallucinationType
        self.diagnosisOptions = diagnosisOptions
        self.diagnosisAnswerIndex = diagnosisAnswerIndex
        self.fixOptions = fixOptions
        self.fixAnswerIndex = fixAnswerIndex
        self.ai = ai
    }
}
