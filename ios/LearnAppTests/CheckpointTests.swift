import Foundation
import Models
import Testing
@testable import LearnApp

struct CheckpointRulesTests {
    @Test(arguments: [(13, 11), (14, 12), (15, 12), (12, 10), (10, 8), (5, 4), (1, 1), (0, 0)])
    func passMarkRoundsUp(total: Int, mark: Int) {
        #expect(CheckpointRules.passMark(total: total) == mark)
    }

    @Test func passIsAtTheMarkNotBelow() {
        #expect(CheckpointRules.passed(correct: 11, total: 13))
        #expect(!CheckpointRules.passed(correct: 10, total: 13))
        #expect(CheckpointRules.passed(correct: 12, total: 15))
        #expect(!CheckpointRules.passed(correct: 11, total: 15))
        #expect(!CheckpointRules.passed(correct: 0, total: 0))
    }

    @Test func percentRoundsDownAndAPassShowsAtLeast80() {
        #expect(CheckpointRules.percent(correct: 11, total: 13) == 84)
        #expect(CheckpointRules.percent(correct: 12, total: 15) == 80)
        #expect(CheckpointRules.percent(correct: 20, total: 13) == 100)
        #expect(CheckpointRules.percent(correct: 3, total: 0) == 0)
        for total in 1...20 {
            let mark = CheckpointRules.passMark(total: total)
            #expect(CheckpointRules.percent(correct: mark, total: total) >= CheckpointRules.passPercent)
        }
    }

    @Test func checkpointXP() {
        #expect(XPRules.checkpoint(passed: true, isRetake: false) == 50)
        #expect(XPRules.checkpoint(passed: true, isRetake: true) == 25)
        #expect(XPRules.checkpoint(passed: false, isRetake: false) == 0)
    }

    @Test func resultShowsTestOutUnitsOnlyOnAPass() {
        let launch = CheckpointLaunch(unitId: "u06", unitNumber: 6, isTestOut: true,
                                      testOutLessonIds: ["u05-l01"], firstTestOutUnit: 5, isRetake: false)
        let pass = CheckpointResult(correct: 11, total: 13, launch: launch)
        #expect(pass.passed && pass.xp == 50 && pass.testOutUnits == 5...6)
        let fail = CheckpointResult(correct: 10, total: 13, launch: launch)
        #expect(!fail.passed && fail.xp == 0 && fail.testOutUnits == nil)
    }

    @Test func aFailNamesTheLessonsMostMissesCameFrom() {
        let testUnit = unit("u01", lessons: ["l1", "l2", "l3", "l4", "l5"])
        let exercises = ["l1": ["a1", "a2"], "l2": ["b1", "b2"], "l3": ["c1"], "l4": ["d1"], "l5": ["e1"]]
        let lessons = exercises.reduce(into: [String: Lesson]()) { all, entry in
            all[entry.key] = Lesson(id: entry.key, unitId: "u01", title: "Title \(entry.key)", step: .learnIdea,
                                    estimatedMinutes: 4, exercises: entry.value.map { .staticExercise(id: $0) })
        }
        let missed = MissedLesson.find(missedExerciseIds: ["d1", "b1", "a1", "b2", "e1", "unknown"], in: testUnit,
                                       lessons: lessons, completedLessonIds: ["l1", "l2"])
        #expect(missed.map(\.id) == ["l2", "l1", "l4"])
        #expect(missed.map(\.number) == [2, 1, 4])
        #expect(missed.map(\.canReplay) == [true, true, false])
        #expect(CheckpointResult(correct: 9, total: 13, launch: nil, missedLessons: missed).missedLessons == missed)
        #expect(CheckpointResult(correct: 13, total: 13, launch: nil, missedLessons: missed).missedLessons.isEmpty)
    }

