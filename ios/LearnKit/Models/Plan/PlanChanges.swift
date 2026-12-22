import Foundation

/// Changes to a plan, from the learner or proposed by the plan AI (`POST /ai/plan`).
/// `PlanBuilder.apply` checks every one and reports what it really did.
public struct PlanChanges: Codable, Hashable, Sendable {
    public var addUnitIds: [String]
    public var removeUnitIds: [String]
    /// Units to do first, in this order.
    public var firstUnitIds: [String]
    /// Lessons to make optional.
    public var optionalLessonIds: [String]
    /// Lessons to make required.
    public var requiredLessonIds: [String]

    public init(
        addUnitIds: [String] = [],
        removeUnitIds: [String] = [],
        firstUnitIds: [String] = [],
        optionalLessonIds: [String] = [],
        requiredLessonIds: [String] = []
    ) {
        self.addUnitIds = addUnitIds
        self.removeUnitIds = removeUnitIds
        self.firstUnitIds = firstUnitIds
        self.optionalLessonIds = optionalLessonIds
        self.requiredLessonIds = requiredLessonIds
    }

    public var isEmpty: Bool { self == PlanChanges() }

    /// How much one set of changes may do (docs/04-curriculum.md, The plan AI).
    public struct Limits: Hashable, Sendable {
        public let units: Int
        public let lessons: Int
        public let canRemoveUnits: Bool
        /// The deepest lessons that can become optional.
        public let maxOptionalLevel: Int

        /// Small changes to a new plan, applied without asking.
        public static let onboarding = Limits(units: 2, lessons: 5, canRemoveUnits: false, maxOptionalLevel: 2)
        /// Changes the learner looks at and applies.
        public static let chat = Limits(units: 5, lessons: 10, canRemoveUnits: true, maxOptionalLevel: 3)
        /// The learner's own edits.
        public static let learner = Limits(units: .max, lessons: .max, canRemoveUnits: true, maxOptionalLevel: 3)
    }
}
