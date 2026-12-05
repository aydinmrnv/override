import Foundation
import Models
import Testing

/// The launch unit graph from docs/04-curriculum.md ("Launch unit graph"), with two lessons and a
/// checkpoint per unit.
private let launchGraph: [Models.Unit] = {
    let rows: [(String, [String], [LearnerProfile])] = [
        ("u01", [], [.builder, .shipper]),
        ("u02", [], [.shipper]),
        ("u03", ["u01", "u02"], [.shipper]),
        ("u04", ["u02"], [.shipper]),
        ("u05", ["u04"], [.shipper]),
        ("u06", ["u02", "u04"], [.shipper]),
        ("u07", ["u02", "u04"], [.shipper]),
        ("u08", ["u07"], [.shipper]),
        ("u09", ["u08"], []),
        ("u10", ["u08", "u09"], []),
        ("u11", ["u03", "u04", "u07"], []),
        ("u12", ["u05", "u08", "u10"], []),
    ]
    return rows.map { id, prerequisites, skippableBy in
        Models.Unit(id: id, title: "Unit \(id)", concepts: [], basedOn: [],
             lessonIds: ["\(id)-l01", "\(id)-l02"], checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss",
             prerequisites: prerequisites, skippableBy: skippableBy)
    }
}()

private let planner = PathPlanner(units: launchGraph)

struct StartUnitTests {
    @Test func startUnitsMatchTheProfileTable() {
        #expect(planner.startUnit(for: .starter)?.id == "u01")
        #expect(planner.startUnit(for: .builder)?.id == "u02")
        #expect(planner.startUnit(for: .shipper)?.id == "u09")
    }

    @Test func nilProfileStartsAsStarter() {
        #expect(planner.startUnit(for: nil)?.id == "u01")
        #expect(planner.quickCheckOffers(for: nil, progress: PathProgress()).isEmpty)
        #expect(!planner.showsStartPointCard(for: nil, progress: PathProgress()))
    }

    @Test func emptyPathHasNoStart() {
        #expect(PathPlanner(units: []).startUnit(for: .starter) == nil)
    }

    @Test func unitNumbers() {
        #expect(planner.number(of: "u01") == 1)
        #expect(planner.number(of: "u09") == 9)
        #expect(planner.number(of: "u99") == nil)
    }
}

struct QuickCheckOfferTests {
    @Test func offersAreTheUnitsBeforeTheStart() {
        let empty = PathProgress()
        #expect(planner.quickCheckOffers(for: .starter, progress: empty).isEmpty)
        #expect(planner.quickCheckOffers(for: .builder, progress: empty).map(\.id) == ["u01"])
        #expect(planner.quickCheckOffers(for: .shipper, progress: empty).map(\.id)
                == ["u01", "u02", "u03", "u04", "u05", "u06", "u07", "u08"])
    }

    @Test func completedAndSkippedUnitsAreNotOffered() {
        let progress = PathProgress(unitStatus: ["u01": .completed, "u05": .skipped])
        let offers = planner.quickCheckOffers(for: .shipper, progress: progress).map(\.id)
        #expect(offers == ["u02", "u03", "u04", "u06", "u07", "u08"])
        #expect(!planner.offersQuickCheck("u05", for: .shipper, progress: progress))
        #expect(planner.offersQuickCheck("u02", for: .shipper, progress: progress))
    }

    @Test func unitsAtOrAfterTheStartAreNeverOffered() {
        #expect(!planner.offersQuickCheck("u02", for: .builder, progress: PathProgress()))
        #expect(!planner.offersQuickCheck("u09", for: .shipper, progress: PathProgress()))
        #expect(planner.isBeforeStart("u08", for: .shipper))
        #expect(!planner.isBeforeStart("u09", for: .shipper))
    }

    @Test func startPointCardShowsUntilEveryEarlierUnitIsDone() {
        #expect(!planner.showsStartPointCard(for: .starter, progress: PathProgress()))
        #expect(planner.showsStartPointCard(for: .builder, progress: PathProgress()))
        #expect(!planner.showsStartPointCard(for: .builder, progress: PathProgress(unitStatus: ["u01": .skipped])))
    }
}

struct CurrentUnitTests {
    @Test func currentUnitStartsAtTheStartUnit() {
        #expect(planner.currentUnit(for: .shipper, progress: PathProgress())?.id == "u09")
        #expect(planner.currentLessonId(for: .shipper, progress: PathProgress()) == "u09-l01")
    }

