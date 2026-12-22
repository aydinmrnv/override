/// Pure grading functions (docs/05-exercise-types.md, docs/10-ios-app.md).
/// Views never decide correctness themselves: they call `grade` and show the result.
import Models

/// What decided whether an answer was right (docs/05-exercise-types.md, Grading tiers).
public enum GradingTier: Hashable, Sendable {
    /// A. Compared to a stored, pipeline-verified key. Every grader in this module.
    case fixedKey
    /// B. Fixed checks on live model output (Prompt Duel).
    case liveChecks
    /// C. A fixed rubric applied by a model (Teach It Back, Explain steps).
    case rubric

    /// Only a wrong fixed-key answer costs a heart. Live output can vary, so tiers B and C
    /// give XP only (docs/14-gamification.md, Hearts). A pre-generated fallback of a live
    /// exercise is graded by a fixed key, so it follows tier A.
    public var wrongAnswerCostsHeart: Bool { self == .fixedKey }
}

/// The outcome of one answer, with everything the result banner needs.
public struct AnswerResult: Hashable, Sendable {
    /// The correct answer, for the reveal.
    public enum CorrectAnswer: Hashable, Sendable {
        /// The correct option of a choice exercise, with its text.
        case option(index: Int, text: String)
        /// The correct zero-based code lines, ascending.
        case lines([Int])
        /// A readable answer for text exercises (the parts to tap, the sorted groups, the prompt).
        case text(String)
        /// The best choice at one move (one-based) of a session with several moves.
        case move(number: Int, text: String)
        /// Spot the Hallucination with no made-up claim: the answer is "All supported".
        case allSupported
    }

    public let exerciseId: String
    public let isCorrect: Bool
    public let correctAnswer: CorrectAnswer
    public let explanation: String
    public let altExplanation: String?
    /// How this answer was graded. Decides whether a wrong answer costs a heart.
    public let tier: GradingTier

    public init(
        exerciseId: String,
        isCorrect: Bool,
        correctAnswer: CorrectAnswer,
        explanation: String,
        altExplanation: String?,
        tier: GradingTier = .fixedKey
    ) {
        self.tier = tier
        self.exerciseId = exerciseId
        self.isCorrect = isCorrect
        self.correctAnswer = correctAnswer
        self.explanation = explanation
        self.altExplanation = altExplanation
    }

    init(_ item: some ExerciseItem, isCorrect: Bool, correctAnswer: CorrectAnswer) {
        self.init(
            exerciseId: item.id,
            isCorrect: isCorrect,
            correctAnswer: correctAnswer,
            explanation: item.explanation,
            altExplanation: item.altExplanation
        )
    }
}

/// Predict the Output: correct only when the chosen option is the stored (machine-verified)
/// answer. An index outside the options is wrong, never a crash.
public func grade(_ item: PredictOutput, answerIndex: Int) -> AnswerResult {
    let payload = item.payload
    let text = payload.options.indices.contains(payload.answerIndex) ? payload.options[payload.answerIndex] : ""
    return AnswerResult(
        item,
        isCorrect: answerIndex == payload.answerIndex,
        correctAnswer: .option(index: payload.answerIndex, text: text)
    )
}

/// Tap the Line: correct only when the selection is exactly the answer lines (no missing
/// lines, no extra lines). An empty selection is wrong.
public func grade(_ item: TapTheLine, selectedLines: Set<Int>) -> AnswerResult {
    let answer = Set(item.payload.answerLines)
    return AnswerResult(
        item,
        isCorrect: !selectedLines.isEmpty && selectedLines == answer,
        correctAnswer: .lines(answer.sorted())
    )
}
