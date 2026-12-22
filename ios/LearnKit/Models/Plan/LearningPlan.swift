import Foundation

/// A learner's own plan: which units, in which order, and which lessons they can skip
/// (docs/04-curriculum.md, Tailored plans). Built by `PlanBuilder`, then changed by the learner
/// or the plan AI. Units that are not in it stay available after the plan.
public struct LearningPlan: Codable, Hashable, Sendable {
    public struct PlannedUnit: Codable, Hashable, Sendable, Identifiable {
        public let unitId: String
        /// Lessons the learner probably knows, in unit order. Everything else is required, so a
        /// lesson added to the unit later is required too.
        public internal(set) var optionalLessonIds: [String]

        public var id: String { unitId }

        public init(unitId: String, optionalLessonIds: [String] = []) {
            self.unitId = unitId
            self.optionalLessonIds = optionalLessonIds
        }
    }

    /// The answers the plan was built from, for "Start over" and for units added later.
    public let answers: PlanAnswers
    public internal(set) var units: [PlannedUnit]

    public init(answers: PlanAnswers, units: [PlannedUnit]) {
        self.answers = answers
        self.units = units
    }

    public var unitIds: [String] { units.map(\.unitId) }

    public var optionalLessonIds: Set<String> { Set(units.flatMap(\.optionalLessonIds)) }

    public func contains(unitId: String) -> Bool { units.contains { $0.unitId == unitId } }
}
