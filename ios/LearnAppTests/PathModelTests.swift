import Models
import Testing
@testable import LearnApp

private func unit(_ id: String, lessons: [String]) -> Models.Unit {
    Models.Unit(id: id, title: "Unit \(id)", concepts: [], basedOn: [], lessonIds: lessons,
         checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss")
}

private func lesson(_ id: String, unitId: String) -> Lesson {
    Lesson(id: id, unitId: unitId, title: "Title \(id)", step: .learnIdea, estimatedMinutes: 4, exercises: [])
}

@MainActor
private func model(
    units: [Models.Unit] = [unit("u02", lessons: ["u02-l01", "u02-l02"]), unit("u01", lessons: ["u01-l01", "u01-l02", "u01-l03"])],
    missing: Set<String> = [],
    unplayable: Set<String> = [],
    completed: Set<String> = []
) -> PathModel {
    var lessons: [String: Lesson] = [:]
    for unit in units {
        for id in unit.lessonIds where !missing.contains(id) {
            lessons[id] = lesson(id, unitId: unit.id)
        }
    }
    return PathModel(units: units, lessons: lessons, isPlayable: { !unplayable.contains($0.id) }, completedLessonIds: completed)
}

@MainActor
private func state(_ model: PathModel, _ id: String) -> PathModel.Node.State? {
    model.units.flatMap(\.nodes).first { $0.id == id }?.state
}

@MainActor
struct PathModelTests {
    @Test func unitsAreSortedAndNumbered() {
        let path = model()
        #expect(path.units.map(\.id) == ["u01", "u02"])
        #expect(path.units.map(\.number) == [1, 2])
    }

    @Test func firstLessonIsCurrentAndTheRestLocked() {
        let path = model()
        #expect(path.currentLessonId == "u01-l01")
        #expect(state(path, "u01-l01") == .current)
        #expect(state(path, "u01-l02") == .locked)
        #expect(state(path, "u02-l01") == .locked)
    }

    @Test func completingMovesCurrentAcrossUnits() {
        let path = model(completed: ["u01-l01", "u01-l02", "u01-l03"])
        #expect(state(path, "u01-l03") == .complete)
        #expect(path.currentLessonId == "u02-l01")
        #expect(path.units[0].completed == 3)
        #expect(path.units[0].total == 3)
    }

    @Test func theHeaderShowsTheUnitWithTheCurrentLesson() {
        #expect(model().currentUnit?.id == "u01")
        #expect(model(completed: ["u01-l01"]).currentNode?.id == "u01-l02")
        #expect(model(completed: ["u01-l01", "u01-l02", "u01-l03"]).currentUnit?.id == "u02")
        #expect(model(completed: ["u01-l01", "u01-l02", "u01-l03", "u02-l01", "u02-l02"]).currentUnit == nil)
    }

    @Test func laterCompletedLessonStaysComplete() {
        // Test out can complete lessons past the current one.
        let path = model(completed: ["u02-l01"])
        #expect(path.currentLessonId == "u01-l01")
        #expect(state(path, "u02-l01") == .complete)
        #expect(state(path, "u02-l02") == .locked)
    }

    @Test func missingOrUnplayableLessonsAreComingSoonAndNeverBlock() {
        let path = model(missing: ["u01-l01"], unplayable: ["u01-l02"])
        #expect(state(path, "u01-l01") == .comingSoon)
        #expect(state(path, "u01-l02") == .comingSoon)
        #expect(path.currentLessonId == "u01-l03")
    }

    @Test func checkpointAndBossAreComingSoonAfterTheLessons() {
        let nodes = model().units[0].nodes
        #expect(nodes.map(\.id) == ["u01-l01", "u01-l02", "u01-l03", "u01-cp", "u01-boss"])
        #expect(nodes[3].kind == .checkpoint && nodes[3].state == .comingSoon)
        #expect(nodes[4].kind == .boss && nodes[4].state == .comingSoon)
    }

    @Test func lessonNodesCarryNumberAndUnitSize() {
        let node = model().units[0].nodes[1]
        #expect(node.kind == .lesson(number: 2))
        #expect(node.lessonsInUnit == 3)
        #expect(node.estimatedMinutes == 4)
    }

    @Test func onlyCurrentAndCompleteArePlayable() {
        let path = model(completed: ["u01-l01"])
        #expect(path.units[0].nodes[0].isPlayable)
        #expect(path.units[0].nodes[1].isPlayable)
        #expect(!path.units[0].nodes[2].isPlayable)
        #expect(!path.units[0].nodes[3].isPlayable)
    }

    @Test func everythingCompleteOnlyWhenNoCurrentRemains() {
        #expect(!model().isEverythingComplete)
        let all: Set<String> = ["u01-l01", "u01-l02", "u01-l03", "u02-l01", "u02-l02"]
        #expect(model(completed: all).isEverythingComplete)
        #expect(!model(missing: Set(all)).isEverythingComplete)
    }

    @Test func unitsFollowTheirOrderNotTheirId() {
        func ordered(_ id: String, _ order: Int?) -> Models.Unit {
            Models.Unit(id: id, order: order, title: id, concepts: [], basedOn: [], lessonIds: ["\(id)-l01"])
        }
        let path = model(units: [ordered("u01", 20), ordered("u02", 10), ordered("u04", nil), ordered("u03", nil)])
        #expect(path.units.map(\.id) == ["u02", "u01", "u03", "u04"])
        #expect(path.units.map(\.number) == [1, 2, 3, 4])
        #expect(path.currentLessonId == "u02-l01")
    }

    @Test func everyBundledUnitHasItsOwnPlace() {
        let orders = ContentLibrary.bundled().units.values.map(\.order)
        #expect(orders.allSatisfy { $0 != nil })
        #expect(Set(orders).count == orders.count)
    }

    @Test func bundledPathHasEveryUnitAndAPlayableStart() {
        let path = PathModel(library: .bundled(), completedLessonIds: [])
        #expect(path.units.count >= 11)
        #expect(path.currentLessonId != nil)
    }

    @Test func everyBundledUnitListsItsGuides() {
        let path = PathModel(library: .bundled(), completedLessonIds: [])
        for unit in path.units {
            #expect(!unit.guides.isEmpty, "\(unit.id) has no guides")
            #expect(Set(unit.guides.map(\.url)).count == unit.guides.count, "\(unit.id) lists a guide twice")
        }
    }
}

@MainActor
struct PathNodeCardTests {
    private func node(_ kind: PathModel.Node.Kind, _ state: PathModel.Node.State) -> PathModel.Node {
        PathModel.Node(id: "n", kind: kind, title: "Title", state: state, lessonsInUnit: 5, estimatedMinutes: 5)
    }

    @Test func checkpointsAndBossLevelsOpenAsSheets() {
        #expect(PathNodeCard.opensAsSheet(node(.checkpoint, .locked), isAccessibilitySize: false))
        #expect(PathNodeCard.opensAsSheet(node(.checkpoint, .current), isAccessibilitySize: false))
        #expect(PathNodeCard.opensAsSheet(node(.boss, .available), isAccessibilitySize: false))
    }

    @Test func lessonsAndNotesArePopoversExceptAtAccessibilitySizes() {
        for node in [node(.lesson(number: 1), .current), node(.lesson(number: 2), .locked), node(.boss, .locked)] {
            #expect(!PathNodeCard.opensAsSheet(node, isAccessibilitySize: false))
            #expect(PathNodeCard.opensAsSheet(node, isAccessibilitySize: true))
        }
    }
}

@MainActor
struct PathRowTests {
    @Test func theCurrentUnitComesFirstWithoutAHeader() {
        let rows = PathRow.rows(for: model())
        #expect(rows.prefix(6).map(\.id) == ["u01-l01", "u01-l02", "u01-l03", "u01-cp", "u01-boss", "u02"])
        #expect(Set(rows.map(\.id)).count == rows.count)
    }

    @Test func theLineBetweenNodesStopsAtTheEndOfAUnit() {
        let ends = PathRow.rows(for: model()).compactMap { row -> [Bool]? in
            guard case .node(_, let isFirst, let isLast) = row.kind else { return nil }
            return [isFirst, isLast]
        }
        #expect(ends.prefix(5) == [[true, false], [false, false], [false, false], [false, false], [false, true]])
    }

    @Test func passedUnitsFoldAwayBelowTheRest() {
        let next = model(completed: ["u01-l01", "u01-l02", "u01-l03"])
        #expect(PathRow.rows(for: next).suffix(2).map(\.id) == ["earlier", "u01"])
        let opened = PathRow.rows(for: next, expandedUnitIds: ["u01"])
        #expect(opened.suffix(6).map(\.id) == ["u01", "u01-l01", "u01-l02", "u01-l03", "u01-cp", "u01-boss"])
    }

    @Test func everyUnitShowsWhenAllIsDone() {
        let done = PathRow.rows(for: model(completed: ["u01-l01", "u01-l02", "u01-l03", "u02-l01", "u02-l02"]))
        #expect(done.first?.id == "u01")
        #expect(!done.contains { $0.kind == .earlier })
    }

    /// SwiftUI can build a lazy stack's rows on a background thread (issue #361).
    @Test func rowViewsCanBeBuiltOffTheMainThread() async {
        let rows = PathRow.rows(for: model())
        let ids = await Task.detached { rows.map(PathRowView.init(row:)).map(\.row.id) }.value
        #expect(ids == rows.map(\.id))
    }
}
