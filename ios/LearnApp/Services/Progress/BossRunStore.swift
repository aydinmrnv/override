import Foundation
import Grading

/// A paid learner's unfinished boss level, so quitting mid-boss resumes on the same step
/// (issue #80, docs/decisions/open/2026-12-18-boss-resume.md). One saved run per boss level,
/// kept in `UserDefaults` until the boss level is finished.
///
/// Only paid `.lesson` runs are saved: the free preview is never saved (S33), and a replay
/// starts from the top.
struct BossRunStore {
    static let storageKey = "boss.unfinishedRuns"

    /// Where a boss run stopped: the next step to play and the graded answers so far.
    struct SavedRun: Codable, Hashable, Sendable {
        struct Answer: Codable, Hashable, Sendable {
            let exerciseId: String
            let isCorrect: Bool
        }

        let stepIndex: Int
        let answers: [Answer]
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func run(for lessonId: String) -> SavedRun? {
        all()[lessonId]
    }

    /// Saves where `session` is, when it is a boss level waiting on its next step.
    func save(_ session: LessonSession) {
        guard session.isBoss, session.mode == .lesson, session.phase == .answering else { return }
        var runs = all()
        runs[session.lesson.id] = SavedRun(
            stepIndex: session.index,
            answers: session.answers.map { .init(exerciseId: $0.exerciseId, isCorrect: $0.isCorrect) }
        )
        write(runs)
    }

    func clear(_ lessonId: String) {
        var runs = all()
        guard runs.removeValue(forKey: lessonId) != nil else { return }
        write(runs)
    }

    /// Forgets every saved run (account deletion, start over).
    func reset() {
        defaults.removeObject(forKey: Self.storageKey)
    }

    private func all() -> [String: SavedRun] {
        defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode([String: SavedRun].self, from: $0) } ?? [:]
    }

    private func write(_ runs: [String: SavedRun]) {
        if runs.isEmpty {
            defaults.removeObject(forKey: Self.storageKey)
        } else if let data = try? JSONEncoder().encode(runs) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

extension LessonSession {
    /// Puts a fresh boss run back where `saved` stopped. Returns `false` and changes nothing
    /// when the session already started, is not a boss level in `.lesson` mode, or the saved
    /// run no longer fits the lesson (its content changed).
    @discardableResult
    func restore(_ saved: BossRunStore.SavedRun) -> Bool {
        guard isBoss, mode == .lesson, index == 0, answers.isEmpty, phase == .answering,
              saved.stepIndex > 0, saved.stepIndex < steps.count else { return false }
        let graded = steps[..<saved.stepIndex].filter { $0.item.isGraded }
        guard graded.count == saved.answers.count,
              zip(graded, saved.answers).allSatisfy({ $0.item.accepts(answerFor: $1.exerciseId) }) else { return false }
        let results = saved.answers.map {
            AnswerResult(
                exerciseId: $0.exerciseId, isCorrect: $0.isCorrect,
                correctAnswer: .text(""), explanation: "", altExplanation: nil, tier: .fixedKey
            )
        }
        restore(index: saved.stepIndex, answers: results)
        return true
    }
}
