import Foundation

/// XP amounts and rules from docs/14-gamification.md (XP table). The single place the app
/// decides how much XP something is worth.
public enum XPRules {
    /// Correct static exercise. Also a pre-generated fallback of a live exercise.
    public static let staticCorrect = 10
    /// Correct AI exercise (Spot the Bug, Code Review).
    public static let aiCorrect = 15
    /// Hand Fix correct.
    public static let handFixCorrect = 15
    /// Prompt Duel base. Adds `promptDuelPerScorePoint` per point of `promptScore`.
    public static let promptDuelBase = 10
    public static let promptDuelPerScorePoint = 2
    /// Build Challenge pass, plus a bonus on the first try.
    public static let buildChallengePass = 30
    public static let buildChallengeFirstTryBonus = 10
    /// Teach It Back or Spot the Bug Explain: pass, or partial.
    public static let explainPass = 15
    public static let explainPartial = 5
    /// Lesson complete bonus.
    public static let lessonComplete = 10
    /// Perfect lesson (no mistakes) bonus. Not given on a replay (docs/19-screens.md, S29).
    public static let perfectLesson = 10
    public static let dailyBugSolved = 20
    public static let checkpointPassed = 50
    public static let bossStepPassed = 20

    /// Result of a Teach It Back or Spot the Bug Explain step.
    public enum ExplainOutcome: Hashable, Sendable {
        case pass, partial, fail
    }

    /// XP for one graded answer of a type whose XP depends only on being right.
    /// Teach card and Code X-ray are worth 0. Prompt Duel, Build Challenge, and Teach It Back
    /// need extra input: use `promptDuel(score:)`, `buildChallenge(passed:firstTry:)`, and
    /// `explain(_:)`. Called with one of those types, this returns the static amount, which is
    /// what their pre-generated fallbacks earn.
    public static func exercise(_ type: ExerciseType, isCorrect: Bool) -> Int {
        guard isCorrect else { return 0 }
        switch type {
        case .teachCard, .codeXray:
            return 0
        case .spotTheBug, .codeReview, .spotHallucination:
            return aiCorrect
        case .handFix:
            return handFixCorrect
        case .predictOutput, .tapTheLine, .fillBlank, .orderSteps, .multipleChoice,
             .pickBetterPrompt, .promptDuel, .buildChallenge, .teachItBack,
             .sortIt, .tapThePart, .buildThePrompt, .predictAISays:
            return staticCorrect
        }
    }

    /// Prompt Duel: 10 + 2 × promptScore. Negative scores count as 0.
    public static func promptDuel(score: Int) -> Int {
        promptDuelBase + promptDuelPerScorePoint * max(0, score)
    }

    /// Build Challenge: 30 on a pass, +10 on the first try. 0 when not passed.
    public static func buildChallenge(passed: Bool, firstTry: Bool) -> Int {
        guard passed else { return 0 }
        return buildChallengePass + (firstTry ? buildChallengeFirstTryBonus : 0)
    }

    /// Teach It Back or Spot the Bug Explain: 15 on a pass, 5 on a partial, 0 on a fail.
    public static func explain(_ outcome: ExplainOutcome) -> Int {
        switch outcome {
        case .pass: explainPass
        case .partial: explainPartial
        case .fail: 0
        }
    }

    /// Half of `amount` for a replay, rounded down.
    public static func replay(_ amount: Int) -> Int {
        max(0, amount) / 2
    }

    /// XP for a completed lesson.
    ///
    /// - Parameters:
    ///   - exerciseXP: XP of every answer in the lesson, at full value.
    ///   - mistakes: Wrong answers in the lesson. 0 earns the perfect bonus (not on a replay).
    ///   - isReplay: Replay or review: half of exercises plus the lesson bonus, no perfect bonus.
    public static func lesson(exerciseXP: [Int], mistakes: Int, isReplay: Bool) -> LessonXP {
        let exercises = exerciseXP.reduce(0) { $0 + max(0, $1) }
        if isReplay {
            return LessonXP(
                exercises: replay(exercises),
                completionBonus: replay(lessonComplete),
                perfectBonus: 0
            )
        }
        return LessonXP(
            exercises: exercises,
            completionBonus: lessonComplete,
            perfectBonus: mistakes == 0 ? perfectLesson : 0
        )
    }
}

/// XP earned by one completed lesson, split for the lesson complete screen
/// ("+10 lesson", "+10 perfect"). On a replay every part is already halved.
public struct LessonXP: Hashable, Sendable {
    public let exercises: Int
    public let completionBonus: Int
    public let perfectBonus: Int

    public init(exercises: Int, completionBonus: Int, perfectBonus: Int) {
        self.exercises = exercises
        self.completionBonus = completionBonus
        self.perfectBonus = perfectBonus
    }

    public var total: Int { exercises + completionBonus + perfectBonus }
}
