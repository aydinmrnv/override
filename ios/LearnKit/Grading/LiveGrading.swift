import Models

// Live results (docs/05-exercise-types.md, tiers B and C). The backend decides the outcome in code
// from stored checks or rubric marks; these only turn it into the runner's `AnswerResult`, which
// never costs a heart (`GradingTier.wrongAnswerCostsHeart`).

/// A Teach It Back or Explain result (tier C). Only a pass counts as correct.
///
/// - Parameters:
///   - stepId: The live step's id, so the runner records it for the right step.
///   - correction: The grader's one sentence, shown as the explanation.
///   - reference: The stored reference explanation, the model answer.
public func rubricResult(
    stepId: String,
    outcome: XPRules.ExplainOutcome,
    correction: String,
    reference: String
) -> AnswerResult {
    AnswerResult(
        exerciseId: stepId,
        isCorrect: outcome == .pass,
        correctAnswer: .text(reference),
        explanation: correction,
        altExplanation: nil,
        tier: .rubric
    )
}