    @Test func skippingMovesToTheNextUnit() {
        let progress = PathProgress(unitStatus: ["u02": .skipped, "u03": .completed])
        #expect(planner.currentUnit(for: .builder, progress: progress)?.id == "u04")
        #expect(planner.currentLessonId(for: .builder, progress: progress) == "u04-l01")
    }

    @Test func unitsBeforeTheStartDontHoldTheCurrentNode() {
        // A Builder who never touched u01 still has u02 current.
        #expect(planner.currentUnit(for: .builder, progress: PathProgress())?.id == "u02")
    }

    @Test func currentLessonSkipsCompletedLessonsThenTheCheckpoint() {
        var progress = PathProgress(completedLessonIds: ["u01-l01"])
        #expect(planner.currentLessonId(for: .starter, progress: progress) == "u01-l02")
        progress.completedLessonIds.insert("u01-l02")
        #expect(planner.currentLessonId(for: .starter, progress: progress) == "u01-cp")
    }

    @Test func everythingDoneHasNoCurrent() {
        let all = Dictionary(uniqueKeysWithValues: launchGraph.map { ($0.id, UnitProgressStatus.completed) })
        #expect(planner.currentUnit(for: .starter, progress: PathProgress(unitStatus: all)) == nil)
        #expect(planner.currentLessonId(for: .starter, progress: PathProgress(unitStatus: all)) == nil)
    }
}

struct UnlockTests {
    @Test func unitsBeforeAndAtTheStartAreOpen() {
        for id in ["u01", "u02", "u08", "u09"] {
            #expect(planner.isUnlocked(id, for: .shipper, progress: PathProgress()))
        }
        #expect(!planner.isUnlocked("u10", for: .shipper, progress: PathProgress()))
    }

    @Test func completedOrSkippedUnitUnlocksTheNext() {
        #expect(planner.isUnlocked("u03", for: .builder, progress: PathProgress(unitStatus: ["u02": .skipped])))
        #expect(planner.isUnlocked("u03", for: .builder, progress: PathProgress(unitStatus: ["u02": .completed])))
        #expect(!planner.isUnlocked("u03", for: .builder, progress: PathProgress()))
    }

    @Test func unitWithProgressIsNeverLockedAfterRedoSetup() {
        // Played u03 as a Builder, then Redo setup made them a Starter with nothing done in u01 and u02.
        let progress = PathProgress(completedLessonIds: ["u03-l01"])
        #expect(planner.isUnlocked("u03", for: .starter, progress: progress))
        #expect(!planner.isUnlocked("u04", for: .starter, progress: progress))
    }

    @Test func unknownUnitIsLocked() {
        #expect(!planner.isUnlocked("u99", for: .starter, progress: PathProgress()))
    }
}

struct PrerequisiteSuggestionTests {
    @Test(arguments: [0, 1, 2])
    func fewerThanThreeWrongIsNotStruggling(wrong: Int) {
        #expect(!PathPlanner.isStruggling(wrongAnswers: wrong))
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: wrong, progress: PathProgress()) == nil)
    }

    @Test(arguments: [3, 4, 10])
    func threeOrMoreWrongIsStruggling(wrong: Int) {
        #expect(PathPlanner.isStruggling(wrongAnswers: wrong))
        let suggestion = planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: wrong, progress: PathProgress())
        #expect(suggestion?.suggestedUnit.id == "u01")
        #expect(suggestion?.unitId == "u03")
    }

    @Test func picksTheFirstPrerequisiteNotPlayedThrough() {
        let progress = PathProgress(completedLessonIds: ["u01-l01", "u01-l02", "u02-l01"])
        let suggestion = planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: 3, progress: progress)
        #expect(suggestion?.suggestedUnit.id == "u02")
        #expect(suggestion?.suggestedUnitWasSkipped == false)
    }

    @Test func skippedUnitWithUnplayedLessonsIsSuggested() {
        let progress = PathProgress(unitStatus: ["u01": .skipped])
        let suggestion = planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: 3, progress: progress)
        #expect(suggestion?.suggestedUnit.id == "u01")
        #expect(suggestion?.suggestedUnitWasSkipped == true)
    }

    @Test func skippedUnitPlayedThroughLaterIsNotSuggested() {
        let progress = PathProgress(unitStatus: ["u01": .skipped, "u02": .skipped],
                                    completedLessonIds: ["u01-l01", "u01-l02", "u02-l01", "u02-l02"])
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: 5, progress: progress) == nil)
    }

    @Test func completedStatusAloneDoesNotCountAsPlayedThrough() {
        // Lesson progress decides, not unit status.
        let progress = PathProgress(unitStatus: ["u07": .completed])
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u08", wrongAnswers: 3, progress: progress)?
            .suggestedUnit.id == "u07")
    }

    @Test func unitWithoutPrerequisitesSuggestsNothing() {
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u01", wrongAnswers: 9, progress: PathProgress()) == nil)
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u02", wrongAnswers: 9, progress: PathProgress()) == nil)
    }

    @Test func atMostOncePerUnit() {
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u03", wrongAnswers: 3, progress: PathProgress(),
                                               alreadySuggestedFor: ["u03"]) == nil)
        #expect(planner.prerequisiteSuggestion(afterStrugglingIn: "u04", wrongAnswers: 3, progress: PathProgress(),
                                               alreadySuggestedFor: ["u03"]) != nil)
    }
}

