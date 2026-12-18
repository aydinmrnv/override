import Foundation
import OSLog

// Live exercise definitions (docs/12-data-models.md: promptDuel goal, teachItBack). The backend
// grades against `backend/supabase/functions/_shared/content/live.json`; the app bundles a byte for
// byte copy (`live-content.json`, checked by a test) so it can show the question, the goal, the
// requirement list, and a model answer, and can re-run requirement checks on device.

/// One deterministic check on AI output text (docs/12-data-models.md, "Fixed checks").
/// Mirrors `FixedCheckSchema` in `backend/supabase/functions/_shared/checks.ts`.
public struct FixedCheck: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: String, Codable, Hashable, Sendable {
        case bulletCount, wordCount, lineCount, includesAll, includesAny, excludesAll
        case matchesPattern, validJSON, endsWithQuestion
    }

    public let id: String
    public let label: String
    public let kind: Kind
    public let equals: Int?
    public let min: Int?
    public let max: Int?
    public let values: [String]?
    public let pattern: String?
    public let requiredKeys: [String]?

    public init(
        id: String,
        label: String,
        kind: Kind,
        equals: Int? = nil,
        min: Int? = nil,
        max: Int? = nil,
        values: [String]? = nil,
        pattern: String? = nil,
        requiredKeys: [String]? = nil
    ) {
        self.id = id
        self.label = label
        self.kind = kind
        self.equals = equals
        self.min = min
        self.max = max
        self.values = values
        self.pattern = pattern
        self.requiredKeys = requiredKeys
    }
}

/// A Prompt Duel goal: what the learner's prompt must get the AI to produce.
public struct PromptDuelGoal: Codable, Hashable, Sendable, Identifiable {
    public struct Rubric: Codable, Hashable, Sendable {
        public let keyIdeas: [String]
        public let version: String

        public init(keyIdeas: [String], version: String) {
            self.keyIdeas = keyIdeas
            self.version = version
        }
    }

    public let id: String
    public let goal: String
    public let source: [TextSpan]?
    /// The prompt cap for this goal (at most 400).
    public let maxPromptChars: Int
    public let chips: [String]?
    public let requirements: [FixedCheck]
    public let rubric: Rubric
    public let referencePrompt: String
    public let weakPrompts: [String]
    public let fallbackId: String

    public init(
        id: String,
        goal: String,
        source: [TextSpan]? = nil,
        maxPromptChars: Int,
        chips: [String]? = nil,
        requirements: [FixedCheck],
        rubric: Rubric,
        referencePrompt: String,
        weakPrompts: [String] = [],
        fallbackId: String
    ) {
        self.id = id
        self.goal = goal
        self.source = source
        self.maxPromptChars = maxPromptChars
        self.chips = chips
        self.requirements = requirements
        self.rubric = rubric
        self.referencePrompt = referencePrompt
        self.weakPrompts = weakPrompts
        self.fallbackId = fallbackId
    }
}

/// A Teach It Back question, or a Spot the Hallucination Explain step (same shape): graded by
/// the backend against the stored reference and rubric (tier C).
public struct RubricItem: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let question: String
    /// A prompt, an AI answer, or a source shown with the question.
    public let context: String?
    public let referenceExplanation: String
    public let keyIdeas: [String]
    public let misconceptions: [String]
    public let fallbackId: String

    public init(
        id: String,
        question: String,
        context: String? = nil,
        referenceExplanation: String,
        keyIdeas: [String],
        misconceptions: [String],
        fallbackId: String
    ) {
        self.id = id
        self.question = question
        self.context = context
        self.referenceExplanation = referenceExplanation
        self.keyIdeas = keyIdeas
        self.misconceptions = misconceptions
        self.fallbackId = fallbackId
    }

    /// Answers longer than this are refused by the backend (docs/06-ai-system.md, input caps).
    public static let maxAnswerChars = 300
}

/// Every live definition the app knows, by id.
public struct LiveContent: Codable, Hashable, Sendable {
    public static let resourceName = "live-content"

    public let formatVersion: Int
    public let promptDuel: [PromptDuelGoal]
    public let teachItBack: [RubricItem]
    /// Explain steps, keyed by the Spot the Hallucination item's id.
    public let explain: [RubricItem]

    public init(formatVersion: Int = 1, promptDuel: [PromptDuelGoal] = [], teachItBack: [RubricItem] = [], explain: [RubricItem] = []) {
        self.formatVersion = formatVersion
        self.promptDuel = promptDuel
        self.teachItBack = teachItBack
        self.explain = explain
    }

    public static let empty = LiveContent()

    public func promptDuelGoal(id: String) -> PromptDuelGoal? { promptDuel.first { $0.id == id } }
    public func teachItBack(id: String) -> RubricItem? { teachItBack.first { $0.id == id } }
    public func explain(itemId: String) -> RubricItem? { explain.first { $0.id == itemId } }

    /// The copy bundled in the app. Missing or broken: no live definitions, so every live step
    /// plays its saved version.
    public static func bundled(in bundle: Bundle = .main) -> LiveContent {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else { return .empty }
        do {
            return try JSONDecoder().decode(LiveContent.self, from: Data(contentsOf: url))
        } catch {
            Logger(subsystem: "LearnKit", category: "Content")
                .warning("Live content failed to decode: \(String(describing: error), privacy: .public)")
            return .empty
        }
    }
}
