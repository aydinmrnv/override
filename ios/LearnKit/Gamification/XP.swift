/// XP rules from docs/14-gamification.md. Hand Fix and Build Challenge moved to Later
/// (docs/00-decisions.md), so they have no XP event yet. Pure and deterministic: the lesson runner
/// reports what happened, this decides how much XP it earns.
public enum XPEvent: Sendable, Equatable {
    /// Correct static exercise graded by a fixed key (multiple choice, Sort It, Tap the Part,
    /// Pick the Better Prompt, Build the Prompt, Predict What the AI Will Say, and the rest).
    case staticCorrect
    /// Correct pool AI exercise (Spot the Hallucination; Spot the Bug and Code Review in
    /// AI for Coding).
    case poolCorrect
    /// The pre-generated fallback of a live exercise, answered correctly.
    case fallbackCorrect
    /// Prompt Duel, scored by the stored requirement checks (tier B) that passed. The prompt
    /// score (tier C) is advisory and earns nothing.
    case promptDuel(requirementsPassed: Int)
    /// Rubric-graded text (Teach It Back, Explain steps).
    case rubric(RubricResult)
    /// The daily puzzle solved (`Brand.dailyPuzzleName`).
    case dailyPuzzleSolved
    case checkpointPassed
    case bossStepPassed
    /// Bonus for finishing a lesson.
    case lessonComplete
    /// Extra bonus when the lesson had no mistakes.
    case perfectLesson
    /// A Teach Card or a wrong answer.
    case none
}

public enum RubricResult: Sendable, Equatable {
    case pass, partial, fail
}

public enum XPRules {
    /// At most 5 requirements per duel, so Prompt Duel XP tops out at 20.
    public static let promptDuelRequirementsRange = 0...5

    /// XP for one event in a first play of a lesson.
    public static func baseXP(for event: XPEvent) -> Int {
        switch event {
        case .staticCorrect, .fallbackCorrect: 10
        case .poolCorrect: 15
        case .promptDuel(let passed):
            10 + 2 * min(max(passed, promptDuelRequirementsRange.lowerBound), promptDuelRequirementsRange.upperBound)
        case .rubric(.pass): 15
        case .rubric(.partial): 5
        case .rubric(.fail): 0
        case .dailyPuzzleSolved: 20
        case .checkpointPassed: 50
        case .bossStepPassed: 20
        case .lessonComplete: 10
        case .perfectLesson: 10
        case .none: 0
        }
    }

    /// XP for one event in a given lesson mode. Replays (review mode included) earn half,
    /// rounded down, applied per event so the running total on screen always matches.
    public static func xp(for event: XPEvent, mode: LessonMode) -> Int {
        let base = baseXP(for: event)
        return mode == .replay ? base / 2 : base
    }

    /// Total XP for a lesson: every event, the completion bonus, and the perfect bonus
    /// when nothing was answered wrong.
    public static func lessonTotal(events: [XPEvent], mistakes: Int, mode: LessonMode) -> Int {
        var all = events
        all.append(.lessonComplete)
        if mistakes == 0 { all.append(.perfectLesson) }
        return all.reduce(0) { $0 + xp(for: $1, mode: mode) }
    }
}
