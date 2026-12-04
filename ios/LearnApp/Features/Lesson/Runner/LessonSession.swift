import Foundation
import Grading
import Models
import Observation

/// State of one lesson run (docs/19-screens.md, S13): the current step, the graded answers,
/// hearts, and an optional retry queue for wrong answers.
///
/// The session never grades. Exercise views call `Grading` and the runner hands the
/// `AnswerResult` to `record(_:)`.
@Observable
final class LessonSession {
    /// How the lesson was started. Hearts are only lost in `.lesson`.
    enum Mode: Hashable, Sendable {
        /// A normal lesson. Wrong answers cost a heart (free learners).
        case lesson
        /// A completed lesson played again: half XP, no hearts lost.
        case replay
        /// A replay started from the out of hearts flow. Same rules as replay.
        case review

        var costsHearts: Bool { self == .lesson }
    }

    /// Where the runner is.
    enum Phase: Hashable, Sendable {
        /// Waiting for the learner to answer the current step.
        case answering
        /// The current step is graded. The result banner is showing.
        case answered(AnswerResult)
        /// Hearts reached 0. The lesson ends without saving.
        case outOfHearts
        /// Every step is done.
        case finished
    }

    /// One screen of the lesson. A re-queued exercise is a new step with a higher `attempt`.
    struct Step: Hashable, Sendable, Identifiable {
        let exercise: Exercise
        /// 0 for the first time the exercise appears, 1 for its retry.
        let attempt: Int

        var id: String { "\(exercise.id)#\(attempt)" }
    }

    let lesson: Lesson
    let mode: Mode
    /// When on, each wrong answer puts the exercise once more at the end of the lesson.
    /// Off at launch (docs/19-screens.md, S13: wrong answers are not re-queued).
    let requeuesWrongAnswers: Bool

    private(set) var steps: [Step]
    private(set) var index = 0
    private(set) var phase: Phase
    /// Every graded answer, in the order given (retries included).
    private(set) var answers: [AnswerResult] = []
    /// Hearts left, or `nil` when hearts are not tracked (paid learners, replay, review).
    private(set) var hearts: Int?

    /// - Parameters:
    ///   - lesson: The lesson being played.
    ///   - exercises: Its playable exercises, in lesson order.
    ///   - mode: How the lesson was started.
    ///   - hearts: Hearts at the start, or `nil` for unlimited. Ignored unless `mode` costs hearts.
    ///   - requeuesWrongAnswers: Retry queue for wrong answers. Off by default.
    init(
        lesson: Lesson,
        exercises: [Exercise],
        mode: Mode = .lesson,
        hearts: Int? = nil,
        requeuesWrongAnswers: Bool = false
    ) {
        self.lesson = lesson
        self.mode = mode
        self.requeuesWrongAnswers = requeuesWrongAnswers
        self.steps = exercises.map { Step(exercise: $0, attempt: 0) }
        self.hearts = mode.costsHearts ? hearts.map { max(0, $0) } : nil
        self.phase = exercises.isEmpty ? .finished : .answering
    }

    // MARK: - Reading

    /// The step on screen, or `nil` once the lesson ended.
    var currentStep: Step? {
        switch phase {
        case .answering, .answered: steps.indices.contains(index) ? steps[index] : nil
        case .outOfHearts, .finished: nil
        }
    }

    /// The result banner's answer, while it shows.
    var currentResult: AnswerResult? {
        if case .answered(let result) = phase { return result }
        return nil
    }

    /// Steps finished, for the progress bar. The answered step counts as done.
    var completedSteps: Int {
        switch phase {
        case .answering: index
        case .answered: index + 1
        case .outOfHearts: index + 1
        case .finished: steps.count
        }
    }

    /// Progress from 0 to 1. The total grows when a step is re-queued.
    var progress: Double {
        steps.isEmpty ? 1 : Double(completedSteps) / Double(steps.count)
    }

    /// One-based number of the step on screen, for "Step 4 of 12".
    var stepNumber: Int { min(index + 1, steps.count) }

    var correctCount: Int { answers.count(where: \.isCorrect) }

    /// True when the lesson has no playable step.
    var isEmpty: Bool { steps.isEmpty }

    /// Quitting on the first step before any answer skips the confirmation (S13).
    var canQuitWithoutConfirmation: Bool { index == 0 && answers.isEmpty }

    // MARK: - Actions

    /// Records the graded answer for the current step and shows the result.
    /// Ignored unless the session is waiting for an answer to that exercise.
    func record(_ result: AnswerResult) {
        guard phase == .answering, let step = currentStep, step.exercise.id == result.exerciseId else { return }
        answers.append(result)
        phase = .answered(result)
        guard !result.isCorrect else { return }
        if let hearts { self.hearts = max(0, hearts - 1) }
        if requeuesWrongAnswers, step.attempt == 0 {
            steps.append(Step(exercise: step.exercise, attempt: step.attempt + 1))
        }
    }

    /// Continue on the result banner: ends the lesson when hearts ran out, otherwise moves
    /// to the next step or finishes. Ignored while no result is showing.
    func advance() {
        guard case .answered = phase else { return }
        if hearts == 0 {
            phase = .outOfHearts
            return
        }
        index += 1
        phase = index < steps.count ? .answering : .finished
    }
}
