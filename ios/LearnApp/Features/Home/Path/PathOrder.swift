import Models

/// The units in the order the path shows them (docs/04-curriculum.md, Tailored plans). With a
/// plan: the plan's units first, then every other unit under "More to learn", grouped by topic.
/// Without one: every unit by `Unit.order`. A unit's number is its place here, 1-based.
nonisolated struct PathOrder {
    nonisolated struct Entry {
        let unit: Models.Unit
        /// False for units under "More to learn". Always true without a plan.
        let isInPlan: Bool
        let topic: PlanTopic?
        /// Lessons the plan lets the learner skip.
        let optionalLessonIds: Set<String>

        /// The lessons that finish the unit.
        var requiredLessonIds: [String] { unit.lessonIds.filter { !optionalLessonIds.contains($0) } }
    }

    let entries: [Entry]

    /// - Parameters:
    ///   - plan: The learner's plan. Units it names that are not in `units` are skipped. A plan
    ///     with no known unit counts as no plan.
    ///   - topics: Topic by unit id, for the groups under "More to learn".
    init(units: [Models.Unit], plan: LearningPlan? = nil, topics: [String: PlanTopic] = [:]) {
        let sorted = units.sorted(by: Models.Unit.comesBefore)
        let byId = Dictionary(units.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen: Set<String> = []
        let planned: [Entry] = (plan?.units ?? []).compactMap { planned in
            guard let unit = byId[planned.unitId], seen.insert(unit.id).inserted else { return nil }
            return Entry(unit: unit, isInPlan: true, topic: topics[unit.id],
                         optionalLessonIds: Set(planned.optionalLessonIds))
        }
        guard !planned.isEmpty else {
            entries = sorted.map { Entry(unit: $0, isInPlan: true, topic: topics[$0.id], optionalLessonIds: []) }
            return
        }
        let others = sorted.filter { !seen.contains($0.id) }
        var groups: [PlanTopic?] = []
        for unit in others where !groups.contains(topics[unit.id]) { groups.append(topics[unit.id]) }
        entries = planned + groups.flatMap { topic in
            others.filter { topics[$0.id] == topic }
                .map { Entry(unit: $0, isInPlan: false, topic: topic, optionalLessonIds: []) }
        }
    }
}
