import Foundation
import Models
import Observation

/// One page of the setup questions (docs/19-screens.md, S3).
enum SetupQuestionPage: Int, CaseIterable, Hashable, Sendable {
    case shipped, git, aiTools, buildGoal, dailyGoal
}

/// Where the setup questions run.
enum SetupQuestionsMode: Hashable, Sendable {
    /// S3: all five pages, the last one is the daily goal.
    case onboarding
    /// S57: pages 1 to 4 with the current answers preselected; the last button reads "Save".
    case redo
}

/// The answers being chosen across the setup pages. Answers are kept when the learner goes back.
/// No page advances on its own: Continue is the only way forward (S3).
@Observable
final class SetupQuestionsModel {
    let mode: SetupQuestionsMode

    var shippedLevel: ShippedLevel?
    var gitLevel: GitLevel?
    /// In `AITool.allCases` order. "None yet" is exclusive.
    private(set) var aiTools: [AITool]
    var buildGoal: BuildGoal?
    /// Lessons a day (page 5).
    var dailyGoalLessons: Int

    /// - Parameters:
    ///   - current: Answers to preselect (Redo setup). Nil starts with nothing chosen.
    ///   - dailyGoalLessons: The goal to preselect: 1 by default, or a restored goal.
    init(mode: SetupQuestionsMode, current: SetupAnswers? = nil, dailyGoalLessons: Int = SetupStore.defaultDailyGoal) {
        self.mode = mode
        shippedLevel = current?.shippedLevel
        gitLevel = current?.gitLevel
        aiTools = current?.aiTools ?? []
        buildGoal = current?.buildGoal
        self.dailyGoalLessons = SetupStore.dailyGoalOptions.contains(dailyGoalLessons)
            ? dailyGoalLessons : SetupStore.defaultDailyGoal
    }

    /// The pages this mode shows, in order.
    var pages: [SetupQuestionPage] {
        switch mode {
        case .onboarding: SetupQuestionPage.allCases
        case .redo: SetupQuestionPage.allCases.filter { $0 != .dailyGoal }
        }
    }

    var firstPage: SetupQuestionPage { pages[0] }

    /// The page after `page`, or nil on the last page.
    func page(after page: SetupQuestionPage) -> SetupQuestionPage? {
        guard let index = pages.firstIndex(of: page), index + 1 < pages.count else { return nil }
        return pages[index + 1]
    }

    func isLast(_ page: SetupQuestionPage) -> Bool { self.page(after: page) == nil }

    /// One-based page number, for the progress bar ("Question 2 of 5").
    func number(of page: SetupQuestionPage) -> Int {
        (pages.firstIndex(of: page) ?? 0) + 1
    }

    /// Continue is enabled once the page has a choice (page 3: at least one tool).
    func canContinue(on page: SetupQuestionPage) -> Bool {
        switch page {
        case .shipped: shippedLevel != nil
        case .git: gitLevel != nil
        case .aiTools: AITool.isValidSelection(aiTools)
        case .buildGoal: buildGoal != nil
        case .dailyGoal: SetupStore.dailyGoalOptions.contains(dailyGoalLessons)
        }
    }

    func isSelected(_ tool: AITool) -> Bool { aiTools.contains(tool) }

    /// Toggles a tool on page 3. Returns true when choosing "None yet" cleared other choices (so
    /// VoiceOver can announce "Other choices cleared.").
    @discardableResult
    func toggle(_ tool: AITool) -> Bool {
        let before = Set(aiTools)
        aiTools = AITool.toggling(tool, in: aiTools)
        let removed = before.subtracting(aiTools).subtracting([tool])
        return tool == .none && !removed.isEmpty
    }

    /// The full set of answers, or nil while a page 1 to 4 answer is missing.
    var answers: SetupAnswers? {
        guard let shippedLevel, let gitLevel, let buildGoal, AITool.isValidSelection(aiTools) else { return nil }
        return SetupAnswers(shippedLevel: shippedLevel, gitLevel: gitLevel, aiTools: aiTools, buildGoal: buildGoal)
    }
}
