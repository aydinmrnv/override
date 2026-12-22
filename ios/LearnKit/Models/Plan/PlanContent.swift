import Foundation
import OSLog

/// Lesson tags and plan templates: the bundled copy of `content/plans.json`
/// (docs/04-curriculum.md, Tailored plans). The pipeline checks it before it ships.
public struct PlanContent: Codable, Hashable, Sendable {
    public struct UnitTags: Codable, Hashable, Sendable {
        public let topic: PlanTopic
        /// Units that come earlier in a plan that has this one.
        public let needs: [String]
        /// Lesson id to level: 1 basics, 2 everyday use, 3 deep.
        public let levels: [String: Int]

        public init(topic: PlanTopic, needs: [String], levels: [String: Int]) {
            self.topic = topic
            self.needs = needs
            self.levels = levels
        }
    }

    public struct Template: Codable, Hashable, Sendable {
        public let goal: PlanGoal
        public let unitIds: [String]
        /// Units of `unitIds` that only learners who have shipped software get.
        public let experiencedUnitIds: [String]

        public init(goal: PlanGoal, unitIds: [String], experiencedUnitIds: [String]) {
            self.goal = goal
            self.unitIds = unitIds
            self.experiencedUnitIds = experiencedUnitIds
        }
    }

    public let version: Int
    public let units: [String: UnitTags]
    /// Units that start every plan of a learner who has built nothing yet, in order.
    public let fromZeroUnitIds: [String]
    public let templates: [Template]

    public init(version: Int = 1, units: [String: UnitTags], fromZeroUnitIds: [String] = [], templates: [Template]) {
        self.version = version
        self.fromZeroUnitIds = fromZeroUnitIds
        self.units = units
        self.templates = templates
    }

    /// The bundled file name (without extension).
    public static let resourceName = "plans"

    /// The copy bundled in the app. `nil` when it is missing or broken: the learner then gets
    /// the normal path.
    public static func bundled(in bundle: Bundle = .main) -> PlanContent? {
        guard let url = bundle.url(forResource: resourceName, withExtension: "json") else { return nil }
        do {
            return try JSONDecoder().decode(PlanContent.self, from: Data(contentsOf: url))
        } catch {
            Logger(subsystem: "LearnKit", category: "Content")
                .warning("Plan tags failed to decode: \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
