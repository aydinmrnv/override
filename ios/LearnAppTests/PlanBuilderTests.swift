import Foundation
import Models
import Testing
@testable import LearnApp

private func unit(_ id: String, lessons: Int = 3) -> Models.Unit {
    Models.Unit(id: id, title: id, concepts: [], basedOn: [], lessonIds: (1...lessons).map { "\(id)-\($0)" })
}

/// Lesson n of each unit has level n. `c` needs `b`, which needs `a`. `d` stands alone.
private let content = PlanContent(
    units: [
        "a": .init(topic: .web, needs: [], levels: ["a-1": 1, "a-2": 2, "a-3": 3]),
        "b": .init(topic: .data, needs: ["a"], levels: ["b-1": 1, "b-2": 2, "b-3": 3]),
        "c": .init(topic: .agents, needs: ["b"], levels: ["c-1": 1, "c-2": 2, "c-3": 3]),
        "d": .init(topic: .git, needs: [], levels: ["d-1": 1, "d-2": 1, "d-3": 1]),
    ],
    templates: [
        .init(goal: .buildApp, unitIds: ["a", "b", "c", "d"], experiencedUnitIds: ["d"]),
        .init(goal: .learnFoundations, unitIds: ["d"], experiencedUnitIds: []),
    ]
)

private let builder = PlanBuilder(content: content, units: ["a", "b", "c", "d"].map { unit($0) })

private func answers(
    _ experience: BuildExperience = .nothingYet,
    ai: AICodingUse = .notYet,
    goal: PlanGoal = .buildApp,
    knows: Set<PlanTopic> = []
) -> PlanAnswers {
    PlanAnswers(experience: experience, aiUse: ai, goal: goal, knownTopics: knows)
}

struct PlanBuilderTests {
    @Test func aBeginnerGetsEveryLessonAndNoAdvancedUnits() {
        let plan = builder.plan(for: answers())
        #expect(plan.unitIds == ["a", "b", "c"])
        #expect(plan.optionalLessonIds.isEmpty)
    }

    @Test func onlySomeoneWhoHasBuiltNothingStartsFromZero() {
        let withStart = PlanContent(units: content.units, fromZeroUnitIds: ["d"], templates: [
            .init(goal: .buildApp, unitIds: ["a", "b"], experiencedUnitIds: []),
        ])
        let starting = PlanBuilder(content: withStart, units: ["a", "b", "d"].map { unit($0) })
        #expect(starting.plan(for: answers()).unitIds == ["d", "a", "b"])
        #expect(starting.plan(for: answers(.somethingSmall)).unitIds == ["a", "b"])
    }

    @Test func aSoftwareJobAddsAdvancedUnitsButAssumesNoKnowledge() {
        let plan = builder.plan(for: answers(.softwareJob))
        #expect(plan.unitIds == ["a", "b", "c", "d"])
        #expect(plan.optionalLessonIds.isEmpty)
    }

    @Test func aKnownTopicSkipsMoreForSomeoneWhoHasShipped() {
        #expect(builder.plan(for: answers(.somethingSmall, knows: [.web])).optionalLessonIds == ["a-1"])
        #expect(builder.plan(for: answers(.usedByOthers, knows: [.web])).optionalLessonIds == ["a-1", "a-2"])
    }

    @Test func workingWithAnAgentCountsAsKnowingAgents() {
        #expect(builder.plan(for: answers(ai: .agent)).optionalLessonIds == ["c-1"])
        #expect(builder.plan(for: answers(ai: .chat)).optionalLessonIds.isEmpty)
    }

    @Test func aUnitWithOnlyBasicsKeepsItsLessons() {
        let plan = builder.plan(for: answers(.softwareJob, goal: .learnFoundations, knows: [.git]))
        #expect(plan.unitIds == ["d"])
        #expect(plan.optionalLessonIds.isEmpty)
    }

    @Test func unitsThisBuildDoesNotHaveAreLeftOut() {
        let small = PlanBuilder(content: content, units: [unit("a"), unit("c")])
        #expect(small.plan(for: answers()).unitIds == ["a", "c"])
    }

    @Test func answersKeepTopicsInAFixedOrderAndSurviveStorage() throws {
        let value = answers(knows: [.git, .web, .agents])
        #expect(value.knownTopics == [.web, .git])
        let plan = builder.plan(for: value)
        let decoded = try JSONDecoder().decode(LearningPlan.self, from: JSONEncoder().encode(plan))
        #expect(decoded == plan)
    }
}

struct PlanChangesTests {
    private let foundations = builder.plan(for: answers(goal: .learnFoundations))

    @Test func addingAUnitBringsWhatItNeedsFirst() {
        let result = builder.apply(.init(addUnitIds: ["c"]), to: foundations, limits: .onboarding)
        #expect(result.plan.unitIds == ["d", "a", "b", "c"])
        #expect(result.applied.addUnitIds == ["a", "b", "c"])
    }

    @Test func anAddedUnitSkipsWhatTheLearnerKnows() {
        let plan = builder.plan(for: answers(goal: .learnFoundations, knows: [.web]))
        let result = builder.apply(.init(addUnitIds: ["a"]), to: plan, limits: .onboarding)
        #expect(result.plan.optionalLessonIds == ["a-1"])
    }