struct QuickCheckScoringTests {
    @Test(arguments: [(0, false), (1, false), (2, false), (3, false), (4, true), (5, true)])
    func fourOfFiveToPass(correct: Int, passes: Bool) {
        #expect(QuickCheck.passed(correct: correct) == passes)
    }

    @Test func eightyPercentBoundary() {
        #expect(PassMark.passes(correct: 8, total: 10))
        #expect(!PassMark.passes(correct: 7, total: 10))
        #expect(PassMark.passes(correct: 12, total: 15))
        #expect(!PassMark.passes(correct: 11, total: 15))
        #expect(!PassMark.passes(correct: 9, total: 12))   // 75%
        #expect(PassMark.passes(correct: 10, total: 12))   // 83%
        #expect(!PassMark.passes(correct: 0, total: 0))
        #expect(!PassMark.passes(correct: -1, total: 5))
    }

    @Test func scoresFromAnswers() {
        #expect(QuickCheck.passed(answers: [true, true, true, true, false]))
        #expect(!QuickCheck.passed(answers: [true, true, true, false, false]))
        #expect(!QuickCheck.passed(answers: []))
    }

    @Test func constantsMatchTheSpec() {
        #expect(QuickCheck.itemCount == 5)
        #expect(QuickCheck.correctToPass == 4)
        #expect(QuickCheck.passed(correct: QuickCheck.correctToPass))
        #expect(!QuickCheck.passed(correct: QuickCheck.correctToPass - 1))
    }
}

struct UnitGraphDecodingTests {
    @Test func decodesGraphFields() throws {
        let json = #"""
        {"id":"u05","title":"Save points: Git","concepts":[],"basedOn":[],"lessonIds":["u05-l01"],
         "checkpointLessonId":"u05-cp","prerequisites":["u04"],"skippableBy":["shipper","expert"]}
        """#
        let unit = try JSONDecoder().decode(Models.Unit.self, from: Data(json.utf8))
        #expect(unit.prerequisites == ["u04"])
        #expect(unit.skippableBy == [.shipper])   // unknown profiles are left out
        let roundTrip = try JSONDecoder().decode(Models.Unit.self, from: JSONEncoder().encode(unit))
        #expect(roundTrip == unit)
    }

    @Test func missingGraphFieldsDecodeAsEmpty() throws {
        let json = #"{"id":"u01","title":"Old","concepts":[],"basedOn":[],"lessonIds":[]}"#
        let unit = try JSONDecoder().decode(Models.Unit.self, from: Data(json.utf8))
        #expect(unit.prerequisites.isEmpty)
        #expect(unit.skippableBy.isEmpty)
    }

    @Test func bundledU01CarriesTheLaunchGraphFields() throws {
        let library = ContentLibrary.bundled(in: .main)
        let u01 = try #require(library.units["u01"])
        #expect(u01.prerequisites.isEmpty)
        #expect(u01.skippableBy == [.builder, .shipper])
        let bundledPlanner = PathPlanner(library: library)
        #expect(bundledPlanner.startUnit(for: .starter)?.id == "u01")
    }
}
