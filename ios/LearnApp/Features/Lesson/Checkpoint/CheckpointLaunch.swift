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

    init(correct: Int, total: Int, launch: CheckpointLaunch?) {
        self.correct = max(0, min(correct, total))
        self.total = max(0, total)
        let passed = CheckpointRules.passed(correct: self.correct, total: self.total)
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