    @Test func aUnitMovedToTheFrontStaysAfterWhatItNeeds() {
        let plan = builder.plan(for: answers(.softwareJob))
        let result = builder.apply(.init(firstUnitIds: ["d", "b"]), to: plan, limits: .onboarding)
        #expect(result.plan.unitIds == ["d", "a", "b", "c"])
        #expect(result.applied.firstUnitIds == ["d", "b"])
    }

    @Test func aMoveThatChangesNothingIsNotReported() {
        let plan = builder.plan(for: answers())
        #expect(builder.apply(.init(firstUnitIds: ["a"]), to: plan, limits: .chat).applied.isEmpty)
    }

    @Test func onlyTheChatAndTheLearnerCanRemoveUnits() {
        let plan = builder.plan(for: answers())
        let changes = PlanChanges(removeUnitIds: ["b"])
        #expect(builder.apply(changes, to: plan, limits: .onboarding).plan == plan)
        #expect(builder.apply(changes, to: plan, limits: .chat).plan.unitIds == ["a", "c"])
    }

    @Test func theLastUnitCannotBeRemoved() {
        #expect(builder.apply(.init(removeUnitIds: ["d"]), to: foundations, limits: .learner).plan.unitIds == ["d"])
    }

    @Test func aUnitKeepsAtLeastOneRequiredLesson() {
        let changes = PlanChanges(optionalLessonIds: ["d-1", "d-2", "d-3"])
        let result = builder.apply(changes, to: foundations, limits: .learner)
        #expect(result.plan.optionalLessonIds == ["d-1", "d-2"])
        #expect(result.applied.optionalLessonIds == ["d-1", "d-2"])
    }

    @Test func onboardingNeverSkipsDeepLessons() {
        let plan = builder.plan(for: answers())
        let changes = PlanChanges(optionalLessonIds: ["a-2", "a-3"])
        #expect(builder.apply(changes, to: plan, limits: .onboarding).plan.optionalLessonIds == ["a-2"])
    }

    @Test func aLessonCanBecomeRequiredAgain() {
        let plan = builder.plan(for: answers(.softwareJob, knows: [.web]))
        let result = builder.apply(.init(requiredLessonIds: ["a-2"]), to: plan, limits: .chat)
        #expect(result.plan.optionalLessonIds == ["a-1"])
    }

    @Test func unknownIdsAndChangesOverTheLimitAreDropped() {
        let unknown = PlanChanges(addUnitIds: ["zz"], removeUnitIds: ["zz"], firstUnitIds: ["zz"],
                                  optionalLessonIds: ["zz-1"], requiredLessonIds: ["zz-1"])
        #expect(builder.apply(unknown, to: foundations, limits: .chat).applied.isEmpty)

        let plan = builder.plan(for: answers(.softwareJob))
        let many = PlanChanges(optionalLessonIds: ["a-1", "a-2", "b-1", "b-2", "c-1", "c-2", "d-1"])
        #expect(builder.apply(many, to: plan, limits: .onboarding).applied.optionalLessonIds.count == 5)
    }
}

/// The real templates over the real lessons, for every combination of answers.
struct BundledPlanTests {
    @Test func everyAnswerGivesAUsablePlan() throws {
        let library = ContentLibrary.bundled()
        let content = try #require(PlanContent.bundled())
        let builder = PlanBuilder(content: content, units: library.units.values)
        let asked = PlanTopic.askedAbout
        var problems: [String] = []
        for experience in BuildExperience.allCases {
            for aiUse in AICodingUse.allCases {
                for goal in PlanGoal.allCases {
                    for mask in 0..<(1 << asked.count) {
                        let known = Set(asked.indices.filter { mask & (1 << $0) != 0 }.map { asked[$0] })
                        let answers = PlanAnswers(experience: experience, aiUse: aiUse, goal: goal, knownTopics: known)
                        let plan = builder.plan(for: answers)
                        if plan.units.count < 8 { problems.append("\(answers): only \(plan.units.count) units") }
                        for (index, planned) in plan.units.enumerated() {
                            let unit = library.units[planned.unitId]
                            if planned.optionalLessonIds.count >= unit?.lessonIds.count ?? 0 {
                                problems.append("\(answers): nothing required in \(planned.unitId)")
                            }
                            let before = plan.unitIds.prefix(index)
                            for need in content.units[planned.unitId]?.needs ?? [] where !before.contains(need) {
                                problems.append("\(answers): \(planned.unitId) comes before \(need)")
                            }
                        }
                    }
                }
            }
        }
        #expect(problems.isEmpty, "\(problems.prefix(5))")
    }

    @Test func differentLearnersGetDifferentPlans() throws {
        let content = try #require(PlanContent.bundled())
        let builder = PlanBuilder(content: content, units: ContentLibrary.bundled().units.values)
        let beginner = builder.plan(for: answers())
        let engineer = builder.plan(for: answers(.softwareJob, ai: .agent, goal: .codeWithAgents, knows: [.web, .data, .git]))
        #expect(beginner.optionalLessonIds.isEmpty)
        #expect(engineer.optionalLessonIds.count > 20)
        #expect(beginner.unitIds.first != engineer.unitIds.first)
        #expect(Set(beginner.unitIds) != Set(engineer.unitIds))
    }
}
