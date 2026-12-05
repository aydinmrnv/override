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

// MARK: - Items

extension QuickCheck {
    /// The items a quick check can draw from (S54): the static graded items of the unit's checkpoint
    /// lesson that this build can play. Teach cards, pool refs, live steps, and missing ids are left out.
    /// Duplicate ids count once. Empty when the unit has no checkpoint or it isn't loaded.
    public static func eligibleItems(for unit: Unit, in library: ContentLibrary) -> [Exercise] {
        guard let checkpointId = unit.checkpointLessonId, let checkpoint = library.lessons[checkpointId] else {
            return []
        }
        var seen = Set<String>()
        return checkpoint.exercises.compactMap { ref in
            guard case .staticExercise(let id, _) = ref, seen.insert(id).inserted else { return nil }
            return library.exercises[id]
        }
    }

    /// True when the unit's checkpoint has enough items for a quick check (at least `itemCount`).
    public static func isAvailable(for unit: Unit, in library: ContentLibrary) -> Bool {
        eligibleItems(for: unit, in: library).count >= itemCount
    }

    /// A fresh random draw of `itemCount` items for one attempt (S54), or nil when the checkpoint has
    /// too few. Pass a seeded generator in tests.
    public static func draw<G: RandomNumberGenerator>(
        for unit: Unit,
        in library: ContentLibrary,
        using generator: inout G
    ) -> [Exercise]? {
        let items = eligibleItems(for: unit, in: library)
        guard items.count >= itemCount else { return nil }
        return Array(items.shuffled(using: &generator).prefix(itemCount))
    }

    /// A fresh random draw using the system generator.
    public static func draw(for unit: Unit, in library: ContentLibrary) -> [Exercise]? {
        var generator = SystemRandomNumberGenerator()
        return draw(for: unit, in: library, using: &generator)
    }
}

// MARK: - Outcome

/// The result of one finished quick check (S55).
public struct QuickCheckOutcome: Hashable, Sendable {
    /// Most concepts listed on the fail screen.
    public static let maxMissedConcepts = 3

    public let unitId: String
    public let correct: Int
    public let total: Int
    /// Concept ids of the wrong items, first seen first, at most `maxMissedConcepts`. Empty on a pass.
    public let missedConcepts: [String]

    /// 4 or 5 of 5 right (80%).
    public var passed: Bool { QuickCheck.passed(correct: correct, total: total) }

    /// Scores graded answers in the order given. Each pair is an item and whether it was answered right.
    public init(unitId: String, answers: [(exercise: Exercise, isCorrect: Bool)]) {
        self.unitId = unitId
        self.correct = answers.count(where: \.isCorrect)
        self.total = answers.count
        let passed = QuickCheck.passed(correct: correct, total: total)
        var concepts: [String] = []
        if !passed {
            for answer in answers where !answer.isCorrect {
                for concept in answer.exercise.item.concepts where !concepts.contains(concept) {
                    concepts.append(concept)
                }
            }
        }
        self.missedConcepts = Array(concepts.prefix(Self.maxMissedConcepts))
    }
}
