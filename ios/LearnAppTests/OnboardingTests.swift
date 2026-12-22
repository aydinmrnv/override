import DesignSystem
import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func makePuzzle(
    claims: [FirstPuzzle.Claim] = [
        .init(id: "a1", text: "Open weekdays.", supportedBy: ["s1"]),
        .init(id: "a2", text: "Open Sundays.", supportedBy: []),
    ],
    hasHallucination: Bool = true,
    hallucinationSpanIds: [String] = ["a2"],
    ignoredSourceIds: [String] = ["s2"]
) -> FirstPuzzle {
    FirstPuzzle(
        id: "sth_test",
        task: "Summarize.",
        source: [.init(id: "s1", text: "Open weekdays."), .init(id: "s2", text: "Closed Sundays.")],
        answer: claims,
        hasHallucination: hasHallucination,
        hallucinationSpanIds: hallucinationSpanIds,
        hallucinationType: "invented-fact",
        ignoredSourceIds: ignoredSourceIds,
        explanation: "Closed on Sundays.",
        ai: .init(claim: "Trust me.", caughtLine: "Ok fine.")
    )
}

private func freshDefaults() -> UserDefaults {
    let name = "tests.onboarding.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

struct FirstPuzzleContentTests {
    @Test func bundledPuzzleLoadsAndVerifies() throws {
        let puzzle = try #require(FirstPuzzle.bundled())
        #expect(puzzle.verificationProblems.isEmpty)
        #expect(puzzle.hallucinationSpanIds.count == 1)
        #expect(puzzle.answer.count >= 3 && puzzle.answer.count <= 4)
        #expect(puzzle.source.count >= 3 && puzzle.source.count <= 4)
        #expect(!puzzle.ignoredSourceIds.isEmpty)
    }

    @Test func verificationCatchesAnUntaggedClaim() {
        let puzzle = makePuzzle(hallucinationSpanIds: ["a1"])
        #expect(!puzzle.verificationProblems.isEmpty)
    }

    @Test func verificationCatchesAMissingSource() {
        let puzzle = makePuzzle(claims: [
            .init(id: "a1", text: "x", supportedBy: ["nope"]),
            .init(id: "a2", text: "y", supportedBy: []),
        ])
        #expect(puzzle.verificationProblems.contains { $0.contains("missing source") })
    }

    @Test func verificationNeedsExactlyOneMadeUpClaim() {
        let none = makePuzzle(
            claims: [.init(id: "a1", text: "x", supportedBy: ["s1"]), .init(id: "a2", text: "y", supportedBy: ["s2"])],
            hasHallucination: false,
            hallucinationSpanIds: []
        )
        #expect(!none.verificationProblems.isEmpty)
        #expect(makePuzzle().verificationProblems.isEmpty)
    }
}

struct FirstPuzzleGradingTests {
    @Test func madeUpClaimIsRight() {
        let result = grade(makePuzzle(), answer: .claim(id: "a2"))
        #expect(result.isCorrect)
        #expect(result.hallucinationIds == ["a2"])
        #expect(result.ignoredSourceIds == ["s2"])
    }

    @Test func supportedClaimIsWrong() {
        #expect(!grade(makePuzzle(), answer: .claim(id: "a1")).isCorrect)
    }

    @Test func unknownClaimIsWrong() {
        #expect(!grade(makePuzzle(), answer: .claim(id: "zz")).isCorrect)
    }

    @Test func allSupportedIsWrongWhenSomethingIsMadeUp() {
        #expect(!grade(makePuzzle(), answer: .allSupported).isCorrect)
    }

    @Test func allSupportedIsRightWhenNothingIsMadeUp() {
        let puzzle = makePuzzle(
            claims: [.init(id: "a1", text: "x", supportedBy: ["s1"])],
            hasHallucination: false,
            hallucinationSpanIds: []
        )
        #expect(grade(puzzle, answer: .allSupported).isCorrect)
        #expect(!grade(puzzle, answer: .claim(id: "a1")).isCorrect)
    }
}

@MainActor
struct FirstPuzzleSessionTests {
    @Test func checkNeedsASelection() {
        let session = FirstPuzzleSession(puzzle: makePuzzle())
        #expect(!session.canCheck)
        session.check()
        #expect(session.isAnswering)
        session.toggle(claimId: "a1")
        #expect(session.canCheck)
        session.toggle(claimId: "a1")
        #expect(session.selection == nil)
    }

    @Test func rightFirstTime() {
        let session = FirstPuzzleSession(puzzle: makePuzzle())
        session.toggle(claimId: "a2")
        session.check()
        #expect(session.solved)
        #expect(session.canContinue)
        #expect(session.status(ofClaim: "a2") == .correct)
        #expect(session.status(ofClaim: "a1") == .idle)
        #expect(session.highlights(sourceId: "s2"))
        #expect(!session.highlights(sourceId: "s1"))
    }

    @Test func wrongThenTryAgainThenRight() {
        let session = FirstPuzzleSession(puzzle: makePuzzle())
        session.toggle(claimId: "a1")
        session.check()
        guard case .wrongCanRetry = session.phase else { Issue.record("expected a retry"); return }
        #expect(!session.canContinue)
        #expect(session.status(ofClaim: "a1") == .incorrect)
        #expect(session.status(ofClaim: "a2") == .correct)
        session.toggle(claimId: "a2")
        #expect(session.selection == .claim(id: "a1"), "no changes after a check")
        session.tryAgain()
        #expect(session.isAnswering)
        #expect(session.selection == nil)
        session.toggle(claimId: "a2")
        session.check()
        #expect(session.solved)
        #expect(session.checks == 2)
    }

    @Test func secondWrongAnswerReveals() {
        let session = FirstPuzzleSession(puzzle: makePuzzle())
        session.toggleAllSupported()
        session.check()
        session.tryAgain()
        session.toggle(claimId: "a1")
        session.check()
        guard case .revealed = session.phase else { Issue.record("expected the reveal"); return }
        #expect(session.canContinue)
        #expect(!session.solved)
        session.tryAgain()
        #expect(!session.isAnswering, "no retry after the reveal")
    }
}

@MainActor
struct OnboardingFlowTests {
    @Test func stepsInOrder() {
        let flow = OnboardingFlow()
        #expect(flow.steps == [
            .welcome, .firstPuzzle, .question(.experience), .question(.aiUse), .question(.goal), .question(.knownTopics),
            .dailyGoal, .plan, .notifications, .saveProgress, .paywall,
        ])
        #expect(flow.currentStep == .welcome)
    }

    @Test func puzzleComesRightAfterWelcome() {
        let flow = OnboardingFlow()
        #expect(flow.advance(from: .welcome) == false)
        #expect(flow.currentStep == .firstPuzzle)
    }

    @Test func aSecondCallNeverPushesTheSameStepTwice() {
        let flow = OnboardingFlow()
        #expect(!flow.advance(from: .welcome))
        #expect(!flow.advance(from: .welcome))
        #expect(flow.path == [.firstPuzzle])
    }

    @Test func walksToTheEnd() {
        let flow = OnboardingFlow()
        var step = OnboardingStep.welcome
        var finished = false
        var pushes = 0
        while !finished {
            finished = flow.advance(from: step)
            step = flow.currentStep
            pushes += 1
        }
        #expect(flow.path == Array(OnboardingStep.all.dropFirst()))
        #expect(pushes == OnboardingStep.all.count)
    }

    @Test func progressBarFillsFromTheStepBefore() {
        let flow = OnboardingFlow()
        #expect(flow.progress(before: .welcome) == 0)
        #expect(flow.progress(before: .question(.experience)) == flow.progress(at: .firstPuzzle))
        #expect(flow.progress(before: .question(.experience)) < flow.progress(at: .question(.experience)))
    }

    @Test func skipsThePlanPageWithoutAPlan() {
        let flow = OnboardingFlow()
        #expect(flow.next(after: .dailyGoal) == .plan)
        flow.includesPlan = false
        #expect(flow.next(after: .dailyGoal) == .notifications)
    }

    @Test func skipsNotificationsWhenAlreadyDecided() {
        let flow = OnboardingFlow()
        flow.includesNotifications = false
        #expect(flow.next(after: .plan) == .saveProgress)
    }

    @Test func signInComesBeforeThePaywall() {
        let flow = OnboardingFlow()
        #expect(flow.next(after: .notifications) == .saveProgress)
        #expect(flow.next(after: .saveProgress) == .paywall)
        flow.includesSignIn = false
        #expect(flow.next(after: .notifications) == .paywall)
    }

    @Test func signingInOnTheSignInStepStillLeadsToThePaywall() {
        let flow = OnboardingFlow()
        flow.includesSignIn = false
        #expect(flow.next(after: .saveProgress) == .paywall)
    }

    @Test func paywallIsTheLastStep() {
        let flow = OnboardingFlow()
        #expect(flow.next(after: .paywall) == nil)
        #expect(flow.advance(from: .paywall))
        #expect(OnboardingFlow.hidesBackButton(on: .paywall))
    }

    @Test func paidSignedInLearnersSkipBoth() {
        let flow = OnboardingFlow()
        flow.includesPaywall = false
        flow.includesSignIn = false
        #expect(flow.next(after: .notifications) == nil)
        #expect(flow.advance(from: .notifications))
        flow.includesNotifications = false
        #expect(flow.advance(from: .plan))
    }

    @Test func skipsAMissingPuzzle() {
        let flow = OnboardingFlow(includesFirstPuzzle: false)
        #expect(flow.next(after: .welcome) == .question(.experience))
    }

    @Test func progressRisesToOne() {
        let flow = OnboardingFlow()
        let values = flow.steps.map { flow.progress(at: $0) }
        #expect(values.first == 0)
        #expect(values.last == 1)
        #expect(values == values.sorted())
    }

    @Test func noWayBackOntoThePuzzle() {
        #expect(OnboardingFlow.hidesBackButton(on: .firstPuzzle))
        #expect(OnboardingFlow.hidesBackButton(on: .question(.experience)))
        #expect(!OnboardingFlow.hidesBackButton(on: .question(.aiUse)))
    }
}

