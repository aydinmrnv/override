import Foundation

/// Where a learner starts on the path (docs/04-curriculum.md, "Learner profiles and start points").
/// The profile only decides the start unit and which units are offered as quick checks; every
/// learner gets the same lessons.
public enum LearnerProfile: String, Codable, CaseIterable, Hashable, Sendable {
    case starter
    case builder
    case shipper

    /// The profile used when none is stored yet (docs/19-screens.md, S3, "No learner profile yet").
    public static let fallback: LearnerProfile = .starter

    /// The S3 learner profile rule. First matching row wins:
    /// 1. Shipped to real users, uses Git by hand, and uses an AI editor or a terminal agent: Shipper.
    /// 2. Shipped a prototype or to real users: Builder.
    /// 3. Never shipped: Starter.
    /// The build goal (page 4) never changes the profile.
    public static func place(shippedLevel: ShippedLevel, gitLevel: GitLevel, aiTools: [AITool]) -> LearnerProfile {
        if shippedLevel == .realUsers, gitLevel == .usesIt, aiTools.contains(where: \.isEditorOrTerminal) {
            return .shipper
        }
        switch shippedLevel {
        case .prototype, .realUsers: return .builder
        case .never: return .starter
        }
    }

    /// A stored profile, or the fallback (Starter) when there is none yet.
    public static func resolved(_ stored: LearnerProfile?) -> LearnerProfile {
        stored ?? fallback
    }
}

/// Which examples a learner sees in `u04`, `u05`, and `u12` (docs/19-screens.md, S3). Never changes
/// which lessons run.
public enum ToolFamily: String, Codable, CaseIterable, Hashable, Sendable {
    case appBuilder
    case editorAndTerminal

    /// The tool family used when none is stored yet (S3, "No learner profile yet").
    public static let fallback: ToolFamily = .appBuilder

    /// Editor and terminal if the learner picked an AI editor or a terminal agent (even with other
    /// tools), else app builder.
    public static func from(aiTools: [AITool]) -> ToolFamily {
        aiTools.contains(where: \.isEditorOrTerminal) ? .editorAndTerminal : .appBuilder
    }

    /// A stored tool family, or the fallback (App builder) when there is none yet.
    public static func resolved(_ stored: ToolFamily?) -> ToolFamily {
        stored ?? fallback
    }
}
