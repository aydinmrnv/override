import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func item(_ n: Int) -> PredictOutput {
    PredictOutput(
        id: "po_boss_\(n)",
        unitId: "u06",
        concepts: ["grounding"],
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
    )
}

private let scenario = TeachCard(id: "tc_boss", unitId: "u06", payload: TeachCardPayload(title: "The task", body: "Set the scene."))

/// A boss level: a scenario teach card, then `count` steps.
@MainActor
private func bossSession(count: Int = 3, mode: LessonSession.Mode = .lesson, preview: Int? = 1) -> LessonSession {
    let exercises = (1...count).map { Exercise.predictOutput(item($0)) }
    let lesson = Lesson(
        id: "u06-boss", unitId: "u06", title: "Fact-check", step: .boss, estimatedMinutes: 6,
        exercises: [.teachCard(id: scenario.id)] + exercises.map { .staticExercise(id: $0.id) },
        freePreviewSteps: 1
    )
    let session = LessonSession(lesson: lesson, items: [.teachCard(scenario)] + exercises.map(LessonItem.exercise),
                                mode: mode, hearts: 5)
    session.previewStepLimit = preview
    return session
}

@MainActor
private func answer(_ session: LessonSession, correct: Bool) {
    guard case .predictOutput(let item) = session.currentStep?.exercise else {
        Issue.record("No step on screen")
        return
    }
    session.record(grade(item, answerIndex: correct ? 0 : 1))
}

@MainActor
struct BossLevelSessionTests {
    @Test func freePreviewEndsAfterTheFirstGradedStep() {
        let session = bossSession()
        session.continuePastTeachCard()
        answer(session, correct: true)
        session.advance()
        #expect(session.phase == .previewEnded)
        #expect(session.currentStep == nil)
        // Still limited: continuing does nothing.
        session.continueAfterPreview()
        #expect(session.phase == .previewEnded)
    }

    @Test func purchaseContinuesToStepTwoInPlace() {
        let session = bossSession()
        session.continuePastTeachCard()
        answer(session, correct: true)
        session.advance()
        session.previewStepLimit = nil
        session.continueAfterPreview()
        #expect(session.phase == .answering)
        #expect(session.currentStep?.exercise?.id == "po_boss_2")
    }

    @Test func paidLearnerPlaysEveryStep() {
        let session = bossSession(count: 2, preview: nil)
        session.continuePastTeachCard()
        answer(session, correct: true)
        session.advance()
        answer(session, correct: false)
        session.advance()
        #expect(session.phase == .finished)
        // 20 per step passed, no lesson or perfect bonus.
        #expect(session.lessonXP.total == 20)
        #expect(session.isBoss)
    }

    @Test func previewLimitOnALastStepStillFinishes() {
        let session = bossSession(count: 1)
        session.continuePastTeachCard()
        answer(session, correct: true)
        session.advance()
        #expect(session.phase == .finished)
    }

    @Test func wrongPreviewStepCostsAHeart() {
        let session = bossSession()
        session.continuePastTeachCard()
        answer(session, correct: false)
        #expect(session.hearts == 4)
    }

    @Test func bossXP() {
        #expect(XPRules.boss(stepsPassed: 4, isReplay: false).total == 80)
        #expect(XPRules.boss(stepsPassed: 4, isReplay: true).total == 40)
        #expect(XPRules.boss(stepsPassed: -1, isReplay: false).total == 0)
    }

    @Test func summaryUsesTheBossTitle() {
        let session = bossSession(count: 1, preview: nil)
        session.continuePastTeachCard()
        answer(session, correct: true)
        session.advance()
        #expect(LessonCompleteSummary(session: session, duration: 0).isBoss)
    }
}

// MARK: - Path