@MainActor
struct OnboardingStoreTests {
    @Test func startsNotOnboardedWithDefaultGoal() {
        let store = OnboardingStore(defaults: freshDefaults())
        #expect(!store.hasOnboarded)
        #expect(store.answers == OnboardingAnswers())
        #expect(store.answers.dailyGoal == .one)
    }

    @Test func answersAndCompletionPersist() {
        let defaults = freshDefaults()
        let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let store = OnboardingStore(defaults: defaults, now: { date })
        store.answers.plan = PlanDraft(experience: .usedByOthers, aiUse: .agent, goal: .buildApp, knownTopics: [])
        store.answers.dailyGoal = .three
        store.complete()

        let reloaded = OnboardingStore(defaults: defaults)
        #expect(reloaded.hasOnboarded)
        #expect(reloaded.completedAt == date)
        #expect(reloaded.answers.plan == store.answers.plan)
        #expect(reloaded.answers.plan.answers != nil)
        #expect(reloaded.answers.dailyGoal == .three)
    }

    @Test func answersSurviveQuittingMidway() {
        let defaults = freshDefaults()
        let store = OnboardingStore(defaults: defaults)
        store.answers.plan.aiUse = .chat
        #expect(OnboardingStore(defaults: defaults).answers.plan.aiUse == .chat)
        #expect(!OnboardingStore(defaults: defaults).hasOnboarded)
    }

