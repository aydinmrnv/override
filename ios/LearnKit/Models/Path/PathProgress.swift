import Foundation

/// A unit's progress status (docs/12-data-models.md, "Unit progress status"). A unit with no status
/// is neither completed nor skipped; its progress comes from lesson progress.
public enum UnitProgressStatus: String, Codable, CaseIterable, Hashable, Sendable {
    /// The checkpoint was passed after the unit's lessons.
    case completed
    /// Skipped by a quick check or by testing out. Stays skipped even if every lesson is played later.
    case skipped
}

/// How a skipped unit was skipped (`skip_method`).
public enum SkipMethod: String, Codable, CaseIterable, Hashable, Sendable {
    case quickCheck
    case testOut
}

/// What the path planner needs to know about a learner's progress.
public struct PathProgress: Hashable, Sendable {
    /// Status per unit id. Units that are neither completed nor skipped are absent.
    public var unitStatus: [String: UnitProgressStatus]
    /// Lesson ids (including checkpoints) completed at least once, from lesson progress.
    public var completedLessonIds: Set<String>

    public init(unitStatus: [String: UnitProgressStatus] = [:], completedLessonIds: Set<String> = []) {
        self.unitStatus = unitStatus
        self.completedLessonIds = completedLessonIds
    }

    /// Completed or skipped.
    public func isDone(_ unitId: String) -> Bool {
        unitStatus[unitId] != nil
    }
}
