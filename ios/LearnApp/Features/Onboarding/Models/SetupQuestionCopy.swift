import Foundation
import Models

/// The copy of the setup questions (docs/19-screens.md, S3). Tool names are lesson content, not
/// brand strings: they live in the String Catalog like any other copy.
extension SetupQuestionPage {
    var question: String {
        switch self {
        case .shipped: String(localized: "Have you shipped something?", comment: "Setup question 1.")
        case .git: String(localized: "Git?", comment: "Setup question 2.")
        case .aiTools: String(localized: "Which AI tools do you use?", comment: "Setup question 3.")
        case .buildGoal: String(localized: "What do you want to build?", comment: "Setup question 4.")
        case .dailyGoal: String(localized: "Pick a daily goal.", comment: "Setup question 5.")
        }
    }

    var hint: String? {
        switch self {
        case .git: String(localized: "The tool that saves versions of your code.", comment: "Setup question 2 hint.")
        case .aiTools: String(localized: "Pick all that apply.", comment: "Setup question 3 hint (multi-select).")
        case .shipped, .buildGoal, .dailyGoal: nil
        }
    }
}

extension ShippedLevel {
    var title: String {
        switch self {
        case .never: String(localized: "Never", comment: "Setup question 1 option.")
        case .prototype: String(localized: "A prototype only I use", comment: "Setup question 1 option.")
        case .realUsers: String(localized: "Something real people use", comment: "Setup question 1 option.")
        }
    }
}

extension GitLevel {
    var title: String {
        switch self {
        case .neverHeard: String(localized: "Never heard of it", comment: "Setup question 2 option.")
        case .aiDoesIt: String(localized: "The AI does it for me", comment: "Setup question 2 option.")
        case .usesIt: String(localized: "I use it myself", comment: "Setup question 2 option.")
        }
    }
}

extension AITool {
    var title: String {
        switch self {
        case .chat: String(localized: "AI chat", comment: "Setup question 3 option.")
        case .appBuilder: String(localized: "App builders (Lovable, Bolt, Replit, v0)", comment: "Setup question 3 option. Tool names are examples.")
        case .aiEditor: String(localized: "AI editors (Cursor, Windsurf)", comment: "Setup question 3 option. Tool names are examples.")
        case .terminalAgent: String(localized: "Terminal agents (Claude Code, Codex)", comment: "Setup question 3 option. Tool names are examples.")
        case .none: String(localized: "None yet", comment: "Setup question 3 option. Clears the other choices.")
        }
    }

    /// Spoken label: the parentheses read as a pause ("AI editors, Cursor, Windsurf").
    var accessibilityTitle: String {
        switch self {
        case .chat: title
        case .appBuilder: String(localized: "App builders, Lovable, Bolt, Replit, v0", comment: "VoiceOver label of setup question 3 option.")
        case .aiEditor: String(localized: "AI editors, Cursor, Windsurf", comment: "VoiceOver label of setup question 3 option.")
        case .terminalAgent: String(localized: "Terminal agents, Claude Code, Codex", comment: "VoiceOver label of setup question 3 option.")
        case .none: title
        }
    }
}

extension BuildGoal {
    var title: String {
        switch self {
        case .website: String(localized: "A website", comment: "Setup question 4 option.")
        case .mobileApp: String(localized: "A mobile app", comment: "Setup question 4 option.")
        case .workTool: String(localized: "A tool for my work", comment: "Setup question 4 option.")
        case .product: String(localized: "A product with logins and payments", comment: "Setup question 4 option.")
        }
    }
}

enum DailyGoalCopy {
    static func title(lessons: Int) -> String {
        switch lessons {
        case 2: String(localized: "2 lessons a day (about 10 min)", comment: "Setup question 5 option.")
        case 3: String(localized: "3 lessons a day (about 15 min)", comment: "Setup question 5 option.")
        default: String(localized: "1 lesson a day (about 5 min)", comment: "Setup question 5 option.")
        }
    }
}

extension LearnerProfile {
    /// Shown as the detail of the Settings "Redo setup" row.
    var title: String {
        switch self {
        case .starter: String(localized: "Starter", comment: "Learner profile name.")
        case .builder: String(localized: "Builder", comment: "Learner profile name.")
        case .shipper: String(localized: "Shipper", comment: "Learner profile name.")
        }
    }
}
