import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

// Quick check to skip a unit (docs/19-screens.md, S54 and S55; issue #117).

private func item(_ n: Int, concepts: [String] = ["types"]) -> Exercise {
    .predictOutput(PredictOutput(
        id: "po_u01_\(n)",
        unitId: "u01",
        concepts: concepts,
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
    ))
}

private let unit = Models.Unit(
    id: "u01",
    title: "Unit one",
    concepts: ["order-of-execution", "variables", "reassignment", "types"],
    basedOn: [],
    lessonIds: ["u01-l01"],
    checkpointLessonId: "u01-cp",
    skippableBy: [.builder, .shipper]
)

/// Writes a content folder with `u01`, its checkpoint (the given refs), and the given exercises, then
/// loads it like the app does.
private func library(checkpoint refs: [LessonExerciseRef], exercises: [Exercise]) throws -> ContentLibrary {
    let root = FileManager.default.temporaryDirectory.appending(path: "quickcheck-\(UUID().uuidString)")
    let encoder = JSONEncoder()
    func write(_ value: some Encodable, _ folder: String, _ name: String) throws {
        let dir = root.appending(path: folder)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try encoder.encode(value).write(to: dir.appending(path: "\(name).json"))
    }
    try write(unit, ContentLibrary.Folder.units, unit.id)
    let checkpoint = Lesson(id: "u01-cp", unitId: "u01", title: "Checkpoint", step: .checkpoint, estimatedMinutes: 8, exercises: refs)
    try write(checkpoint, ContentLibrary.Folder.lessons, checkpoint.id)
    for exercise in exercises { try write(exercise, ContentLibrary.Folder.exercises, exercise.id) }
    return ContentLibrary.load(from: root)
}

