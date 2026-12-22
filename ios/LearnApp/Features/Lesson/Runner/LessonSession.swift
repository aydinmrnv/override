import Foundation
import Grading
import Models
import Observation

/// State of one lesson run (docs/19-screens.md, S13): the current step, the graded answers,
/// hearts, and an optional retry queue for wrong answers.
///
/// Steps are teach cards and exercises in lesson order. Teach cards are never graded: the
/// learner reads them and moves on with `continuePastTeachCard()` (no hearts, no XP).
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
        /// A unit checkpoint or test out (S30): no hearts, pass at 80%, XP only on a pass.
        case checkpoint

        var costsHearts: Bool { self == .lesson }
    }

    /// Where the runner is.
    enum Phase: Hashable, Sendable {
        /// Waiting for the learner to answer the current step (or read the current teach card).
        case answering
        /// The current step is graded. The result banner is showing.
        case answered(AnswerResult)
        /// Hearts reached 0. The lesson ends without saving.
        case outOfHearts
        /// A free learner finished a boss level's preview steps (S33). The paywall shows;
        /// a purchase continues in place, otherwise the run ends without saving.
        case previewEnded
        /// Every step is done.
        case finished
    }

    /// One screen of the lesson. A re-queued exercise is a new step with a higher `attempt`.
    struct Step: Hashable, Sendable, Identifiable {
        let item: LessonItem
        /// 0 for the first time the item appears, 1 for its retry.
        let attempt: Int
        /// The most recent teach card before this item in lesson order. A retry keeps the
        /// card of its original position, so "Review the idea" reopens the right one.
        var precedingTeachCard: TeachCard? = nil

        var id: String { "\(item.id)#\(attempt)" }
        /// The exercise, or `nil` for a teach card.
        var exercise: Exercise? { item.exercise }
        /// The teach card, or `nil` for an exercise.
        var teachCard: TeachCard? { item.teachCard }
        /// The live AI step, or `nil` for a teach card or a static exercise.
        var live: LiveStep? { item.live }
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
    /// XP of each graded answer at full value, in the order given (`XPRules.exercise`).
    private(set) var exerciseXP: [Int] = []
    /// Graded steps playable before `previewEnded`, or `nil` for no limit. The runner sets it
    /// for free learners on a boss level (`Lesson.freePreviewSteps`) and clears it on purchase.
    var previewStepLimit: Int?
    /// Called once per heart lost, so the app's `HeartsStore` stays in step with the session.
    @ObservationIgnored var onHeartLost: (() -> Void)?

    /// - Parameters:
    ///   - lesson: The lesson being played.
    ///   - items: Its playable teach cards and exercises, in lesson order.
    ///   - mode: How the lesson was started.
    ///   - hearts: Hearts at the start, or `nil` for unlimited. Ignored unless `mode` costs hearts.
    ///   - requeuesWrongAnswers: Retry queue for wrong answers. Off by default.
    init(
        lesson: Lesson,
        items: [LessonItem],
        mode: Mode = .lesson,
        hearts: Int? = nil,
        requeuesWrongAnswers: Bool = false
    ) {
        self.lesson = lesson
        self.mode = mode
        self.requeuesWrongAnswers = requeuesWrongAnswers
        var lastTeachCard: TeachCard?
        self.steps = items.map { item in
            defer { if let card = item.teachCard { lastTeachCard = card } }
            return Step(item: item, attempt: 0, precedingTeachCard: lastTeachCard)
        }
        self.hearts = mode.costsHearts ? hearts.map { max(0, $0) } : nil
        self.phase = items.isEmpty ? .finished : .answering
    }

    /// A lesson made only of exercises.
    convenience init(
        lesson: Lesson,
        exercises: [Exercise],
        mode: Mode = .lesson,
        hearts: Int? = nil,
        requeuesWrongAnswers: Bool = false
    ) {
        self.init(
            lesson: lesson,
            items: exercises.map(LessonItem.exercise),
            mode: mode,
            hearts: hearts,
            requeuesWrongAnswers: requeuesWrongAnswers
        )
    }

    // MARK: - Reading

    /// The step on screen, or `nil` once the lesson ended.
    var currentStep: Step? {
        switch phase {
        case .answering, .answered: steps.indices.contains(index) ? steps[index] : nil
        case .outOfHearts, .previewEnded, .finished: nil
        }
    }

    /// The result banner's answer, while it shows.
    var currentResult: AnswerResult? {
        if case .answered(let result) = phase { return result }
        return nil
    }

    /// The guide the graded exercise is based on, for the banner's "Based on" link. A live
    /// step's result has none.
    var currentSource: BasedOn? {
        guard let result = currentResult, let exercise = currentStep?.exercise,
              exercise.id == result.exerciseId else { return nil }
        return exercise.item.basedOn.first
    }

    /// Steps finished, for the progress bar. The answered step counts as done.
    var completedSteps: Int {
        switch phase {
        case .answering: index
        case .answered: index + 1
        case .outOfHearts, .previewEnded: index + 1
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

    var mistakes: Int { answers.count - correctCount }

    /// Graded steps in the lesson, for the checkpoint score ("11 of 13").
    var questionCount: Int { steps.count(where: { $0.item.isGraded }) }

    /// The graded question on screen, one-based. Teach cards don't count.
    var questionNumber: Int { max(1, steps.prefix(stepNumber).count(where: { $0.item.isGraded })) }

    /// Whether a checkpoint run passes at the current score (80%, rounded up).
    var passesCheckpoint: Bool {
        CheckpointRules.passed(correct: correctCount, total: questionCount)
    }

    /// XP for this lesson if it completes now: half on replay and review, perfect bonus
    /// only in `.lesson` mode with no mistakes (docs/14-gamification.md, XP).
    var lessonXP: LessonXP {
        if isBoss {
            return XPRules.boss(stepsPassed: correctCount, isReplay: mode != .lesson)
        }
        return XPRules.lesson(exerciseXP: exerciseXP, mistakes: mistakes, isReplay: mode != .lesson)
    }

    /// A boss level: XP per step passed, free preview, "Boss level beaten".
    var isBoss: Bool { lesson.step == .boss }

    /// The teach card the result banner reopens with "Review the idea": the most recent teach
    /// card before the exercise on screen in lesson order (a retry uses its original position).
    /// `nil` when no teach card came before it.
    var reviewableTeachCard: TeachCard? {
        guard let step = currentStep, step.item.isGraded else { return nil }
        return step.precedingTeachCard
    }

    /// Quitting on the first step before any answer skips the confirmation (S13).
    var canQuitWithoutConfirmation: Bool { index == 0 && answers.isEmpty }

    // MARK: - Actions

    /// Records the graded answer for the current step and shows the result.
    /// Ignored unless the session is waiting for an answer to that step (a live step accepts
    /// its own result or its saved version's).
    ///
    /// - Parameter xp: The answer's XP at full value. `nil` uses the static rule for the
    ///   exercise's type. Live steps pass their own (Teach It Back, Prompt Duel).
    func record(_ result: AnswerResult, xp: Int? = nil) {
        guard phase == .answering, let step = currentStep, step.item.accepts(answerFor: result.exerciseId) else { return }
        answers.append(result)
        let type = step.exercise?.type ?? step.live?.exerciseType ?? .multipleChoice
        exerciseXP.append(max(0, xp ?? XPRules.exercise(type, isCorrect: result.isCorrect)))
        phase = .answered(result)
        guard !result.isCorrect else { return }
        if result.tier.wrongAnswerCostsHeart, let hearts, hearts > 0 {
            self.hearts = hearts - 1
            onHeartLost?()
        }
        if requeuesWrongAnswers, step.attempt == 0 {
            steps.append(Step(item: step.item, attempt: step.attempt + 1, precedingTeachCard: step.precedingTeachCard))
        }
    }

    /// "Got it" on a teach card: moves to the next step. Teach cards are never graded, so
    /// nothing is recorded, no heart is lost, and no XP is earned. Ignored unless a teach card
    /// is on screen.
    func continuePastTeachCard() {
        guard phase == .answering, currentStep?.teachCard != nil else { return }
        moveToNextStep()
    }

    /// Continue on the result banner: ends the lesson when hearts ran out, otherwise moves
    /// to the next step or finishes. Ignored while no result is showing.
    func advance() {
        guard case .answered = phase else { return }
        if hearts == 0 {
            phase = .outOfHearts
            return
        }
        if let previewStepLimit, answers.count >= previewStepLimit, index + 1 < steps.count {
            phase = .previewEnded
            return
        }
        moveToNextStep()
    }

    /// Goes on after the boss preview once the learner bought the paid plan and the runner
    /// cleared `previewStepLimit`. Ignored otherwise.
    func continueAfterPreview() {
        guard phase == .previewEnded, previewStepLimit == nil else { return }
        moveToNextStep()
    }

    /// Picks the lesson up again after running out of hearts: a heart came back while the
    /// out of hearts sheet was open, or the learner went unlimited. Moves to the next step
    /// (docs/19-screens.md, S42 "Keep going"). Ignored unless out of hearts, or when
    /// `hearts` is 0.
    ///
    /// - Parameter hearts: Hearts available now, or `nil` for unlimited.
    func resume(hearts: Int?) {
        guard phase == .outOfHearts, hearts.map({ $0 > 0 }) ?? true else { return }
        self.hearts = hearts.map { min($0, Hearts.maximum) }
        moveToNextStep()
    }

    /// Starts a fresh session at `index` with `answers` already given, for a resumed boss
    /// level (`BossRunStore`). Step XP follows the static rule for each step's type.
    func restore(index: Int, answers: [AnswerResult]) {
        guard self.index == 0, self.answers.isEmpty, steps.indices.contains(index) else { return }
        let graded = steps[..<index].filter { $0.item.isGraded }
        self.answers = answers
        exerciseXP = zip(graded, answers).map { step, answer in
            let type = step.exercise?.type ?? step.live?.exerciseType ?? .multipleChoice
            return XPRules.exercise(type, isCorrect: answer.isCorrect)
        }
        self.index = index
        phase = .answering
    }

    private func moveToNextStep() {
        index += 1
        phase = index < steps.count ? .answering : .finished
    }
}
