import Foundation
import Models
import Testing
@testable import LearnApp

private let savedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func freshDefaults() -> UserDefaults {
    let suite = "tests.setup.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.removePersistentDomain(forName: suite)
    return defaults
}

private let shipperAnswers = SetupAnswers(shippedLevel: .realUsers, gitLevel: .usesIt, aiTools: [.chat, .terminalAgent], buildGoal: .product)
private let builderAnswers = SetupAnswers(shippedLevel: .prototype, gitLevel: .aiDoesIt, aiTools: [.appBuilder], buildGoal: .website)

/// Setup answer persistence (docs/19-screens.md, S3 and S57).
@MainActor
struct SetupStoreTests {
    @Test func startsEmptyWithFallbacks() {
        let store = SetupStore(defaults: freshDefaults())
        #expect(!store.hasCompletedSetup)
        #expect(store.answers == nil)
        #expect(store.learnerProfile == .starter)
        #expect(store.toolFamily == .appBuilder)
        #expect(store.dailyGoalLessons == 1)
    }

    @Test func completeSetupSavesAnswersProfileToolFamilyAndGoal() {
        let defaults = freshDefaults()
        let store = SetupStore(defaults: defaults, now: { savedAt })
        store.completeSetup(shipperAnswers, dailyGoalLessons: 3)

        #expect(store.hasCompletedSetup)
        #expect(store.answers == shipperAnswers)
        #expect(store.learnerProfile == .shipper)
        #expect(store.toolFamily == .editorAndTerminal)
        #expect(store.dailyGoalLessons == 3)
        #expect(store.setup?.completedAt == savedAt)
        #expect(store.setup?.needsSync == true)
    }

    @Test func answersSurviveARelaunch() {
        let defaults = freshDefaults()
        SetupStore(defaults: defaults, now: { savedAt }).completeSetup(shipperAnswers, dailyGoalLessons: 2)

        let relaunched = SetupStore(defaults: defaults)
        #expect(relaunched.hasCompletedSetup)
        #expect(relaunched.answers == shipperAnswers)
        #expect(relaunched.learnerProfile == .shipper)
        #expect(relaunched.toolFamily == .editorAndTerminal)
        #expect(relaunched.dailyGoalLessons == 2)
        #expect(relaunched.setup?.completedAt == savedAt)
    }

    @Test func redoSetupRecomputesProfileAndKeepsDailyGoal() {
        let defaults = freshDefaults()
        let store = SetupStore(defaults: defaults)
        store.completeSetup(shipperAnswers, dailyGoalLessons: 2)
        store.redoSetup(builderAnswers)

        #expect(store.answers == builderAnswers)
        #expect(store.learnerProfile == .builder)
        #expect(store.toolFamily == .appBuilder)
        #expect(store.dailyGoalLessons == 2)

        let relaunched = SetupStore(defaults: defaults)
        #expect(relaunched.answers == builderAnswers)
        #expect(relaunched.learnerProfile == .builder)
    }

    @Test(arguments: [0, 4, -1])
    func invalidDailyGoalIsIgnored(goal: Int) {
        let store = SetupStore(defaults: freshDefaults())
        store.setDailyGoal(2)
        store.setDailyGoal(goal)
        #expect(store.dailyGoalLessons == 2)
    }

    @Test func storedGoalOutOfRangeFallsBackToOne() {
        let defaults = freshDefaults()
        defaults.set(7, forKey: SetupStore.dailyGoalKey)
        #expect(SetupStore(defaults: defaults).dailyGoalLessons == 1)
    }

    @Test func corruptStoredSetupReadsAsNotDone() {
        let defaults = freshDefaults()
        defaults.set(Data("not json".utf8), forKey: SetupStore.storageKey)
        let store = SetupStore(defaults: defaults)
        #expect(!store.hasCompletedSetup)
        #expect(store.learnerProfile == .starter)
    }
}

