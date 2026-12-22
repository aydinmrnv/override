import Foundation
import Models
import Testing
@testable import LearnApp

/// Units a to d in that order, each with two lessons, a checkpoint and a boss level.
private let units: [Models.Unit] = ["a", "b", "c", "d"].enumerated().map { index, id in
    Models.Unit(id: id, order: index + 1, title: id, concepts: [], basedOn: [], lessonIds: ["\(id)-1", "\(id)-2"],
                checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss")
}

private let topics: [String: PlanTopic] = ["a": .web, "b": .data, "c": .web, "d": .data]

private func plan(_ units: [LearningPlan.PlannedUnit]) -> LearningPlan {
    LearningPlan(answers: PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp), units: units)
}

/// Unit c, whose first lesson is optional. Units a, b, and d are outside the plan.
private let onlyC = plan([.init(unitId: "c", optionalLessonIds: ["c-1"])])

@MainActor
private func path(_ plan: LearningPlan?, completed: Set<String> = []) -> PathModel {
    var lessons: [String: Lesson] = [:]
    for unit in units {
        for id in unit.lessonIds + ["\(unit.id)-cp", "\(unit.id)-boss"] {
            lessons[id] = Lesson(id: id, unitId: unit.id, title: id, step: .learnIdea, estimatedMinutes: 4, exercises: [])
        }
    }
    return PathModel(units: units, lessons: lessons, isPlayable: { _ in true }, completedLessonIds: completed,
                     plan: plan, topics: topics)
}

@MainActor
private func node(_ path: PathModel, _ id: String) -> PathModel.Node {
    path.units.flatMap(\.nodes).first { $0.id == id }!
}

@MainActor
struct PathPlanTests {
    @Test func planUnitsComeFirstInPlanOrder() {
        let model = path(plan([.init(unitId: "d"), .init(unitId: "b")]))
        #expect(model.units.map(\.id) == ["d", "b", "a", "c"])
        #expect(model.units.map(\.number) == [1, 2, 3, 4])
        #expect(model.units.map(\.isInPlan) == [true, true, false, false])
        #expect(model.currentLessonId == "d-1")
    }

    @Test func otherUnitsAreGroupedByTopic() {
        #expect(path(plan([.init(unitId: "d")])).units.map(\.id) == ["d", "a", "c", "b"])
    }

    @Test func aPlanWithoutKnownUnitsIsNoPlan() {
        #expect(path(plan([.init(unitId: "gone")])) == path(nil))
        #expect(!path(nil).units.contains { !$0.isInPlan })
    }

    @Test func anOptionalLessonIsOpenButNeverCurrent() {
        let model = path(onlyC)
        #expect(node(model, "c-1").state == .available)
        #expect(node(model, "c-1").isOptional && node(model, "c-1").isPlayable)
        #expect(model.currentLessonId == "c-2")
        #expect(node(model, "c-cp").state == .locked)
    }

    @Test func anOptionalLessonHoldsNothingUp() {
        #expect(path(onlyC, completed: ["c-2"]).currentLessonId == "c-cp")
        #expect(node(path(onlyC, completed: ["c-2", "c-cp"]), "c-boss").state == .available)
    }

    @Test func optionalLessonsCountOnceTheyAreDone() {
        #expect(path(onlyC, completed: ["c-2"]).units[0].total == 1)
        let both = path(onlyC, completed: ["c-1", "c-2"]).units[0]
        #expect(both.completed == 2 && both.total == 2)
    }

    @Test func everyUnitOutsideThePlanHasItsOwnNextLesson() {
        let model = path(onlyC, completed: ["a-1"])
        #expect(node(model, "a-1").state == .complete)
        #expect(node(model, "a-2").state == .available)
        #expect(node(model, "a-cp").state == .locked)
        #expect(node(model, "b-1").state == .available)
        #expect(node(model, "b-2").state == .locked)
        #expect(node(model, "b-boss").state == .locked)
    }

