import Foundation
import Grading
import Models

// Typed bodies for the `/ai` endpoint group (docs/13-backend-api.md, AI). They mirror the zod
// schemas in `backend/supabase/functions/_shared/schemas/ai.ts` field for field.

/// `POST /ai/teach-back` body (`TeachItBackRequestSchema`).
nonisolated struct TeachItBackRequest: Codable, Equatable, Sendable {
    let exerciseId: String
    let answer: String
}

/// `POST /ai/prompt-duel` body (`PromptDuelRequestSchema`).
nonisolated struct PromptDuelRequest: Codable, Equatable, Sendable {
    let goalId: String
    let prompt: String
}

/// `POST /ai/prompt-duel` response (`PromptDuelResponseSchema`, docs/12-data-models.md
/// PromptDuelResponse as built in #72).
nonisolated struct PromptDuelResponse: Codable, Equatable, Sendable {
    /// What the literal assistant answered.
    let answer: String
    /// The goal's stored checks on `answer` (tier B).
    let requirementResults: [RequirementResult]
    /// Advisory 1 to 5. `nil` when the scoring call failed; the answer and checks still count.
    let promptScore: Int?
    let missingIdeas: [String]
    let betterPrompt: String?
    let promptVersion: String
    let sparksRemaining: Int
}

/// `POST /ai/explain-bug` body (`ExplainRequestSchema`). `itemId` is the Spot the
/// Hallucination item the learner explains.
nonisolated struct ExplainRequest: Codable, Equatable, Sendable {
    let itemId: String
    let answer: String
}

/// `POST /ai/teach-back` and `/ai/explain-bug` response (`TeachItBackResponseSchema`,
/// docs/12-data-models.md `TeachItBackResponse`).
nonisolated struct RubricResponse: Codable, Equatable, Sendable {
    /// Computed by the backend in code from the grader's per-item marks.
    let result: XPRules.ExplainOutcome
    /// The first stored key idea the answer missed. `nil` on a pass.
    let missingIdea: String?
    /// One sentence of advice from the grader. It never changes `result`.
    let correction: String
    /// The stored reference explanation, sent when the answer did not pass.
    let referenceExplanation: String?
    let promptVersion: String
    let sparksRemaining: Int
}

/// Why a live call didn't return a result. Each case leads to a saved version or the out of
/// Sparks sheet (`LiveRules.outcome(forErrorCode:)`).
nonisolated enum LiveAIFailure: Error, Equatable, Sendable {
    case offline
    case server(code: String)

    init(_ error: any Error) {
        switch error {
        case APIError.server(_, let code): self = .server(code: code)
        case APIError.timeout, APIError.invalidResponse: self = .server(code: "AI_UNAVAILABLE")
        default: self = .offline
        }
    }

    var outcome: LiveFailureOutcome {
        switch self {
        case .offline: .fallback(.offline)
        case .server(let code): LiveRules.outcome(forErrorCode: code)
        }
    }
}
