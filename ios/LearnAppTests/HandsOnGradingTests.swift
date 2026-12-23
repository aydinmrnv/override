import DesignSystem
import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

@MainActor
struct SystemDesignGradingTests {
    @Test func buildNeedsTheRightComponentInEverySlot() {
        let item = HandsOnPreviewData.build
        #expect(grade(item, placements: ["front": "lb", "fast": "cache"]).isCorrect)
        #expect(!grade(item, placements: ["front": "cache", "fast": "lb"]).isCorrect)
        #expect(!grade(item, placements: ["front": "lb"]).isCorrect)
        #expect(!grade(item, placements: [:]).isCorrect)
    }

    @Test func buildRevealNamesEachSlot() {
        let result = grade(HandsOnPreviewData.build, placements: [:])
        #expect(result.correctAnswer == .text("Spread the load: Load balancer, Check first: Cache"))
    }

    @Test func aRightBuildRunsTheWholePath() {
        let run = simulatedRun(HandsOnPreviewData.build.payload, placements: ["front": "lb", "fast": "cache"])
        #expect(run.map(\.nodeId) == ["phone", "front", "app2", "fast"])
        let failures = run.filter(\.failed)
        #expect(failures.isEmpty)
    }

    @Test func aWrongBuildStopsAtTheFirstWrongSlotAndSaysWhy() {
        let payload = HandsOnPreviewData.build.payload
        let run = simulatedRun(payload, placements: ["front": "lb", "fast": "queue"])
        #expect(run.last == SystemRunStop(
            nodeId: "fast", note: "A queue is for work that can wait. The shopper is waiting now.", failed: true
        ))
        let first = simulatedRun(payload, placements: ["front": "queue", "fast": "cache"])
        #expect(first.map(\.nodeId) == ["phone", "front"])
        #expect(first.last?.note == "All traffic still lands on one server.")
    }

    @Test func traceNeedsTheExactOrder() {
        let item = HandsOnPreviewData.trace
        #expect(grade(item, trace: ["phone", "api", "db"]).isCorrect)
        #expect(!grade(item, trace: ["phone", "db", "api"]).isCorrect)
        #expect(!grade(item, trace: ["phone", "api"]).isCorrect)
        #expect(!grade(item, trace: []).isCorrect)
    }

    @Test func findNeedsExactlyTheAnswer() {
        let item = HandsOnPreviewData.find
        #expect(grade(item, foundNodeIds: ["db"]).isCorrect)
        #expect(!grade(item, foundNodeIds: ["db", "a"]).isCorrect)
        #expect(!grade(item, foundNodeIds: []).isCorrect)
    }

    @Test func anAnswerForAnotherModeIsWrong() {
        #expect(!grade(HandsOnPreviewData.find, placements: [:]).isCorrect)
        #expect(!grade(HandsOnPreviewData.build, trace: ["phone", "front", "app2", "fast"]).isCorrect)
        #expect(!grade(HandsOnPreviewData.trace, foundNodeIds: ["db"]).isCorrect)
    }

    @Test func anUnknownNodeKindStillDecodes() throws {
        let node = try JSONDecoder().decode(
            SystemDesignPayload.Node.self, from: Data(#"{"id":"n","kind":"blockchain","label":"Chain"}"#.utf8)
        )
        #expect(node.kind.systemImage == "square")
    }
}

@MainActor
struct PackContextGradingTests {
    @Test func needsEveryMustAndNoCut() {
        let item = HandsOnPreviewData.pack
        #expect(grade(item, includedIds: ["test", "code", "error"]).isCorrect)
        #expect(grade(item, includedIds: ["test", "code", "error", "readme"]).isCorrect)
        #expect(!grade(item, includedIds: ["test", "code"]).isCorrect)
        #expect(!grade(item, includedIds: ["test", "code", "error", "lock"]).isCorrect)
        #expect(!grade(item, includedIds: []).isCorrect)
    }

    @Test func overBudgetIsWrong() {
        let item = ExerciseEnvelope(
            id: "ctx_tight", unitId: "s01", concepts: ["x"], difficulty: 1, language: .text, explanation: "e",
            payload: PackContextPayload(prompt: "p", unit: .tokens, budget: 5, items: [
                .init(id: "a", title: "a", cost: 4, keep: .must, why: "w"),
                .init(id: "b", title: "b", cost: 3, keep: .ok, why: "w"),
            ])
        )
        #expect(grade(item, includedIds: ["a"]).isCorrect)
        #expect(!grade(item, includedIds: ["a", "b"]).isCorrect)
    }

