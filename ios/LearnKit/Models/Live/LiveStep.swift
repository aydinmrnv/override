import Foundation

/// A live AI step in a lesson (docs/19-screens.md, "Live AI rules"), with the definition the app
/// shows and the saved version it plays when live AI is not available.
public struct LiveStep: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// Teach It Back: one sentence, graded against a stored rubric (tier C).
        case teachItBack(RubricItem)
        /// The live Explain step after a Spot the Hallucination item (tier C, S22). Adds no XP
        /// of its own; its saved version is "Pick the best explanation", built from the rubric.
        case explain(RubricItem)
        /// Prompt Duel: the learner's prompt goes to a real model; stored checks score the
        /// answer (tier B) and a stored rubric gives an advisory prompt score (tier C).
        case promptDuel(PromptDuelGoal)
    }

    public let kind: Kind
    /// The static, verified item played offline, out of Sparks, or at the daily cap.
    public let fallback: Exercise?

    public init(kind: Kind, fallback: Exercise?) {
        self.kind = kind
        self.fallback = fallback
    }

    /// Unique within a lesson, and never equal to a static exercise id.
    public var id: String {
        switch kind {
        case .teachItBack(let item): "live.teachItBack.\(item.id)"
        case .explain(let item): "live.explain.\(item.id)"
        case .promptDuel(let goal): "live.promptDuel.\(goal.id)"
        }
    }

    public var exerciseType: ExerciseType {
        switch kind {
        case .teachItBack: .teachItBack
        case .explain: .spotHallucination
        case .promptDuel: .promptDuel
        }
    }

    /// The Explain step never costs a heart and adds no XP, even in its saved version (S22).
    public var isExplain: Bool {
        if case .explain = kind { return true }
        return false
    }

    /// Sparks one live attempt costs (docs/05-exercise-types.md, Summary).
    public var sparkCost: Int { 1 }
}

/// Why a live step plays its saved version (docs/19-screens.md, "Live AI rules").
public enum LiveFallbackReason: Hashable, Sendable {
    /// No connection.
    case offline
    /// The free or paid daily AI cap is reached (`DAILY_CAP_REACHED`).
    case resting
    /// The learner chose "Use the saved version" when out of Sparks.
    case noSparks
    /// The live call failed (`AI_UNAVAILABLE`, `AI_INVALID_OUTPUT`, `RATE_LIMITED`, timeout).
    /// The backend never charges for a failed call.
    case tripped
    /// This build has no backend configured, or no session yet.
    case unavailable
}

/// How a live step starts when it appears.
public enum LiveStart: Hashable, Sendable {
    case live
    /// Show the out of Sparks sheet first (S43).
    case outOfSparks
    case fallback(LiveFallbackReason)
}

/// What a failed live call leads to.
public enum LiveFailureOutcome: Hashable, Sendable {
    case outOfSparks
    case fallback(LiveFallbackReason)
}

/// The pure rules for live steps (docs/19-screens.md, "Live AI rules").
public enum LiveRules {
    /// The mode a live step starts in. An unknown balance lets the call through, so the
    /// backend's gate decides.
    public static func start(isConfigured: Bool, isOnline: Bool, balance: Int?, cost: Int) -> LiveStart {
        guard isConfigured else { return .fallback(.unavailable) }
        guard isOnline else { return .fallback(.offline) }
        return SparkCheck.canAfford(balance: balance, cost: cost) ? .live : .outOfSparks
    }

    /// Maps a backend error code (`OUT_OF_SPARKS`, ...) to what the step does next.
    /// Anything unexpected is treated as the AI tripping: the learner always gets a way forward.
    public static func outcome(forErrorCode code: String) -> LiveFailureOutcome {
        switch code {
        case "OUT_OF_SPARKS": .outOfSparks
        case "DAILY_CAP_REACHED": .fallback(.resting)
        case "UNAUTHORIZED": .fallback(.unavailable)
        default: .fallback(.tripped)
        }
    }
}

/// The saved version of an Explain step (S22): "Pick the best explanation", with the stored
/// reference explanation and up to two stated misconceptions as options. Graded on device by
/// that fixed key.
public enum ExplainFallback {
    /// Capital first letter and closing punctuation, the same for every option, so style never
    /// gives the answer away. The pipeline's fallback generator does the same (fallbacks.ts).
    static func sentence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let last = trimmed.last else { return trimmed }
        return trimmed.prefix(1).uppercased() + trimmed.dropFirst() + (".!?".contains(last) ? "" : ".")
    }

    public static func exercise(for item: RubricItem, unitId: String) -> Exercise {
        let wrong = item.misconceptions.prefix(2).map(sentence)
        // A stable position for the right option, so a replay looks the same.
        let answerIndex = item.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % (wrong.count + 1)
        var options = wrong
        options.insert(sentence(item.referenceExplanation), at: answerIndex)
        return .multipleChoice(MultipleChoice(
            id: "explain.fallback.\(item.id)",
            unitId: unitId,
            concepts: [],
            difficulty: 1,
            language: .text,
            explanation: item.referenceExplanation,
            payload: MultipleChoicePayload(prompt: String(localized: "Pick the best explanation."), options: options, answerIndex: answerIndex)
        ))
    }
}
