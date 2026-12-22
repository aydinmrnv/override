import Foundation
import Models

/// The numbers on the "Your plan" page (docs/19-screens.md, S3b).
nonisolated struct PlanSummary: Hashable {
    nonisolated struct PlannedUnit: Hashable, Identifiable {
        let id: String
        /// 1-based place in the plan.
        let number: Int
        let title: String
        let lessons: Int
        let optionalLessons: Int
    }

    let units: [PlannedUnit]
    let requiredLessons: Int
    let optionalLessons: Int
    /// Days to finish the required lessons at the daily goal.
    let days: Int

    init(plan: LearningPlan, units: [String: Models.Unit], lessonsPerDay: Int) {
        let known = plan.units.compactMap { planned in
            units[planned.unitId].map { (unit: $0, optional: planned.optionalLessonIds.count) }
        }
        self.units = known.enumerated().map { index, item in
            PlannedUnit(id: item.unit.id, number: index + 1, title: item.unit.title,
                        lessons: item.unit.lessonIds.count, optionalLessons: item.optional)
        }
        let optional = known.reduce(0) { $0 + $1.optional }
        optionalLessons = optional
        requiredLessons = known.reduce(0) { $0 + $1.unit.lessonIds.count } - optional
        days = (requiredLessons + max(1, lessonsPerDay) - 1) / max(1, lessonsPerDay)
    }
}
