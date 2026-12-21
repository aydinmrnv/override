import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func item(_ n: Int) -> PredictOutput {
    PredictOutput(
        id: "po_test_\(n)",
        unitId: "u01",
        concepts: ["types"],
        difficulty: 1,
        language: .javascript,
        basedOn: [BasedOn(label: "Guide \(n)", url: URL(filePath: "/guide/\(n)"))],
        explanation: "Because.",
        payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
    )
}

@MainActor
private func makeSession(
    count: Int = 3,
    mode: LessonSession.Mode = .lesson,
    hearts: Int? = 5,
    requeue: Bool = false
) -> (LessonSession, [PredictOutput]) {
    let items = (1...max(count, 1)).prefix(count).map(item)
    let exercises = items.map(Exercise.predictOutput)
    let lesson = Lesson(
        id: "u01-l01",
        unitId: "u01",
        title: "Test",
        step: .learnByHand,
        estimatedMinutes: 3,
        exercises: exercises.map { .staticExercise(id: $0.id) }
    )
    let session = LessonSession(lesson: lesson, exercises: exercises, mode: mode, hearts: hearts, requeuesWrongAnswers: requeue)
    return (session, items)
}

/// Answers the current step through real grading: index 0 is right, 1 is wrong.
@MainActor
private func answer(_ session: LessonSession, correct: Bool) {
    guard case .predictOutput(let item) = session.currentStep?.exercise else {
        Issue.record("No predict output step on screen")
        return
    }
    session.record(grade(item, answerIndex: correct ? 0 : 1))
}

@MainActor
struct LessonSessionAdvanceTests {
    @Test func bannerLinksTheGuideOfTheAnsweredExercise() {
        let (session, _) = makeSession(count: 2)
        #expect(session.currentSource == nil)
        answer(session, correct: true)
        #expect(session.currentSource?.label == "Guide 1")
        session.advance()
        #expect(session.currentSource == nil)
        answer(session, correct: false)
        #expect(session.currentSource?.label == "Guide 2")
    }

    @Test func startsOnFirstStep() {
        let (session, items) = makeSession()
        #expect(session.phase == .answering)
        #expect(session.currentStep?.exercise?.id == items[0].id)
        #expect(session.completedSteps == 0)
        #expect(session.stepNumber == 1)
        #expect(session.progress == 0)
        #expect(session.canQuitWithoutConfirmation)
    }

    @Test func recordShowsResultAndCountsStep() {
        let (session, _) = makeSession()
        answer(session, correct: true)
        #expect(session.currentResult?.isCorrect == true)
        #expect(session.completedSteps == 1)
        #expect(!session.canQuitWithoutConfirmation)
    }

    @Test func advanceMovesToNextStep() {
        let (session, items) = makeSession()
        answer(session, correct: true)
        session.advance()
        #expect(session.phase == .answering)
        #expect(session.currentStep?.exercise?.id == items[1].id)
        #expect(session.stepNumber == 2)
        #expect(session.currentResult == nil)
    }

    @Test func advanceWithoutAnswerDoesNothing() {
        let (session, items) = makeSession()
        session.advance()
        #expect(session.currentStep?.exercise?.id == items[0].id)
        #expect(session.phase == .answering)
    }

    @Test func recordTwiceKeepsFirstAnswer() {
        let (session, _) = makeSession()
        answer(session, correct: true)
        if case .predictOutput(let item) = session.currentStep?.exercise {
            session.record(grade(item, answerIndex: 1))
        }
        #expect(session.answers.count == 1)
        #expect(session.currentResult?.isCorrect == true)
    }

    @Test func recordForAnotherExerciseIsIgnored() {
        let (session, items) = makeSession()
        session.record(grade(items[1], answerIndex: 0))
        #expect(session.answers.isEmpty)
        #expect(session.phase == .answering)
    }
}

@MainActor
struct LessonSessionFinishTests {
    @Test func finishesAfterLastStep() {
        let (session, _) = makeSession(count: 2)
        answer(session, correct: true)
        session.advance()
        answer(session, correct: false)
        session.advance()
        #expect(session.phase == .finished)
        #expect(session.currentStep == nil)
        #expect(session.progress == 1)
        #expect(session.correctCount == 1)
        #expect(session.answers.count == 2)
    }

    @Test func emptyLessonIsFinishedAndEmpty() {
        let (session, _) = makeSession(count: 0)
        #expect(session.isEmpty)
        #expect(session.phase == .finished)
        #expect(session.currentStep == nil)
    }

    @Test func advanceAfterFinishDoesNothing() {
        let (session, _) = makeSession(count: 1)
        answer(session, correct: true)
        session.advance()
        session.advance()
        #expect(session.phase == .finished)
        #expect(session.index == 1)
    }
}

@MainActor
struct LessonSessionRetryQueueTests {
    @Test func wrongAnswersAreNotRequeuedByDefault() {
        let (session, _) = makeSession(count: 2)
        answer(session, correct: false)
        #expect(session.steps.count == 2)
    }

