import Foundation

/// Checkpoint pass rules (docs/00-decisions.md: 80% to pass; docs/18-lesson-plan.md,
/// assumption 3: the pass mark rounds up, so 11 of 13, 12 of 14, 12 of 15).
///
/// Integer math only, so 80% of 15 is exactly 12 and never 12.000000000000002.
public enum CheckpointRules {
    public static let passPercent = 80

    /// Right answers needed to pass: 80% of `total`, rounded up. 0 for an empty checkpoint.
    public static func passMark(total: Int) -> Int {
        guard total > 0 else { return 0 }
        return (total * passPercent + 99) / 100
    }

    /// True when `correct` reaches the pass mark. An empty checkpoint never passes.
    public static func passed(correct: Int, total: Int) -> Bool {
        total > 0 && correct >= passMark(total: total)
    }

    /// Percent right, rounded down, for "11 of 13 (84%)". A pass always shows at least 80%.
    public static func percent(correct: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        return min(max(correct, 0), total) * 100 / total
    }
}
