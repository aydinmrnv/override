import Foundation

/// The setup answers from the onboarding questions (docs/19-screens.md, S3) and Redo setup (S57).
/// JSON names match `GET /me` and `PATCH /me` (docs/12-data-models.md, "Setup answers and learner
/// profile"). The learner profile and tool family are derived from these on the device.
public struct SetupAnswers: Codable, Hashable, Sendable {
    public var shippedLevel: ShippedLevel
    public var gitLevel: GitLevel
    /// The AI tools page (multi-select), in the order of `AITool.allCases`.
    /// Either 1 or more real tools, or exactly `[.none]`.
    public var aiTools: [AITool]
    public var buildGoal: BuildGoal

    public init(shippedLevel: ShippedLevel, gitLevel: GitLevel, aiTools: [AITool], buildGoal: BuildGoal) {
        self.shippedLevel = shippedLevel
        self.gitLevel = gitLevel
        self.aiTools = AITool.normalized(aiTools)
        self.buildGoal = buildGoal
    }

    /// The learner profile these answers place the learner on (S3 rule table).
    public var learnerProfile: LearnerProfile {
        LearnerProfile.place(shippedLevel: shippedLevel, gitLevel: gitLevel, aiTools: aiTools)
    }

    /// The tool family these answers give (S3 tool family table).
    public var toolFamily: ToolFamily {
        ToolFamily.from(aiTools: aiTools)
    }
}

/// S3 page 1: "Have you shipped something?"
public enum ShippedLevel: String, Codable, CaseIterable, Hashable, Sendable {
    case never
    case prototype
    case realUsers
}

/// S3 page 2: "Git?"
public enum GitLevel: String, Codable, CaseIterable, Hashable, Sendable {
    case neverHeard
    case aiDoesIt
    case usesIt
}

/// S3 page 3: "Which AI tools do you use?" (multi-select).
public enum AITool: String, Codable, CaseIterable, Hashable, Sendable {
    case chat
    case appBuilder
    case aiEditor
    case terminalAgent
    /// "None yet". Exclusive: it never appears together with another tool.
    case none

    /// The selection after tapping `tool` (S3 page 3). Tapping a selected option clears it.
    /// Selecting "None yet" clears the others, and selecting any other option clears "None yet".
    /// The result is in `allCases` order with no duplicates.
    public static func toggling(_ tool: AITool, in selection: [AITool]) -> [AITool] {
        var set = Set(selection)
        if set.contains(tool) {
            set.remove(tool)
        } else if tool == .none {
            set = [.none]
        } else {
            set.remove(.none)
            set.insert(tool)
        }
        return allCases.filter(set.contains)
    }

    /// `allCases` order, no duplicates, and "None yet" dropped when a real tool is also present.
    public static func normalized(_ selection: [AITool]) -> [AITool] {
        var set = Set(selection)
        if set.count > 1 { set.remove(.none) }
        return allCases.filter(set.contains)
    }

    /// Whether a selection can be saved: at least one option, no repeats, and "None yet" only on its own.
    public static func isValidSelection(_ selection: [AITool]) -> Bool {
        let set = Set(selection)
        guard !set.isEmpty, set.count == selection.count else { return false }
        return !set.contains(.none) || set.count == 1
    }

    /// An AI editor (Cursor, Windsurf) or a terminal agent (Claude Code, Codex).
    var isEditorOrTerminal: Bool {
        self == .aiEditor || self == .terminalAgent
    }
}

/// S3 page 4: "What do you want to build?" Never changes placement at launch.
public enum BuildGoal: String, Codable, CaseIterable, Hashable, Sendable {
    case website
    case mobileApp
    case workTool
    case product
}
