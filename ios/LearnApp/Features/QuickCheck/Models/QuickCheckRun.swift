import Foundation
import Models

/// One quick check attempt (docs/19-screens.md, S54 and S55): the unit and the items drawn for it.
struct QuickCheckRun: Identifiable {
    let id = UUID()
    let unit: Models.Unit
    /// The unit's number on the path ("Unit {n}").
    let unitNumber: Int
    /// The drawn items, in the order they are asked.
    let exercises: [Exercise]

    /// Draws a fresh set of items for `unit`. Nil when its checkpoint has too few items.
    init?(unit: Models.Unit, unitNumber: Int, library: ContentLibrary) {
        guard let exercises = QuickCheck.draw(for: unit, in: library) else { return nil }
        self.init(unit: unit, unitNumber: unitNumber, exercises: exercises)
    }

    init(unit: Models.Unit, unitNumber: Int, exercises: [Exercise]) {
        self.unit = unit
        self.unitNumber = unitNumber
        self.exercises = exercises
    }

    /// A runner session in `.quickCheck` mode: no hearts, no XP.
    func makeSession() -> LessonSession {
        let lesson = Lesson(
            id: "\(unit.id)-quickcheck",
            unitId: unit.id,
            title: unit.title,
            step: .checkpoint,
            estimatedMinutes: QuickCheckCopy.estimatedMinutes,
            exercises: exercises.map { .staticExercise(id: $0.id) }
        )
        return LessonSession(lesson: lesson, exercises: exercises, mode: .quickCheck)
    }

    /// Scores a finished session.
    func outcome(of session: LessonSession) -> QuickCheckOutcome {
        QuickCheckOutcome(unitId: unit.id, answers: session.gradedAnswers)
    }
}

/// Shared quick check copy helpers.
enum QuickCheckCopy {
    /// "About 2 min" on the intro (S54).
    static let estimatedMinutes = 2

    /// A concept id as shown to the learner: `order-of-execution` reads "order of execution".
    static func conceptName(_ id: String) -> String {
        id.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
    }

    /// Concept ids joined for display: "variables, types, reassignment".
    static func conceptList(_ ids: [String]) -> String {
        ids.map(conceptName).joined(separator: ", ")
    }
}