    @Test func outcomeSaysWhichWayARowWasWrong() {
        #expect(PackOutcome(.must, isIncluded: true) == .included)
        #expect(PackOutcome(.must, isIncluded: false) == .missing)
        #expect(PackOutcome(.cut, isIncluded: true) == .unwanted)
        #expect(PackOutcome(.cut, isIncluded: false) == .leftOut)
        #expect(PackOutcome(.ok, isIncluded: true).isRight)
        #expect(PackOutcome(.ok, isIncluded: false).isRight)
        #expect(!PackOutcome.missing.isRight)
        #expect(!PackOutcome.unwanted.isRight)
    }

    @Test func longNamesBreakAtTheirJoints() {
        #expect(SoftBreaks.adding(to: "src/login.test.ts") == "src/\u{200B}login.\u{200B}test.\u{200B}ts")
        #expect(SoftBreaks.adding(to: "localhost:3000") == "localhost:\u{200B}3000")
        #expect(SoftBreaks.adding(to: "deleted_at") == "deleted_\u{200B}at")
        #expect(SoftBreaks.adding(to: "Version 3.5.") == "Version 3.5.")
        #expect(SoftBreaks.adding(to: "crash()") == "crash()")
        #expect(SoftBreaks.adding(to: "until...") == "until...")
        #expect(SoftBreaks.adding(to: "\"reset/\"") == "\"reset/\"")
        #expect(SoftBreaks.adding(to: "find(\"Dune\")") == "find(\u{200B}\"Dune\")")
        #expect(SoftBreaks.adding(to: "At 10:30: go") == "At 10:30: go")
        #expect(SoftBreaks.adding(to: "May shop.com delete\norders?", inWordsLongerThan: 12) == "May shop.com delete\norders?")
        #expect(SoftBreaks.adding(to: "GET shop.com/orders ", inWordsLongerThan: 12) == "GET shop.\u{200B}com/\u{200B}orders ")
    }
}

@MainActor
struct TraceMarkTests {
    @Test func aMissMarksTheBoxThatWasMissed() {
        let payload = HandsOnPreviewData.trace.payload
        // The database was tapped too early, then found right after the API.
        let picks = ["phone", "db", "db"]
        #expect(traceMark(payload, trace: picks, nodeId: "api") == false)
        #expect(traceMark(payload, trace: picks, nodeId: "db") == true)
    }

    @Test func marksEveryTappedStopRightOrWrong() {
        let payload = HandsOnPreviewData.trace.payload
        let trace = ["phone", "db", "api"]
        #expect(traceMark(payload, trace: trace, nodeId: "phone") == true)
        #expect(traceMark(payload, trace: trace, nodeId: "db") == false)
        #expect(traceMark(payload, trace: trace, nodeId: "api") == false)
        #expect(traceMark(payload, trace: trace, nodeId: "logs") == nil)
    }

    @Test func aRunSaysThePlacedPartAndWhetherItPassed() {
        let payload = HandsOnPreviewData.build.payload
        let run = simulatedRun(payload, placements: ["front": "lb", "fast": "queue"])
        #expect(run.last.map { RunStopRow.spoken($0, in: payload, placements: ["front": "lb", "fast": "queue"]) }
            == "Queue, Failed. A queue is for work that can wait. The shopper is waiting now.")
    }
}

@MainActor
struct DiagramRoutesTests {
    private func lane(_ from: String, _ to: String, in item: SystemDesign) -> Int? {
        DiagramRoutes(item.payload, isStacked: true).lane(of: .init(from: from, to: to))
    }

    @Test func onlyArrowsThatSkipABoxRunDownTheSide() {
        let item = HandsOnPreviewData.find
        #expect(DiagramRoutes(item.payload, isStacked: true).laneCount == 2)
        #expect(lane("lb", "a", in: item) == nil)
        #expect(lane("b", "db", in: item) == nil)
        #expect(lane("lb", "b", in: item) != nil)
        #expect(lane("a", "db", in: item) != nil)
    }

    @Test func overlappingArrowsGetTheirOwnLane() {
        let item = HandsOnPreviewData.find
        #expect(lane("lb", "b", in: item) != lane("a", "db", in: item))
    }

