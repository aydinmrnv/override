import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

struct XPRulesTests {
    @Test(arguments: [
        ExerciseType.predictOutput, .tapTheLine, .fillBlank, .orderSteps, .multipleChoice, .pickBetterPrompt,
    ])
    func correctStaticExerciseIsTen(type: ExerciseType) {
        #expect(XPRules.exercise(type, isCorrect: true) == 10)
    }

    @Test(arguments: [ExerciseType.spotTheBug, .codeReview])
    func correctAIExerciseIsFifteen(type: ExerciseType) {
        #expect(XPRules.exercise(type, isCorrect: true) == 15)
    }

    @Test func handFixIsFifteen() {
        #expect(XPRules.exercise(.handFix, isCorrect: true) == 15)
    }

    @Test(arguments: [ExerciseType.teachCard, .codeXray])
    func teachCardAndXrayAreZero(type: ExerciseType) {
        #expect(XPRules.exercise(type, isCorrect: true) == 0)
    }

    @Test(arguments: ExerciseType.allCases)
    func wrongAnswersEarnNothing(type: ExerciseType) {
        #expect(XPRules.exercise(type, isCorrect: false) == 0)
    }

    @Test(arguments: [ExerciseType.promptDuel, .buildChallenge, .teachItBack])
    func liveFallbacksEarnStaticXP(type: ExerciseType) {
        #expect(XPRules.exercise(type, isCorrect: true) == 10)
    }

    @Test func promptDuelScalesWithRequirementsPassedAndCapsAt20() {
        #expect(XPRules.promptDuel(requirementsPassed: 0) == 10)
        #expect(XPRules.promptDuel(requirementsPassed: 3) == 16)
        #expect(XPRules.promptDuel(requirementsPassed: 5) == 20)
        #expect(XPRules.promptDuel(requirementsPassed: 7) == 20)
        #expect(XPRules.promptDuel(requirementsPassed: -1) == 10)
    }

    @Test func buildChallengeFirstTryBonus() {
        #expect(XPRules.buildChallenge(passed: true, firstTry: true) == 40)
        #expect(XPRules.buildChallenge(passed: true, firstTry: false) == 30)
        #expect(XPRules.buildChallenge(passed: false, firstTry: true) == 0)
    }

    @Test func explainPassPartialFail() {
        #expect(XPRules.explain(.pass) == 15)
        #expect(XPRules.explain(.partial) == 5)
        #expect(XPRules.explain(.fail) == 0)
    }

    @Test func otherAmounts() {
        #expect(XPRules.dailyBugSolved == 20)
        #expect(XPRules.checkpointPassed == 50)
        #expect(XPRules.bossStepPassed == 20)
    }

    @Test func replayHalvesRoundingDown() {
        #expect(XPRules.replay(20) == 10)
        #expect(XPRules.replay(15) == 7)
        #expect(XPRules.replay(0) == 0)
    }
}

struct LessonXPTests {
    @Test func perfectLessonGetsBothBonuses() {
        let xp = XPRules.lesson(exerciseXP: [10, 10, 15, 10], mistakes: 0, isReplay: false)
        #expect(xp.exercises == 45)
        #expect(xp.completionBonus == 10)
        #expect(xp.perfectBonus == 10)
        #expect(xp.total == 65)
    }

    @Test func oneMistakeLosesPerfectBonus() {
        let xp = XPRules.lesson(exerciseXP: [10, 0, 10], mistakes: 1, isReplay: false)
        #expect(xp.perfectBonus == 0)
        #expect(xp.total == 30)
    }

    @Test func replayIsHalfWithoutPerfectBonus() {
        let xp = XPRules.lesson(exerciseXP: [10, 10, 10, 10], mistakes: 0, isReplay: true)
        #expect(xp.exercises == 20)
        #expect(xp.completionBonus == 5)
        #expect(xp.perfectBonus == 0)
        #expect(xp.total == 25)
    }

    @Test func lessonWithNoGradedStepsGetsCompletionBonus() {
        #expect(XPRules.lesson(exerciseXP: [], mistakes: 0, isReplay: false).total == 20)
    }
}

// MARK: - Session hooks

private func item(_ n: Int) -> PredictOutput {
    PredictOutput(
        id: "po_xp_\(n)",
        unitId: "u01",
        concepts: ["types"],
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
    )
}