private func unit(_ id: String, lessons: [String]) -> Models.Unit {
    Models.Unit(id: id, title: "Unit \(id)", concepts: [], basedOn: [], lessonIds: lessons,
                checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss")
}

@MainActor
private func path(completed: Set<String> = [], missing: Set<String> = []) -> PathModel {
    let units = [unit("u01", lessons: ["u01-l01"]), unit("u02", lessons: ["u02-l01"])]
    var lessons: [String: Lesson] = [:]
    for unit in units {
        for id in unit.lessonIds + [unit.checkpointLessonId!, unit.bossLessonId!] where !missing.contains(id) {
            lessons[id] = Lesson(id: id, unitId: unit.id, title: "Title \(id)",
                                 step: id.hasSuffix("-boss") ? .boss : .learnIdea, estimatedMinutes: 4, exercises: [])
        }
    }
    return PathModel(units: units, lessons: lessons, isPlayable: { _ in true }, completedLessonIds: completed,
                     questionCount: { $0.step == .boss ? 4 : 0 })
}

@MainActor
private func state(_ model: PathModel, _ id: String) -> PathModel.Node.State? {
    model.units.flatMap(\.nodes).first { $0.id == id }?.state
}

@MainActor
struct BossLevelPathTests {
    @Test func bossIsLockedUntilTheCheckpointIsPassed() {
        let model = path(completed: ["u01-l01"])
        #expect(state(model, "u01-boss") == .locked)
        #expect(state(model, "u01-cp") == .current)
    }

    @Test func bossIsAvailableAfterTheCheckpointAndNeverGates() {
        let model = path(completed: ["u01-l01", "u01-cp"])
        #expect(state(model, "u01-boss") == .available)
        // The next unit goes on without the boss.
        #expect(model.currentLessonId == "u02-l01")
        let boss = model.units[0].nodes.last!
        #expect(boss.isPlayable && boss.questionCount == 4)
    }

    @Test func bossWithoutCheckpointContentOpensAfterTheLessons() {
        let model = path(completed: ["u01-l01"], missing: ["u01-cp"])
        #expect(state(model, "u01-boss") == .available)
    }

    @Test func beatenBossIsComplete() {
        let model = path(completed: ["u01-l01", "u01-cp", "u01-boss"])
        #expect(state(model, "u01-boss") == .complete)
    }

    @Test func bossWithoutContentIsComingSoon() {
        let model = path(completed: ["u01-l01", "u01-cp"], missing: ["u01-boss"])
        #expect(state(model, "u01-boss") == .comingSoon)
    }

    @Test func testOutNeverMarksBosses() throws {
        let model = path()
        let checkpoint = try #require(model.units[1].nodes.first { $0.kind == .checkpoint })
        let launch = try #require(model.checkpointLaunch(for: checkpoint))
        #expect(!launch.testOutLessonIds.contains("u01-boss"))
    }

    @Test func bundledBossesCarryTheirFreePreview() throws {
        let library = ContentLibrary.bundled()
        let boss = try #require(library.lessons["u06-boss"])
        #expect(boss.step == .boss)
        #expect(boss.freePreviewSteps == 1)
        #expect(library.playableExercises(in: boss).count >= 3)
    }
}

/// Quitting a paid boss level mid-run resumes on the same step (#80).
@MainActor
struct BossResumeTests {
    private func store() -> BossRunStore {
        let suite = "boss-resume-\(UUID().uuidString)"
        return BossRunStore(defaults: UserDefaults(suiteName: suite)!)
    }

    /// A paid run (no preview limit) that answered the first two steps and moved on.
    private func runPastTwoSteps(first: Bool = true, second: Bool = false) -> LessonSession {
        let session = bossSession(count: 3, preview: nil)
        session.continuePastTeachCard()
        answer(session, correct: first)
        session.advance()
        answer(session, correct: second)
        session.advance()
        return session
    }

    @Test func aQuitRunResumesOnTheSameStepWithItsAnswers() throws {
        let runs = store()
        let played = runPastTwoSteps()
        runs.save(played)

        let saved = try #require(runs.run(for: "u06-boss"))
        #expect(saved.stepIndex == 3)
        let resumed = bossSession(count: 3, preview: nil)
        #expect(resumed.restore(saved))
        #expect(resumed.index == 3)
        #expect(resumed.answers.map(\.isCorrect) == [true, false])
        #expect(resumed.correctCount == 1)

        answer(resumed, correct: true)
        resumed.advance()
        #expect(resumed.phase == .finished)
        #expect(resumed.lessonXP.total == XPRules.boss(stepsPassed: 2, isReplay: false).total)
    }

    @Test func clearForgetsTheRun() {
        let runs = store()
        runs.save(runPastTwoSteps())
        runs.clear("u06-boss")
        #expect(runs.run(for: "u06-boss") == nil)
    }

    @Test func previewReplayAndFinishedRunsAreNotSaved() {
        let runs = store()
        let replay = bossSession(count: 3, mode: .replay, preview: nil)
        replay.continuePastTeachCard()
        answer(replay, correct: true)
        replay.advance()
        runs.save(replay)
        #expect(runs.run(for: "u06-boss") == nil)

        let preview = bossSession()
        preview.continuePastTeachCard()
        answer(preview, correct: true)
        preview.advance()
        #expect(preview.phase == .previewEnded)
        runs.save(preview)
        #expect(runs.run(for: "u06-boss") == nil)
    }

    @Test func aRunThatNoLongerFitsTheLessonStartsOver() {
        let resumed = bossSession(count: 3, preview: nil)
        let stale = BossRunStore.SavedRun(stepIndex: 2, answers: [.init(exerciseId: "po_other", isCorrect: true)])
        #expect(!resumed.restore(stale))
        #expect(resumed.index == 0)
        #expect(resumed.answers.isEmpty)

        let tooFar = BossRunStore.SavedRun(stepIndex: 9, answers: [])
        #expect(!resumed.restore(tooFar))
    }

    @Test func aStartedRunIsNeverOverwritten() {
        let session = bossSession(count: 3, preview: nil)
        session.continuePastTeachCard()
        let saved = BossRunStore.SavedRun(stepIndex: 2, answers: [.init(exerciseId: "po_boss_1", isCorrect: true)])
        #expect(!session.restore(saved))
        #expect(session.index == 1)
    }
}
