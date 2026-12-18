import Foundation
import Models

/// Sample live definitions and stub calls for previews.
enum LivePreviewData {
    static let teachItBack = RubricItem(
        id: "tib_preview",
        question: "Why does a vague prompt like \"write something about our product\" get a bland answer?",
        referenceExplanation: "The model only knows what the prompt tells it. Without the audience, the goal, and the format, it fills the gaps with the most generic choice.",
        keyIdeas: ["the model only has what the prompt gives it", "missing details get filled with generic defaults"],
        misconceptions: ["the model is lazy", "a longer prompt is always better"],
        fallbackId: "mc_preview"
    )

    static let fallback = Exercise.multipleChoice(MultipleChoice(
        id: "mc_preview",
        unitId: "u01",
        concepts: ["context"],
        difficulty: 1,
        language: .text,
        explanation: "The model fills missing details with the most generic choice.",
        payload: MultipleChoicePayload(
            prompt: "Why does a vague prompt get a bland answer?",
            options: ["The model fills the gaps with generic choices", "The model is not trying", "Short prompts are blocked"],
            answerIndex: 0
        )
    ))

    static let teachItBackStep = LiveStep(kind: .teachItBack(teachItBack), fallback: fallback)

    /// A grader that answers after a short pause.
    static func grade(_ outcome: XPRules.ExplainOutcome) -> (String) async throws(LiveAIFailure) -> RubricResponse {
        { _ in
            try? await Task.sleep(for: .seconds(1))
            return RubricResponse(
                result: outcome,
                missingIdea: outcome == .pass ? nil : "missing details get filled with generic defaults",
                correction: outcome == .pass ? "Clear and complete." : "Say what the model does when details are missing.",
                referenceExplanation: outcome == .pass ? nil : teachItBack.referenceExplanation,
                promptVersion: "preview",
                sparksRemaining: 9
            )
        }
    }
}

/// A `LiveAIAPI` for previews and tests: answers with fixed results or fails with a code.
nonisolated struct StubLiveAIAPI: LiveAIAPI {
    var rubric = RubricResponse(
        result: .pass,
        missingIdea: nil,
        correction: "Clear and complete.",
        referenceExplanation: nil,
        promptVersion: "stub",
        sparksRemaining: 9
    )
    var failure: APIError?

    func teachBack(exerciseId: String, answer: String) async throws -> RubricResponse {
        if let failure { throw failure }
        return rubric
    }
}