/// The page flow of the setup questions (S3, S57).
@MainActor
struct SetupQuestionsModelTests {
    @Test func onboardingHasFivePagesAndRedoFour() {
        #expect(SetupQuestionsModel(mode: .onboarding).pages == SetupQuestionPage.allCases)
        let redo = SetupQuestionsModel(mode: .redo)
        #expect(redo.pages == [.shipped, .git, .aiTools, .buildGoal])
        #expect(redo.isLast(.buildGoal))
        #expect(!SetupQuestionsModel(mode: .onboarding).isLast(.buildGoal))
        #expect(redo.number(of: .aiTools) == 3)
    }

    @Test func continueNeedsAChoice() {
        let model = SetupQuestionsModel(mode: .onboarding)
        #expect(!model.canContinue(on: .shipped))
        #expect(!model.canContinue(on: .git))
        #expect(!model.canContinue(on: .aiTools))
        #expect(!model.canContinue(on: .buildGoal))
        // The daily goal has 1 lesson selected by default.
        #expect(model.canContinue(on: .dailyGoal))
        #expect(model.dailyGoalLessons == 1)

        model.shippedLevel = .never
        model.gitLevel = .neverHeard
        model.toggle(.chat)
        model.buildGoal = .website
        #expect(model.canContinue(on: .shipped))
        #expect(model.canContinue(on: .git))
        #expect(model.canContinue(on: .aiTools))
        #expect(model.canContinue(on: .buildGoal))
        #expect(model.answers == SetupAnswers(shippedLevel: .never, gitLevel: .neverHeard, aiTools: [.chat], buildGoal: .website))
    }

    @Test func untogglingTheLastToolDisablesContinue() {
        let model = SetupQuestionsModel(mode: .onboarding)
        model.toggle(.aiEditor)
        model.toggle(.aiEditor)
        #expect(model.aiTools.isEmpty)
        #expect(!model.canContinue(on: .aiTools))
    }

    @Test func noneYetClearsOthersAndReportsIt() {
        let model = SetupQuestionsModel(mode: .onboarding)
        #expect(model.toggle(.chat) == false)
        #expect(model.toggle(.aiEditor) == false)
        #expect(model.toggle(.none) == true)
        #expect(model.aiTools == [.none])
        // Choosing a tool clears "None yet" without an announcement.
        #expect(model.toggle(.terminalAgent) == false)
        #expect(model.aiTools == [.terminalAgent])
        // "None yet" with nothing else selected clears nothing.
        let empty = SetupQuestionsModel(mode: .onboarding)
        #expect(empty.toggle(.none) == false)
    }

    @Test func redoPreselectsCurrentAnswers() {
        let model = SetupQuestionsModel(mode: .redo, current: shipperAnswers)
        #expect(model.answers == shipperAnswers)
        #expect(SetupQuestionPage.allCases.dropLast().allSatisfy(model.canContinue(on:)))
    }

    @Test func restoredGoalIsPreselected() {
        #expect(SetupQuestionsModel(mode: .onboarding, dailyGoalLessons: 3).dailyGoalLessons == 3)
        #expect(SetupQuestionsModel(mode: .onboarding, dailyGoalLessons: 9).dailyGoalLessons == 1)
    }

    @Test func redoConfirmationNamesTheStartUnit() {
        let units = [
            Unit(id: "u01", title: "One", concepts: [], basedOn: [], lessonIds: [], skippableBy: [.builder, .shipper]),
            Unit(id: "u02", title: "Two", concepts: [], basedOn: [], lessonIds: [], skippableBy: [.shipper]),
        ]
        let planner = PathPlanner(units: units)
        #expect(ProfileView.redoConfirmation(for: .builder, planner: planner) == "Your path now starts at Unit 2.")
        #expect(ProfileView.redoConfirmation(for: .starter, planner: planner) == "Your path now starts at Unit 1.")
        #expect(ProfileView.redoConfirmation(for: .shipper, planner: planner) == "Your answers are saved.")
    }
}
