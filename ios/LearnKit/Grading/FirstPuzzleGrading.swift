import Models

/// The learner's answer to the onboarding puzzle: one tapped claim, or "All supported".
public enum FirstPuzzleAnswer: Hashable, Sendable {
    case claim(id: String)
    case allSupported
}

/// The graded onboarding puzzle. No hearts and no XP are attached (docs/19-screens.md, S2).
public struct FirstPuzzleResult: Hashable, Sendable {
    public let isCorrect: Bool
    /// The made-up claims, for the reveal.
    public let hallucinationIds: Set<String>
    /// Source sentences to highlight in the reveal.
    public let ignoredSourceIds: Set<String>
    public let explanation: String
}

/// Find mode of Spot the Hallucination (tier A, fixed key). With a made-up claim in the item,
/// tapping exactly that claim is right; "All supported" is right only when nothing is made up.
public func grade(_ puzzle: FirstPuzzle, answer: FirstPuzzleAnswer) -> FirstPuzzleResult {
    let key = Set(puzzle.hallucinationSpanIds)
    let isCorrect: Bool = switch answer {
    case .claim(let id): key == [id]
    case .allSupported: !puzzle.hasHallucination && key.isEmpty
    }
    return FirstPuzzleResult(
        isCorrect: isCorrect,
        hallucinationIds: key,
        ignoredSourceIds: Set(puzzle.ignoredSourceIds),
        explanation: puzzle.explanation
    )
}
