import Foundation
import Grading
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

    static let explain = RubricItem(
        id: "sh_preview",
        question: "The AI said the pilot cut costs by 40%. Why is that a hallucination?",
        context: "Source: \"The pilot ran for six weeks in two stores. Staff said checkout felt faster.\"\nAI answer: \"The pilot ran for six weeks and cut costs by 40%.\"",
        referenceExplanation: "The source never mentions costs or any percentage. The AI added a number nothing supports.",
        keyIdeas: ["the source never mentions costs", "the AI added an unsupported claim"],
        misconceptions: ["the number is just rounded wrong", "the AI misread the length of the pilot"],
        fallbackId: "sh_preview_fb"
    )

    static let promptDuel = PromptDuelGoal(
        id: "goal_preview",
        goal: "Turn this email into 3 bullet points for your boss. Under 50 words. Keep the deadline.",
        source: [TextSpan(id: "e1", text: "Hi team, the printer moved our proof date, so final photos are now due Friday, March 6. Please send price changes to Sam by Wednesday.", role: .source)],
        maxPromptChars: 400,
        requirements: [
            FixedCheck(id: "r1", label: "3 bullet points", kind: .bulletCount, equals: 3),
            FixedCheck(id: "r2", label: "Under 50 words", kind: .wordCount, max: 49),
            FixedCheck(id: "r3", label: "Keeps the deadline", kind: .includesAny, values: ["March 6", "Friday"]),
        ],
        rubric: .init(keyIdeas: ["states the audience", "states the length", "asks for bullets"], version: "preview"),
        referencePrompt: "Summarize this email for my boss in exactly 3 bullet points, under 50 words. Keep the deadline.",
        fallbackId: "btp_preview"
    )

    nonisolated static let duelResponse = PromptDuelResponse(
        answer: "- Final photos are due Friday, March 6.\n- Send price changes to Sam by Wednesday.\n- The printer moved the proof date.",
        requirementResults: [
            RequirementResult(id: "r1", label: "3 bullet points", passed: true),
            RequirementResult(id: "r2", label: "Under 50 words", passed: true),
            RequirementResult(id: "r3", label: "Keeps the deadline", passed: true),
        ],
        promptScore: 3,
        missingIdeas: ["states the audience"],
        betterPrompt: "Summarize this email for my boss in exactly 3 bullet points, under 50 words. Keep the photo deadline.",
        promptVersion: "preview",
        sparksRemaining: 8
    )

    static let promptDuelStep = LiveStep(kind: .promptDuel(promptDuel), fallback: fallback)

    static let explainStep = LiveStep(kind: .explain(explain), fallback: ExplainFallback.exercise(for: explain, unitId: "u05"))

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

    func explain(itemId: String, answer: String) async throws -> RubricResponse {
        if let failure { throw failure }
        return rubric
    }

    func promptDuel(goalId: String, prompt: String) async throws -> PromptDuelResponse {
        if let failure { throw failure }
        return LivePreviewData.duelResponse
    }
}
