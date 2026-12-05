import Foundation

/// The 80% pass mark shared by quick checks and checkpoints (docs/04-curriculum.md).
public enum PassMark {
    /// Pass mark as a fraction: 4 of 5, written as integers so the boundary is exact.
    public static let numerator = 4
    public static let denominator = 5

    /// True when `correct` out of `total` is at least 80%. An empty test never passes.
    public static func passes(correct: Int, total: Int) -> Bool {
        guard total > 0, correct >= 0 else { return false }
        return correct * denominator >= total * numerator
    }
}

/// Quick check scoring (docs/19-screens.md, S54 and S55): 5 items, 4 or 5 right skips the unit.
public enum QuickCheck {
    /// Items drawn per attempt from the unit's checkpoint.
    public static let itemCount = 5
    /// Right answers needed to skip (80% of 5).
    public static let correctToPass = 4

    /// True when the quick check passes: at least 80% right. With the standard 5 items that is 4 or 5.
    public static func passed(correct: Int, total: Int = itemCount) -> Bool {
        PassMark.passes(correct: correct, total: total)
    }

    /// Scores a finished attempt from its graded answers (true for right).
    public static func passed(answers: [Bool]) -> Bool {
        passed(correct: answers.count(where: { $0 }), total: answers.count)
    }
}