    /// Every question of a bundled checkpoint comes from one of its unit's lessons, so a fail
    /// always names a lesson.
    @Test func everyBundledCheckpointQuestionPointsAtALesson() {
        let library = ContentLibrary.bundled()
        for unit in library.units.values {
            guard let checkpoint = unit.checkpointLessonId.flatMap({ library.lessons[$0] }) else { continue }
            for case .staticExercise(let id, _) in checkpoint.exercises {
                let found = MissedLesson.find(missedExerciseIds: [id], in: unit, lessons: library.lessons, completedLessonIds: [])
                #expect(!found.isEmpty, "\(id) is in no lesson of \(unit.id)")
            }
        }
    }
}

// MARK: - Path

private func unit(_ id: String, lessons: [String]) -> Models.Unit {
    Models.Unit(id: id, title: "Unit \(id)", concepts: [], basedOn: [], lessonIds: lessons,
                checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss")
}

/// Two units of two lessons, each with a playable checkpoint (`missing` leaves lessons out).
@MainActor
private func path(completed: Set<String> = [], missing: Set<String> = []) -> PathModel {
    let units = [unit("u01", lessons: ["u01-l01", "u01-l02"]), unit("u02", lessons: ["u02-l01", "u02-l02"])]
    var lessons: [String: Lesson] = [:]
    for unit in units {
        for id in unit.lessonIds + [unit.checkpointLessonId!] where !missing.contains(id) {
            lessons[id] = Lesson(id: id, unitId: unit.id, title: "Title \(id)",
                                 step: id.hasSuffix("-cp") ? .checkpoint : .learnIdea,
                                 estimatedMinutes: 4, exercises: [])
        }
    }
    return PathModel(units: units, lessons: lessons, isPlayable: { _ in true },
                     completedLessonIds: completed, questionCount: { $0.step == .checkpoint ? 13 : 0 })
}

@MainActor
private func node(_ path: PathModel, _ id: String) -> PathModel.Node {
    path.units.flatMap(\.nodes).first { $0.id == id }!
}

@MainActor
struct CheckpointPathTests {
    @Test func checkpointIsCurrentAfterTheUnitsLessons() {
        let model = path(completed: ["u01-l01", "u01-l02"])
        #expect(model.currentLessonId == "u01-cp")
        #expect(node(model, "u01-cp").state == .current)
        #expect(node(model, "u01-cp").questionCount == 13)
        #expect(node(model, "u02-l01").state == .locked)
    }

    @Test func passingTheCheckpointUnlocksTheNextUnit() {
        let model = path(completed: ["u01-l01", "u01-l02", "u01-cp"])
        #expect(node(model, "u01-cp").state == .complete)
        #expect(model.currentLessonId == "u02-l01")
    }

    @Test func missingCheckpointNeverBlocks() {
        let model = path(completed: ["u01-l01", "u01-l02"], missing: ["u01-cp"])
        #expect(node(model, "u01-cp").state == .comingSoon)
        #expect(model.currentLessonId == "u02-l01")
    }

    @Test func lockedCheckpointCanBeOpenedToTestOut() {
        let model = path()
        let checkpoint = node(model, "u02-cp")
        #expect(checkpoint.state == .locked && checkpoint.isPlayable)
        #expect(!node(model, "u02-l01").isPlayable)
        #expect(node(model, "u01-boss").state == .comingSoon)
    }

    @Test func testOutMarksEverythingUpToTheCheckpointExceptBosses() throws {
        let model = path(completed: ["u01-l01"])
        let launch = try #require(model.checkpointLaunch(for: node(model, "u02-cp")))
        #expect(launch.isTestOut)
        #expect(launch.unitId == "u02" && launch.unitNumber == 2)
        #expect(launch.testOutLessonIds == ["u01-l02", "u01-cp", "u02-l01", "u02-l02"])
        #expect(launch.firstTestOutUnit == 1)
        #expect(!launch.isRetake)
    }

    @Test func testOutStartsAtTheFirstUnfinishedUnit() throws {
        let model = path(completed: ["u01-l01", "u01-l02", "u01-cp"])
        let launch = try #require(model.checkpointLaunch(for: node(model, "u02-cp")))
        #expect(launch.testOutLessonIds == ["u02-l01", "u02-l02"])
        #expect(launch.firstTestOutUnit == 2)
    }

    @Test func currentCheckpointIsNotATestOut() throws {
        let model = path(completed: ["u01-l01", "u01-l02"])
        let launch = try #require(model.checkpointLaunch(for: node(model, "u01-cp")))
        #expect(!launch.isTestOut && launch.testOutLessonIds.isEmpty)
        #expect(model.checkpointLaunch(for: node(model, "u01-l01")) == nil)
    }

    @Test func passedCheckpointIsARetake() throws {
        let model = path(completed: ["u01-l01", "u01-l02", "u01-cp"])
        let launch = try #require(model.checkpointLaunch(for: node(model, "u01-cp")))
        #expect(launch.isRetake && !launch.isTestOut)
    }

    @Test func checkpointOpensWithZeroHearts() {
        let outcome = LessonLaunchRule.outcome(lessonId: "u01-cp", mode: .checkpoint, isOutOfHearts: true, completedLessonIds: [])
        #expect(outcome == .open(LessonLaunch(lessonId: "u01-cp", mode: .checkpoint)))
    }

    @Test func checkpointSessionTracksNoHeartsAndScoresAt80() {
        let lesson = Lesson(id: "u01-cp", unitId: "u01", title: "Checkpoint", step: .checkpoint, estimatedMinutes: 8, exercises: [])
        let session = LessonSession(lesson: lesson, exercises: [], mode: .checkpoint, hearts: 3)
        #expect(session.hearts == nil)
        #expect(!LessonSession.Mode.checkpoint.costsHearts)
    }

    @Test func bundledUnitSixCheckpointIsPlayable() throws {
        let model = PathModel(library: .bundled(), completedLessonIds: [])
        let checkpoint = try #require(model.units.flatMap(\.nodes).first { $0.id == "s06-cp" })
        #expect(checkpoint.state == .locked)
        #expect(checkpoint.questionCount >= 12)
        let launch = try #require(model.checkpointLaunch(for: checkpoint))
        #expect(launch.isTestOut && launch.testOutLessonIds.contains("s06-l01"))
    }
}

// MARK: - Saving

@MainActor
struct CheckpointProgressTests {
    private func store() throws -> ProgressStore {
        let name = "CheckpointTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return ProgressStore(container: try ProgressSchema.container(inMemory: true), defaults: defaults, sharedDefaults: nil)
    }

    @Test func passSavesTheCheckpointAndTheTestedOutLessons() throws {
        let progress = try store()
        progress.recordLessonCompletion(lessonId: "u01-l01", xp: 30, accuracyPercent: 100, isReplay: false)
        let result = progress.recordCheckpointPass(lessonId: "u02-cp", unitId: "u02", xp: 50, accuracyPercent: 84,
                                                   isRetake: false, testOutLessonIds: ["u01-l02", "u02-l01"])
        #expect(progress.completedLessonIds == ["u01-l01", "u01-l02", "u02-l01", "u02-cp"])
        #expect(progress.totalXP == 80)
        // The checkpoint counts once toward the daily goal; marked lessons do not.
        #expect(progress.lessonsToday == 2)
        #expect(result.goalProgress.done == 2)
        // "Practice without hearts" never reviews a checkpoint.
        #expect(progress.mostRecentCompletedLessonId == "u01-l01")
    }

    @Test func resetClearsTestedOutLessons() throws {
        let progress = try store()
        progress.recordCheckpointPass(lessonId: "u02-cp", unitId: "u02", xp: 50, accuracyPercent: 100,
                                      isRetake: false, testOutLessonIds: ["u02-l01"])
        progress.reset()
        #expect(progress.completedLessonIds.isEmpty)
    }

    @Test func retakeKeepsEarlierTestOut() throws {
        let progress = try store()
        progress.recordCheckpointPass(lessonId: "u02-cp", unitId: "u02", xp: 50, accuracyPercent: 100,
                                      isRetake: false, testOutLessonIds: ["u02-l01"])
        progress.recordCheckpointPass(lessonId: "u02-cp", unitId: "u02", xp: 25, accuracyPercent: 100,
                                      isRetake: true, testOutLessonIds: [])
        #expect(progress.completedLessonIds.contains("u02-l01"))
        #expect(progress.totalXP == 75)
    }
}