@MainActor
private func makeSession(count: Int, mode: LessonSession.Mode = .lesson, hearts: Int? = 5) -> LessonSession {
    let exercises = (1...count).map(item).map(Exercise.predictOutput)
    let lesson = Lesson(
        id: "u01-l01",
        unitId: "u01",
        title: "Test",
        step: .learnByHand,
        estimatedMinutes: 3,
        exercises: exercises.map { .staticExercise(id: $0.id) }
    )
    return LessonSession(lesson: lesson, exercises: exercises, mode: mode, hearts: hearts)
}

/// Answers the current step through real grading and presses Continue.
@MainActor
private func answer(_ session: LessonSession, correct: Bool, advance: Bool = true) {
    guard case .predictOutput(let item) = session.currentStep?.exercise else {
        Issue.record("No predict output step on screen")
        return
    }
    session.record(grade(item, answerIndex: correct ? 0 : 1))
    if advance { session.advance() }
}

@MainActor
struct LessonSessionXPTests {
    @Test func perfectLessonXP() {
        let session = makeSession(count: 3)
        for _ in 0..<3 { answer(session, correct: true) }
        #expect(session.phase == .finished)
        #expect(session.lessonXP.total == 30 + 10 + 10)
    }

    @Test func lessonWithMistakesXP() {
        let session = makeSession(count: 3)
        answer(session, correct: true)
        answer(session, correct: false)
        answer(session, correct: true)
        #expect(session.mistakes == 1)
        #expect(session.exerciseXP == [10, 0, 10])
        #expect(session.lessonXP.total == 20 + 10)
    }

    @Test(arguments: [LessonSession.Mode.replay, .review])
    func replayAndReviewAreHalf(mode: LessonSession.Mode) {
        let session = makeSession(count: 4, mode: mode)
        for _ in 0..<4 { answer(session, correct: true) }
        #expect(session.lessonXP.total == 20 + 5)
    }
}

@MainActor
struct LessonSessionHeartHookTests {
    @Test func wrongAnswerCallsHeartLostOnce() {
        let session = makeSession(count: 3)
        var lost = 0
        session.onHeartLost = { lost += 1 }
        answer(session, correct: false)
        answer(session, correct: true)
        #expect(lost == 1)
        #expect(session.hearts == 4)
    }

    @Test(arguments: [LessonSession.Mode.replay, .review])
    func noHeartLostOutsideLessonMode(mode: LessonSession.Mode) {
        let session = makeSession(count: 2, mode: mode)
        var lost = 0
        session.onHeartLost = { lost += 1 }
        answer(session, correct: false)
        #expect(lost == 0)
    }

    @Test func unlimitedHeartsNeverCallHook() {
        let session = makeSession(count: 2, hearts: nil)
        var lost = 0
        session.onHeartLost = { lost += 1 }
        answer(session, correct: false)
        #expect(lost == 0)
    }

    @Test func runnerKeepsStoreInStep() {
        let name = "LessonSessionHeartHookTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let store = HeartsStore(defaults: defaults, now: { Date(timeIntervalSinceReferenceDate: 0) })
        let session = makeSession(count: 3, hearts: store.available)
        _ = LessonRunnerView(session: session, heartsStore: store)
        answer(session, correct: false)
        answer(session, correct: false)
        #expect(store.available == 3)
        #expect(session.hearts == 3)
    }

    @Test func resumeAfterRefillMovesToNextStep() {
        let session = makeSession(count: 3, hearts: 1)
        answer(session, correct: false)
        #expect(session.phase == .outOfHearts)
        session.resume(hearts: 1)
        #expect(session.phase == .answering)
        #expect(session.hearts == 1)
        #expect(session.stepNumber == 2)
    }

    @Test func resumeWithZeroHeartsIsIgnored() {
        let session = makeSession(count: 3, hearts: 1)
        answer(session, correct: false)
        session.resume(hearts: 0)
        #expect(session.phase == .outOfHearts)
    }

    @Test func resumeUnlimitedHidesHearts() {
        let session = makeSession(count: 3, hearts: 1)
        answer(session, correct: false)
        session.resume(hearts: nil)
        #expect(session.phase == .answering)
        #expect(session.hearts == nil)
    }

    @Test func resumeOnLastStepFinishes() {
        let session = makeSession(count: 1, hearts: 1)
        answer(session, correct: false)
        session.resume(hearts: 2)
        #expect(session.phase == .finished)
    }

    @Test func resumeWhileAnsweringIsIgnored() {
        let session = makeSession(count: 2)
        session.resume(hearts: 3)
        #expect(session.phase == .answering)
        #expect(session.stepNumber == 1)
        #expect(session.hearts == 5)
    }
}