    @Test func thePathGoesOnAfterThePlan() {
        let model = path(onlyC, completed: ["c-2", "c-cp"])
        #expect(model.currentLessonId == "a-1")
        #expect(node(model, "b-1").state == .available)
        #expect(!model.isEverythingComplete)
    }

    @Test func testingOutOutsideThePlanMarksOnlyThatUnit() throws {
        let model = path(onlyC)
        #expect(node(model, "b-cp").testsOutOneUnit && !node(model, "c-cp").testsOutOneUnit)
        let launch = try #require(model.checkpointLaunch(for: node(model, "b-cp")))
        #expect(launch.isTestOut)
        #expect(launch.testOutLessonIds == ["b-1", "b-2"])
        #expect(launch.firstTestOutUnit == launch.unitNumber)
    }

    @Test func testingOutInThePlanMarksTheUnitsBeforeIt() throws {
        let model = path(plan([.init(unitId: "d"), .init(unitId: "b")]))
        let launch = try #require(model.checkpointLaunch(for: node(model, "b-cp")))
        #expect(launch.testOutLessonIds == ["d-1", "d-2", "d-cp", "b-1", "b-2"])
    }

    @Test func aUnitIsFinishedWithoutItsOptionalLessons() {
        func finished(_ id: String, before: Set<String>) -> Int? {
            LessonCompleteSummary.unitCompleted(by: id, completedBefore: before, units: units, plan: onlyC, topics: topics)
        }
        #expect(finished("c-2", before: []) == 1)
        #expect(finished("c-1", before: ["c-2"]) == nil)
        #expect(finished("a-2", before: ["a-1"]) == 2)
    }
}

@MainActor
struct PathPlanRowTests {
    @Test func unitsOutsideThePlanStartClosed() {
        let rows = PathRow.rows(for: path(onlyC))
        #expect(rows.map(\.id) == ["c", "c-1", "c-2", "c-cp", "c-boss", "more", "topic-web", "a", "topic-data", "b", "d"])
    }

    @Test func anOpenedUnitShowsItsNodes() {
        let rows = PathRow.rows(for: path(onlyC), expandedUnitIds: ["b"])
        #expect(rows.suffix(6).map(\.id) == ["b", "b-1", "b-2", "b-cp", "b-boss", "d"])
        #expect(Set(rows.map(\.id)).count == rows.count)
    }

    @Test func theUnitWithTheCurrentLessonIsAlwaysOpen() {
        let rows = PathRow.rows(for: path(onlyC, completed: ["c-2", "c-cp"]))
        #expect(rows.contains { $0.id == "a-1" })
        #expect(!rows.contains { $0.id == "b-1" })
    }
}

nonisolated private struct StubPlanAPI: PlanAPI {
    let changes: PlanChanges
    var reply: String?
    var error: APIError?

    func plan(_ request: PlanAIRequest) async throws -> PlanAIResponse {
        if let error { throw error }
        return PlanAIResponse(reply: reply, changes: changes)
    }
}

@MainActor
struct PlanStoreTests {
    @Test func aPlanIsKeptUntilReset() throws {
        let suite = "PlanStoreTests"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.removePersistentDomain(forName: suite)
        let store = PlanStore(defaults: defaults, content: nil)
        #expect(store.plan == nil)
        store.save(onlyC)
        #expect(PlanStore(defaults: defaults, content: nil).plan == onlyC)
        store.reset()
        #expect(PlanStore(defaults: defaults, content: nil).plan == nil)
    }

    /// Two units, `a` and `b`, in the plan for building an app.
    private func makeStore(api: (any PlanAPI)? = nil) throws -> PlanStore {
        let defaults = try #require(UserDefaults(suiteName: "PlanStoreTests.\(UUID().uuidString)"))
        let content = PlanContent(
            units: ["a": .init(topic: .web, needs: [], levels: [:]), "b": .init(topic: .data, needs: [], levels: [:])],
            templates: [.init(goal: .buildApp, unitIds: ["a", "b"], experiencedUnitIds: [])]
        )
        return PlanStore(defaults: defaults, content: content, api: api, units: { units })
    }