    @Test func resetStartsOver() {
        let defaults = freshDefaults()
        let store = OnboardingStore(defaults: defaults)
        store.answers.plan.goal = .designSystems
        store.complete()
        store.reset()
        let reloaded = OnboardingStore(defaults: defaults)
        #expect(!reloaded.hasOnboarded)
        #expect(reloaded.answers == OnboardingAnswers())
    }

    @Test func theDeletionMessageShowsOnce() {
        let defaults = freshDefaults()
        let store = OnboardingStore(defaults: defaults)
        store.accountWasDeleted = true
        #expect(!OnboardingStore(defaults: defaults).accountWasDeleted, "not shown again after a relaunch")
        store.complete()
        #expect(!store.accountWasDeleted)
    }

    @Test func firstLessonOpensOnceAfterOnboarding() {
        let defaults = freshDefaults()
        let store = OnboardingStore(defaults: defaults)
        #expect(!store.opensFirstLesson)
        store.complete(opensFirstLesson: true)
        #expect(store.opensFirstLesson)
        #expect(!OnboardingStore(defaults: defaults).opensFirstLesson)
        store.didOpenFirstLesson()
        #expect(!store.opensFirstLesson)
        #expect(store.hasOnboarded)
    }

    @Test func dailyGoalMinutes() {
        #expect(DailyGoal.allCases.map(\.minutes) == [5, 10, 15])
    }

    @Test func everyAnswerHasALabel() {
        #expect(OnboardingQuestions.dailyGoal.count == 3)
        let labels = OnboardingQuestions.dailyGoal.map(\.label)
            + BuildExperience.allCases.map { PlanAnswerLabels.label(for: $0) }
            + AICodingUse.allCases.map { PlanAnswerLabels.label(for: $0) }
            + PlanGoal.allCases.map { PlanAnswerLabels.label(for: $0) }
            + PlanTopic.askedAbout.map { PlanAnswerLabels.label(for: $0) }
        let bad = labels.filter { $0.isEmpty || $0.contains("\u{2014}") }
        #expect(bad.isEmpty)
    }

    @Test func answersSavedBeforeThePlanQuestionsStillLoad() throws {
        let old = Data(#"{"frequency":"everyDay","purpose":"coding","dailyGoal":2,"solvedFirstPuzzle":true}"#.utf8)
        let answers = try JSONDecoder().decode(OnboardingAnswers.self, from: old)
        #expect(answers == OnboardingAnswers(dailyGoal: .two, solvedFirstPuzzle: true))
    }

    @Test func aPlanNeedsEveryAnswer() {
        var draft = PlanDraft(experience: .nothingYet, aiUse: .notYet, goal: .buildApp)
        #expect(draft.answers == nil)
        draft.knownTopics = []
        #expect(draft.answers == PlanAnswers(experience: .nothingYet, aiUse: .notYet, goal: .buildApp))
        #expect(PlanQuestion.knownTopics.answerKey(in: draft) == "none")
        draft.knownTopics = [.git, .web]
        #expect(PlanQuestion.knownTopics.answerKey(in: draft) == "web,git")
    }
}
