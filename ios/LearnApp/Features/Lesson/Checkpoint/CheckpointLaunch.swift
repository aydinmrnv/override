import Foundation
import Models

/// A checkpoint opened from the path (docs/19-screens.md, S30): its unit and, for a test out,
/// what a pass marks complete. Built by `PathModel.checkpointLaunch(for:)`.
nonisolated struct CheckpointLaunch: Hashable, Sendable {
    let unitId: String
    /// 1-based unit number on the path.
    let unitNumber: Int
    /// The checkpoint was ahead of the learner: a pass skips ahead.
    let isTestOut: Bool
    /// Lessons and earlier checkpoints a test out marks complete (not this checkpoint, which
    /// gets its own completion). Empty for a normal attempt.
    let testOutLessonIds: [String]
    /// First unit with something marked complete, for "Units 2 to 6 marked complete."
    let firstTestOutUnit: Int
    /// The checkpoint was passed before: a pass earns half XP.
    let isRetake: Bool
}

/// The numbers on the checkpoint result screen (S31), frozen when the last question is done.
nonisolated struct CheckpointResult: Hashable, Sendable {
    let correct: Int
    let total: Int
    let xp: Int
    /// Set on a passed test out: the units marked complete.
    let testOutUnits: ClosedRange<Int>?
    /// On a fail: the lessons most of the missed questions came from. Empty on a pass.
    let missedLessons: [MissedLesson]

    init(correct: Int, total: Int, launch: CheckpointLaunch?, missedLessons: [MissedLesson] = []) {
        self.correct = max(0, min(correct, total))
        self.total = max(0, total)
        let passed = CheckpointRules.passed(correct: self.correct, total: self.total)
        self.missedLessons = passed ? [] : missedLessons
        self.xp = XPRules.checkpoint(passed: passed, isRetake: launch?.isRetake ?? false)
        if passed, let launch, launch.isTestOut {
            self.testOutUnits = min(launch.firstTestOutUnit, launch.unitNumber)...launch.unitNumber
        } else {
            self.testOutUnits = nil
        }
    }

    var passed: Bool { CheckpointRules.passed(correct: correct, total: total) }
    var percent: Int { CheckpointRules.percent(correct: correct, total: total) }
}

/// A lesson to go back to after a failed checkpoint (S31). Checkpoint questions reuse the
/// unit's lesson exercises, so each missed question points at the lesson that has it.
nonisolated struct MissedLesson: Hashable, Sendable, Identifiable {
    static let maxShown = 3

    let id: String
    /// 1-based place in the unit.
    let number: Int
    let title: String
    /// The learner finished it before, so it can be replayed. False on most test outs.
    let canReplay: Bool

    /// The lessons of `unit` that contain the missed questions, most misses first, then in
    /// unit order, at most `maxShown`.
    static func find(
        missedExerciseIds: [String], in unit: Models.Unit, lessons: [String: Lesson], completedLessonIds: Set<String>
    ) -> [MissedLesson] {
        let missed = Set(missedExerciseIds)
        let counted: [(misses: Int, lesson: MissedLesson)] = unit.lessonIds.enumerated().compactMap { index, id in
            guard let lesson = lessons[id] else { return nil }
            let misses = lesson.exercises.count { ref in
                if case .staticExercise(let exerciseId, _) = ref { return missed.contains(exerciseId) }
                return false
            }
            guard misses > 0 else { return nil }
            return (misses, MissedLesson(id: id, number: index + 1, title: lesson.title, canReplay: completedLessonIds.contains(id)))
        }
        return counted
            .sorted { ($1.misses, $0.lesson.number) < ($0.misses, $1.lesson.number) }
            .prefix(maxShown)
            .map(\.lesson)
    }
}
