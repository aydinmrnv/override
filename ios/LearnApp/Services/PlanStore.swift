import Foundation
import Models
import Observation

/// The learner's own plan on this device (docs/04-curriculum.md, Tailored plans). Injected
/// through `@Environment(PlanStore.self)`. No plan means the normal path.
@Observable
final class PlanStore {
    static let storageKey = "learning.plan"

    private(set) var plan: LearningPlan?
    /// Topic by unit id, for the groups under "More to learn".
    let topics: [String: PlanTopic]

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, content: PlanContent? = .bundled()) {
        self.defaults = defaults
        topics = content?.units.mapValues(\.topic) ?? [:]
        // A plan this build can't read counts as no plan.
        plan = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(LearningPlan.self, from: $0) }
    }

    func save(_ plan: LearningPlan) {
        self.plan = plan
        if let data = try? JSONEncoder().encode(plan) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    /// Back to the normal path (onboarding starts again).
    func reset() {
        plan = nil
        defaults.removeObject(forKey: Self.storageKey)
    }
}