    @Test func aPlainChainNeedsNoLane() {
        #expect(DiagramRoutes(HandsOnPreviewData.trace.payload, isStacked: true).laneCount == 0)
    }

    @Test func inRowsOnlyAnArrowThatSkipsARowNeedsALane() {
        #expect(DiagramRoutes(HandsOnPreviewData.find.payload, isStacked: false).laneCount == 0)
        let nodes = ["top", "left", "right", "end"].map { SystemDesignPayload.Node(id: $0, label: $0) }
        let skip = SystemDesignPayload.Link(from: "top", to: "end")
        let payload = SystemDesignPayload(
            mode: .find, prompt: "", nodes: nodes, rows: [["top"], ["left", "right"], ["end"]],
            links: [.init(from: "top", to: "left"), skip, .init(from: "left", to: "right")]
        )
        let routes = DiagramRoutes(payload, isStacked: false)
        #expect(routes.laneCount == 1)
        #expect(routes.lane(of: skip) == 0)
        #expect(!routes.isAtTheSide("left"))
        #expect(routes.isAtTheSide("right"))
    }

    @Test func anArrowPastABoxOfItsRowRunsBelowTheRow() {
        let link = SystemDesignPayload.Link(from: "a", to: "c")
        let payload = SystemDesignPayload(
            mode: .find, prompt: "", nodes: ["a", "b", "c"].map { .init(id: $0, label: $0) }, rows: [["a", "b", "c"]],
            links: [.init(from: "a", to: "b"), link]
        )
        let routes = DiagramRoutes(payload, isStacked: false)
        #expect(routes.laneCount == 0)
        #expect(routes.runsBelowRow(link))
        #expect(!routes.runsBelowRow(.init(from: "a", to: "b")))
    }
}

@MainActor
struct DriveAgentGradingTests {
    @Test func onlyFirstPicksCount() {
        let item = HandsOnPreviewData.drive
        #expect(grade(item, firstPicks: [1, 0]).isCorrect)
        #expect(!grade(item, firstPicks: [0, 0]).isCorrect)
        #expect(!grade(item, firstPicks: [1]).isCorrect)
        #expect(!grade(item, firstPicks: []).isCorrect)
    }

    @Test func revealShowsTheFirstMissedMove() {
        let result = grade(HandsOnPreviewData.drive, firstPicks: [1, 1])
        #expect(result.correctAnswer == .move(number: 2, text: "Fix the code, not the tests. Keep going until they pass."))
        let both = grade(HandsOnPreviewData.drive, firstPicks: [0, 1])
        #expect(both.correctAnswer == .move(number: 1, text: "Run the cart tests and show me the output."))
    }

    @Test func aSingleMoveHasNoNumber() {
        let drive = HandsOnPreviewData.drive
        let item = DriveAgent(
            id: drive.id, unitId: drive.unitId, concepts: drive.concepts, difficulty: drive.difficulty,
            language: drive.language, explanation: drive.explanation,
            payload: DriveAgentPayload(task: drive.payload.task, steps: [drive.payload.steps[0]])
        )
        let result = grade(item, firstPicks: [0])
        #expect(!result.isCorrect)
        #expect(result.correctAnswer == .text("Run the cart tests and show me the output."))
    }
}

@MainActor
struct RunQueryTests {
    private let item = HandsOnPreviewData.query

    @Test func onlyTheKeyIsRight() {
        #expect(grade(item, picks: [0, 0]).isCorrect)
        #expect(!grade(item, picks: [0, 1]).isCorrect)
        #expect(!grade(item, picks: []).isCorrect)
    }

    @Test func rowsShowOnceEveryPartIsChosen() {
        #expect(item.payload.result(for: [0, nil]) == nil)
        #expect(item.payload.result(for: [0, 1])?.table?.rows == [["Ben"]])
    }

    @Test func linesSplitAtTheirSlots() {
        #expect(RunQueryPayload.pieces(of: "FROM customers") == [.text("FROM customers")])
        #expect(RunQueryPayload.pieces(of: "WHERE {{1}};") == [.text("WHERE "), .slot(1), .text(";")])
        #expect(item.payload.sql(picks: [0, 0]) == ["SELECT name", "FROM customers", "WHERE city = 'Oslo';"])
    }
}
