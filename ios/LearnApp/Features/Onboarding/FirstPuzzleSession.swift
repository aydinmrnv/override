import DesignSystem
import Grading
import Models
import Observation

/// State of the onboarding puzzle (docs/19-screens.md, S2). No hearts, no XP.
///
/// A wrong first answer shows the right claim and offers "Try again". A second wrong answer
/// reveals it and moves on. The session never grades: it calls `Grading`.
@Observable
final class FirstPuzzleSession {
    enum Phase: Hashable, Sendable {
        case answering
        /// Right, on any try.
        case correct(FirstPuzzleResult)
        /// First wrong answer: the learner can try again.
        case wrongCanRetry(FirstPuzzleResult)
        /// Second wrong answer: the answer is revealed and the learner continues.
        case revealed(FirstPuzzleResult)
    }

    /// Wrong answers allowed before the reveal.
    static let triesBeforeReveal = 2

    let puzzle: FirstPuzzle
    private(set) var selection: FirstPuzzleAnswer?
    private(set) var phase: Phase = .answering
    private(set) var wrongAnswers = 0
    /// Counts checks, so views can play a haptic and announce each result.
    private(set) var checks = 0

    init(puzzle: FirstPuzzle) {
        self.puzzle = puzzle
    }

    var result: FirstPuzzleResult? {
        switch phase {
        case .answering: nil
        case .correct(let result), .wrongCanRetry(let result), .revealed(let result): result
        }
    }

    var isAnswering: Bool { phase == .answering }
    var canCheck: Bool { isAnswering && selection != nil }
    /// True once the learner caught the made-up claim.
    var solved: Bool { if case .correct = phase { true } else { false } }
    /// True when the learner can leave the puzzle.
    var canContinue: Bool {
        switch phase {
        case .correct, .revealed: true
        case .answering, .wrongCanRetry: false
        }
    }

    /// Selects a claim, or clears it when tapped again.
    func toggle(claimId: String) {
        guard isAnswering else { return }
        selection = selection == .claim(id: claimId) ? nil : .claim(id: claimId)
    }

    func toggleAllSupported() {
        guard isAnswering else { return }
        selection = selection == .allSupported ? nil : .allSupported
    }

    func check() {
        guard canCheck, let selection else { return }
        let result = grade(puzzle, answer: selection)
        checks += 1
        if result.isCorrect {
            phase = .correct(result)
        } else {
            wrongAnswers += 1
            phase = wrongAnswers >= Self.triesBeforeReveal ? .revealed(result) : .wrongCanRetry(result)
        }
    }

    func tryAgain() {
        guard case .wrongCanRetry = phase else { return }
        selection = nil
        phase = .answering
    }

    /// How a claim's card looks. After a check the made-up claim shows as the answer and a
    /// wrong pick shows as wrong.
    func status(ofClaim id: String) -> OptionCard.Status {
        let picked = selection == .claim(id: id)
        guard let result else { return picked ? .selected : .idle }
        if result.hallucinationIds.contains(id) { return .correct }
        return picked ? .incorrect : .idle
    }

    /// Whether a source sentence is highlighted (the one the AI went against), after a check.
    func highlights(sourceId: String) -> Bool {
        result?.ignoredSourceIds.contains(sourceId) ?? false
    }
}