private func freshDefaults() -> UserDefaults {
    let suite = "tests.units.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

/// An outcome with `correct` right answers out of `total`, wrong ones last.
private func outcome(correct: Int, total: Int = QuickCheck.itemCount, unitId: String = "u01") -> QuickCheckOutcome {
    QuickCheckOutcome(unitId: unitId, answers: (0..<total).map { (exercise: item($0), isCorrect: $0 < correct) })
}

/// A seeded generator so draws are repeatable.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

@MainActor
struct QuickCheckOutcomeTests {
    @Test(arguments: [(5, true), (4, true), (3, false), (2, false), (0, false)])
    func passesAtEightyPercent(correct: Int, passed: Bool) {
        let result = outcome(correct: correct)
        #expect(result.total == 5)
        #expect(result.correct == correct)
        #expect(result.passed == passed)
    }

    @Test func emptyAttemptNeverPasses() {
        #expect(!outcome(correct: 0, total: 0).passed)
    }

    @Test func failListsMissedConceptsInOrderAtMostThree() {
        let answers: [(exercise: Exercise, isCorrect: Bool)] = [
            (item(1, concepts: ["variables"]), true),
            (item(2, concepts: ["types", "variables"]), false),
            (item(3, concepts: ["reassignment"]), false),
            (item(4, concepts: ["types", "order-of-execution"]), false),
            (item(5, concepts: ["loops"]), false),
        ]
        let result = QuickCheckOutcome(unitId: "u01", answers: answers)
        #expect(!result.passed)
        #expect(result.missedConcepts == ["types", "variables", "reassignment"])
    }

    @Test func passListsNoMissedConcepts() {
        let answers: [(exercise: Exercise, isCorrect: Bool)] = (1...5).map { (item($0, concepts: ["c\($0)"]), $0 != 5) }
        #expect(QuickCheckOutcome(unitId: "u01", answers: answers).missedConcepts.isEmpty)
    }

    @Test func conceptNamesReadAsWords() {
        #expect(QuickCheckCopy.conceptName("order-of-execution") == "order of execution")
        #expect(QuickCheckCopy.conceptList(["variables", "data_types"]) == "variables, data types")
    }
}

struct QuickCheckDrawTests {
    @Test func eligibleItemsAreStaticCheckpointItemsOnly() throws {
        let exercises = (1...6).map { item($0) }
        let refs: [LessonExerciseRef] = [
            .teachCard(id: "tc_u01_0001"),
            .staticExercise(id: "po_u01_1"),
            .pool(.init(pool: "spotTheBug", concept: "types", difficulty: 1)),
            .staticExercise(id: "po_u01_2", explain: true),
            .live(.init(type: "promptDuel", goalId: "g", fallbackId: "po_u01_3")),
            .staticExercise(id: "po_u01_missing"),
            .staticExercise(id: "po_u01_2"),
            .staticExercise(id: "po_u01_4"),
        ]
        let library = try library(checkpoint: refs, exercises: exercises)
        let ids = QuickCheck.eligibleItems(for: unit, in: library).map(\.id)
        #expect(ids == ["po_u01_1", "po_u01_2", "po_u01_4"])
        #expect(!QuickCheck.isAvailable(for: unit, in: library))
        var generator = SeededGenerator(state: 1)
        #expect(QuickCheck.draw(for: unit, in: library, using: &generator) == nil)
    }

    @Test func drawsFiveDistinctItemsFromTheCheckpoint() throws {
        let exercises = (1...8).map { item($0) }
        let library = try library(checkpoint: exercises.map { .staticExercise(id: $0.id) }, exercises: exercises)
        #expect(QuickCheck.isAvailable(for: unit, in: library))
        var generator = SeededGenerator(state: 42)
        let drawn = try #require(QuickCheck.draw(for: unit, in: library, using: &generator))
        #expect(drawn.count == 5)
        #expect(Set(drawn.map(\.id)).count == 5)
        #expect(Set(drawn.map(\.id)).isSubset(of: Set(exercises.map(\.id))))
    }

    @Test func unitWithoutCheckpointHasNoItems() throws {
        let library = try library(checkpoint: [], exercises: [])
        let noCheckpoint = Models.Unit(id: "u01", title: "Unit one", concepts: [], basedOn: [], lessonIds: [])
        #expect(QuickCheck.eligibleItems(for: noCheckpoint, in: library).isEmpty)
    }
}

@MainActor
struct QuickCheckSessionTests {
    private func run() -> QuickCheckRun {
        QuickCheckRun(unit: unit, unitNumber: 1, exercises: (1...5).map { item($0) })
    }

    /// Answers every item: the first `correct` right, the rest wrong.
    private func play(_ session: LessonSession, correct: Int) {
        var n = 0
        while case .predictOutput(let item) = session.currentStep?.exercise {
            session.record(grade(item, answerIndex: n < correct ? 0 : 1))
            session.advance()
            n += 1
        }
    }

    @Test func usesNoHeartsAndLosesNone() {
        let session = run().makeSession()
        var heartsLost = 0
        session.onHeartLost = { heartsLost += 1 }
        #expect(session.mode == .quickCheck)
        #expect(session.hearts == nil)
        #expect(session.steps.count == 5)
        play(session, correct: 0)
        #expect(heartsLost == 0)
        #expect(session.phase == .finished)
    }

    @Test(arguments: [(4, true), (3, false)])
    func scoresTheFinishedSession(correct: Int, passed: Bool) {
        let run = run()
        let session = run.makeSession()
        play(session, correct: correct)
        let result = run.outcome(of: session)
        #expect(result.unitId == "u01")
        #expect(result.correct == correct)
        #expect(result.total == 5)
        #expect(result.passed == passed)
    }
}

@MainActor
struct UnitProgressStoreTests {
    private let skippedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func passSavesSkippedStateAndQueuesASkip() throws {
        let defaults = freshDefaults()
        let store = UnitProgressStore(defaults: defaults, now: { skippedAt })
        #expect(store.recordQuickCheck(outcome(correct: 4)))
        #expect(store.status(of: "u01") == .skipped)
        #expect(store.units["u01"] == .init(status: .skipped, skipMethod: .quickCheck, skippedAt: skippedAt))
        let event = try #require(store.pendingSkips.first)
        #expect(store.pendingSkips.count == 1)
        #expect(event.unitId == "u01")
        #expect(event.method == .quickCheck)
        #expect(event.correct == 4)
        #expect(event.total == 5)
        #expect(event.at == skippedAt)

        // Saved on the device: a new store reads the same state.
        let reloaded = UnitProgressStore(defaults: defaults)
        #expect(reloaded.isSkipped("u01"))
        #expect(reloaded.pendingSkips == store.pendingSkips)
    }

    @Test func failBelowEightyPercentSavesNothing() {
        let defaults = freshDefaults()
        let store = UnitProgressStore(defaults: defaults)
        #expect(!store.recordQuickCheck(outcome(correct: 3)))
        #expect(store.status(of: "u01") == nil)
        #expect(store.pendingSkips.isEmpty)
        #expect(defaults.data(forKey: UnitProgressStore.storageKey) == nil)
    }

    @Test func skippedUnitStaysSkippedAndIsNotQueuedTwice() {
        let store = UnitProgressStore(defaults: freshDefaults())
        store.recordQuickCheck(outcome(correct: 5))
        #expect(!store.recordQuickCheck(outcome(correct: 4)))
        #expect(store.pendingSkips.count == 1)
    }

    @Test func removingSentSkipsKeepsTheLocalSkip() throws {
        let store = UnitProgressStore(defaults: freshDefaults())
        store.recordQuickCheck(outcome(correct: 4))
        let id = try #require(store.pendingSkips.first?.clientEventId)
        store.removePendingSkips([id])
        #expect(store.pendingSkips.isEmpty)
        #expect(store.isSkipped("u01"))
    }

    @Test func skipRemovesTheQuickCheckOfferOnThePath() {
        let store = UnitProgressStore(defaults: freshDefaults())
        let u02 = Models.Unit(id: "u02", title: "Unit two", concepts: [], basedOn: [], lessonIds: ["u02-l01"], skippableBy: [])
        let planner = PathPlanner(units: [unit, u02])
        #expect(planner.offersQuickCheck("u01", for: .builder, progress: store.pathProgress))
        store.recordQuickCheck(outcome(correct: 4))
        #expect(!planner.offersQuickCheck("u01", for: .builder, progress: store.pathProgress))
        #expect(!planner.showsStartPointCard(for: .builder, progress: store.pathProgress))
    }
}