    @Test func wrongAnswerIsRequeuedAtTheEnd() {
        let (session, items) = makeSession(count: 2, requeue: true)
        answer(session, correct: false)
        #expect(session.steps.count == 3)
        #expect(session.steps.last?.exercise?.id == items[0].id)
        #expect(session.steps.last?.attempt == 1)
        session.advance()
        answer(session, correct: true)
        session.advance()
        #expect(session.currentStep?.exercise?.id == items[0].id)
        #expect(session.currentStep?.attempt == 1)
        answer(session, correct: true)
        session.advance()
        #expect(session.phase == .finished)
        #expect(session.answers.count == 3)
    }

    @Test func correctAnswerIsNotRequeued() {
        let (session, _) = makeSession(count: 2, requeue: true)
        answer(session, correct: true)
        #expect(session.steps.count == 2)
    }

    @Test func retryIsRequeuedOnlyOnce() {
        let (session, _) = makeSession(count: 1, hearts: nil, requeue: true)
        answer(session, correct: false)
        session.advance()
        answer(session, correct: false)
        #expect(session.steps.count == 2)
        session.advance()
        #expect(session.phase == .finished)
    }

    @Test func requeueGrowsTheProgressTotal() {
        let (session, _) = makeSession(count: 2, requeue: true)
        answer(session, correct: false)
        #expect(session.progress == 1.0 / 3.0)
    }

    @Test func stepIdsStayUnique() {
        let (session, _) = makeSession(count: 2, requeue: true)
        answer(session, correct: false)
        #expect(Set(session.steps.map(\.id)).count == session.steps.count)
    }
}

@MainActor
struct LessonSessionHeartsTests {
    @Test func wrongAnswerCostsOneHeart() {
        let (session, _) = makeSession(hearts: 5)
        answer(session, correct: false)
        #expect(session.hearts == 4)
    }

    @Test(arguments: [GradingTier.liveChecks, .rubric])
    func wrongLiveGradedAnswerKeepsHearts(tier: GradingTier) {
        let (session, items) = makeSession(hearts: 1)
        let fixed = grade(items[0], answerIndex: 1)
        let live = AnswerResult(
            exerciseId: fixed.exerciseId,
            isCorrect: false,
            correctAnswer: fixed.correctAnswer,
            explanation: fixed.explanation,
            altExplanation: fixed.altExplanation,
            tier: tier
        )
        session.record(live)
        #expect(session.hearts == 1)
        #expect(session.mistakes == 1)
        session.advance()
        #expect(session.phase != .outOfHearts)
    }

    @Test func gradersAreFixedKeyAndOnlyFixedKeyCostsHearts() {
        let (_, items) = makeSession(count: 1)
        #expect(grade(items[0], answerIndex: 1).tier == .fixedKey)
        #expect(GradingTier.fixedKey.wrongAnswerCostsHeart)
        #expect(!GradingTier.liveChecks.wrongAnswerCostsHeart)
        #expect(!GradingTier.rubric.wrongAnswerCostsHeart)
    }

    @Test func correctAnswerKeepsHearts() {
        let (session, _) = makeSession(hearts: 5)
        answer(session, correct: true)
        #expect(session.hearts == 5)
    }

    @Test func lastHeartEndsLessonOnContinue() {
        let (session, _) = makeSession(hearts: 1)
        answer(session, correct: false)
        #expect(session.hearts == 0)
        #expect(session.currentResult != nil)
        session.advance()
        #expect(session.phase == .outOfHearts)
        #expect(session.currentStep == nil)
    }

    @Test func heartsNeverGoNegative() {
        let (session, _) = makeSession(hearts: -2)
        #expect(session.hearts == 0)
    }

    @Test(arguments: [LessonSession.Mode.replay, .review])
    func replayAndReviewDoNotTrackHearts(mode: LessonSession.Mode) {
        let (session, _) = makeSession(mode: mode, hearts: 1)
        #expect(session.hearts == nil)
        answer(session, correct: false)
        session.advance()
        #expect(session.phase == .answering)
    }

    @Test func unlimitedHeartsNeverRunOut() {
        let (session, _) = makeSession(count: 2, hearts: nil)
        answer(session, correct: false)
        session.advance()
        #expect(session.hearts == nil)
        #expect(session.phase == .answering)
    }
}

@MainActor
struct ResultBannerCopyTests {
    @Test func titlesRotateWithoutCrashing() {
        for variant in -3...6 {
            _ = ResultBannerCopy.title(isCorrect: true, variant: variant)
            _ = ResultBannerCopy.title(isCorrect: false, variant: variant)
        }
        #expect(ResultBannerCopy.title(isCorrect: true, variant: 0).key != ResultBannerCopy.title(isCorrect: true, variant: 1).key)
    }
}