    private let answers = PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp)

    @Test func theSameAnswersKeepTheChangedPlan() throws {
        let store = try makeStore()
        #expect(store.makePlan(for: answers))
        #expect(store.plan?.unitIds == ["a", "b"])
        let changed = LearningPlan(answers: answers, units: [.init(unitId: "b")])
        store.save(changed)
        #expect(store.makePlan(for: answers))
        #expect(store.plan == changed)
        let noTemplate = PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .designSystems)
        #expect(!store.makePlan(for: noTemplate))
    }

    @Test func aNoteAppliesOnlyAllowedChanges() async throws {
        let api = StubPlanAPI(changes: PlanChanges(removeUnitIds: ["a"], firstUnitIds: ["b"]))
        let store = try makeStore(api: api)
        store.makePlan(for: answers)
        let applied = try await store.adjust(note: "  Databases first.  ")
        #expect(applied == PlanChanges(firstUnitIds: ["b"]))
        #expect(store.plan?.unitIds == ["b", "a"])
    }

    @Test func aFailedNoteLeavesThePlan() async throws {
        let store = try makeStore()
        store.makePlan(for: answers)
        await #expect(throws: APIError.network) { try await store.adjust(note: "Hi") }
        #expect(store.plan?.unitIds == ["a", "b"])
    }

    @Test func theChatChangesThePlanOnlyAfterApply() async throws {
        let store = try makeStore(api: StubPlanAPI(changes: PlanChanges(removeUnitIds: ["a", "gone"]), reply: "Then skip it."))
        store.makePlan(for: answers)
        let chat = PlanChatModel()
        chat.draft = " Skip the web. "
        await chat.send(to: store)
        #expect(chat.messages.map(\.text) == ["Skip the web.", "Then skip it."])
        #expect(chat.draft.isEmpty)
        #expect(store.plan?.unitIds == ["a", "b"])

        let answer = try #require(chat.messages.last)
        #expect(answer.proposal == PlanChanges(removeUnitIds: ["a"]))
        #expect(chat.canApply(answer))
        chat.apply(answer, to: store)
        #expect(store.plan?.unitIds == ["b"])
        let applied = try #require(chat.messages.last)
        #expect(applied.isApplied)
        #expect(!chat.canApply(applied))
    }

    @Test func aFailedChatMessageStaysInTheField() async throws {
        let store = try makeStore(api: StubPlanAPI(
            changes: PlanChanges(), error: .server(status: 429, code: "DAILY_CAP_REACHED")
        ))
        store.makePlan(for: answers)
        let chat = PlanChatModel()
        chat.draft = "Hi"
        await chat.send(to: store)
        #expect(chat.failure == .limit)
        #expect(chat.draft == "Hi")
        #expect(chat.messages.isEmpty)
    }

    @Test func startingOverDropsTheLearnersEdits() throws {
        let store = try makeStore()
        store.makePlan(for: answers)
        #expect(store.apply(PlanChanges(firstUnitIds: ["b", "a"])) == PlanChanges(firstUnitIds: ["b", "a"]))
        store.apply(PlanChanges(removeUnitIds: ["a"]))
        #expect(store.plan?.unitIds == ["b"])
        store.startOver()
        #expect(store.plan?.unitIds == ["a", "b"])
    }

    @Test func theSummaryCountsLessonsAndDays() {
        let byId = Dictionary(uniqueKeysWithValues: units.map { ($0.id, $0) })
        let summary = PlanSummary(
            plan: plan([.init(unitId: "c", optionalLessonIds: ["c-1"]), .init(unitId: "gone"), .init(unitId: "a")]),
            units: byId, lessonsPerDay: 2
        )
        #expect(summary.units.map(\.id) == ["c", "a"])
        #expect(summary.units.map(\.number) == [1, 2])
        #expect(summary.requiredLessons == 3)
        #expect(summary.optionalLessons == 1)
        #expect(summary.days == 2)
    }

    @Test func everyBundledUnitHasATopic() {
        let topics = PlanStore(defaults: UserDefaults(), content: .bundled()).topics
        #expect(ContentLibrary.bundled().units.keys.allSatisfy { topics[$0] != nil })
    }
}
