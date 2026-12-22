import Foundation

/// Turns onboarding answers into a plan, and changes a plan without breaking its rules
/// (docs/04-curriculum.md, Tailored plans). Pure: the same input always gives the same plan.
public struct PlanBuilder: Sendable {
    private let content: PlanContent
    /// Lesson ids in order, for the units this build has.
    private let lessonIds: [String: [String]]

    public init(content: PlanContent, units: some Sequence<Unit>) {
        self.content = content
        lessonIds = Dictionary(units.map { ($0.id, $0.lessonIds) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: - Building

    /// The plan for `answers`. Units this build doesn't have are left out.
    public func plan(for answers: PlanAnswers) -> LearningPlan {
        let template = content.templates.first { $0.goal == answers.goal }
        let fromZero = answers.experience == .nothingYet && template != nil ? content.fromZeroUnitIds : []
        let chosen = (template?.unitIds ?? [])
            .filter { answers.experience.hasShipped || template?.experiencedUnitIds.contains($0) != true }
        let units = (fromZero + chosen)
            .filter(exists)
            .map { plannedUnit($0, answers: answers) }
        return LearningPlan(answers: answers, units: units)
    }

    /// A unit with the lessons below the learner's level optional. The deepest lessons always
    /// stay required, so every unit teaches something.
    private func plannedUnit(_ unitId: String, answers: PlanAnswers) -> LearningPlan.PlannedUnit {
        guard let tags = content.units[unitId] else { return .init(unitId: unitId) }
        let lessons = lessonIds[unitId] ?? []
        let deepest = lessons.map { level(of: $0, in: unitId) }.max() ?? 1
        let start = min(answers.startLevel(in: tags.topic), deepest)
        return .init(unitId: unitId, optionalLessonIds: lessons.filter { level(of: $0, in: unitId) < start })
    }

    // MARK: - Changing

    /// Applies the changes that are allowed and drops the rest.
    /// - Returns: The new plan, and the changes that really happened (units added because
    ///   another unit needs them included).
    public func apply(
        _ changes: PlanChanges, to plan: LearningPlan, limits: PlanChanges.Limits
    ) -> (plan: LearningPlan, applied: PlanChanges) {
        var plan = plan
        var applied = PlanChanges()

        if limits.canRemoveUnits {
            for id in changes.removeUnitIds.prefix(limits.units) where plan.contains(unitId: id) && plan.units.count > 1 {
                plan.units.removeAll { $0.unitId == id }
                applied.removeUnitIds.append(id)
            }
        }
        for id in changes.addUnitIds.filter(exists).prefix(limits.units) where !applied.removeUnitIds.contains(id) {
            for unitId in needed(for: id) + [id] where !plan.contains(unitId: unitId) {
                plan.units.append(plannedUnit(unitId, answers: plan.answers))
                applied.addUnitIds.append(unitId)
                applied.removeUnitIds.removeAll { $0 == unitId }
            }
        }

        let first = Self.unique(changes.firstUnitIds.filter(plan.contains(unitId:))).prefix(limits.units)
        let order = Self.unique(first.flatMap { needed(for: $0).filter(plan.contains(unitId:)) + [$0] })
        let reordered = order.compactMap { id in plan.units.first { $0.unitId == id } }
            + plan.units.filter { !order.contains($0.unitId) }
        if reordered != plan.units {
            plan.units = reordered
            applied.firstUnitIds = Array(first)
        }

        var lessonsLeft = limits.lessons
        for index in plan.units.indices {
            let unitId = plan.units[index].unitId
            let lessons = lessonIds[unitId] ?? []
            var optional = Set(plan.units[index].optionalLessonIds)
            for id in lessons where lessonsLeft > 0 {
                if changes.requiredLessonIds.contains(id) {
                    guard optional.remove(id) != nil else { continue }
                    applied.requiredLessonIds.append(id)
                    lessonsLeft -= 1
                } else if changes.optionalLessonIds.contains(id), !optional.contains(id),
                          level(of: id, in: unitId) <= limits.maxOptionalLevel,
                          lessons.count(where: { !optional.contains($0) }) > 1 {
                    optional.insert(id)
                    applied.optionalLessonIds.append(id)
                    lessonsLeft -= 1
                }
            }
            plan.units[index].optionalLessonIds = lessons.filter(optional.contains)
        }
        return (plan, applied)
    }

    // MARK: - Lookups

    private func exists(_ unitId: String) -> Bool { lessonIds[unitId] != nil }

    /// A lesson without a level counts as basic.
    private func level(of lessonId: String, in unitId: String) -> Int {
        content.units[unitId]?.levels[lessonId] ?? 1
    }

    /// Every unit `unitId` builds on, directly or through others, earliest first.
    private func needed(for unitId: String) -> [String] {
        var result: [String] = []
        var visited: Set<String> = [unitId]
        func visit(_ id: String) {
            for need in content.units[id]?.needs ?? [] where visited.insert(need).inserted {
                visit(need)
                if exists(need) { result.append(need) }
            }
        }
        visit(unitId)
        return result
    }

    private static func unique(_ ids: [String]) -> [String] {
        var seen: Set<String> = []
        return ids.filter { seen.insert($0).inserted }
    }
}
