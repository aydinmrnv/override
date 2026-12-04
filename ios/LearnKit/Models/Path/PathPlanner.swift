import Foundation

/// Decides each learner's path from the unit graph (docs/04-curriculum.md, "Learner profiles and start
/// points"; docs/19-screens.md, S3, S8, S54, S56). Pure: no storage, no clock, no randomness.
///
/// A nil profile is treated as Starter (S3, "No learner profile yet").
public struct PathPlanner: Sendable {
    /// Units in path order.
    public let units: [Unit]

    /// Wrong graded answers in one lesson that count as struggling (S56).
    public static let strugglingThreshold = 3

    public init(units: [Unit]) {
        self.units = units
    }

    /// The path from a content library. Path order is unit id order (`u01` to `u12`).
    public init(library: ContentLibrary) {
        self.init(units: library.units.values.sorted { $0.id < $1.id })
    }

    // MARK: - Start point

    /// The first unit on the path whose `skippableBy` does not list the profile. Nil only when every
    /// unit lists it (a content error the pipeline rejects) or the path is empty.
    public func startUnit(for profile: LearnerProfile?) -> Unit? {
        guard let index = startIndex(for: profile) else { return nil }
        return units[index]
    }

    /// The units before the start unit that can still be skipped by a quick check: not completed and
    /// not skipped. Empty for Starters.
    public func quickCheckOffers(for profile: LearnerProfile?, progress: PathProgress) -> [Unit] {
        unitsBeforeStart(for: profile).filter { !progress.isDone($0.id) }
    }

    /// Whether `unitId` is offered as a quick check (S8 "Quick check" button on its header).
    public func offersQuickCheck(_ unitId: String, for profile: LearnerProfile?, progress: PathProgress) -> Bool {
        quickCheckOffers(for: profile, progress: progress).contains { $0.id == unitId }
    }

    /// Whether the start point card can show (S8): there are units before the start point and not all of
    /// them are completed or skipped. The app also hides it once dismissed.
    public func showsStartPointCard(for profile: LearnerProfile?, progress: PathProgress) -> Bool {
        !quickCheckOffers(for: profile, progress: progress).isEmpty
    }

    /// Whether `unitId` comes before the learner's start unit.
    public func isBeforeStart(_ unitId: String, for profile: LearnerProfile?) -> Bool {
        unitsBeforeStart(for: profile).contains { $0.id == unitId }
    }

    // MARK: - Current unit and lesson

    /// The unit the learner is working on: the first unit at or after the start unit that is neither
    /// completed nor skipped. Skipping or completing a unit moves this to the next one. Nil when every
    /// unit from the start point on is done.
    public func currentUnit(for profile: LearnerProfile?, progress: PathProgress) -> Unit? {
        guard let start = startIndex(for: profile) else { return nil }
        return units[start...].first { !progress.isDone($0.id) }
    }

    /// The current node (S8): the first lesson, in path order at or after the start unit, that is not
    /// completed and whose unit is not completed or skipped. A unit's lessons come first, then its
    /// checkpoint. Nil when there is none.
    public func currentLessonId(for profile: LearnerProfile?, progress: PathProgress) -> String? {
        guard let start = startIndex(for: profile) else { return nil }
        for unit in units[start...] where !progress.isDone(unit.id) {
            let nodes = unit.lessonIds + [unit.checkpointLessonId].compactMap { $0 }
            if let lesson = nodes.first(where: { !progress.completedLessonIds.contains($0) }) {
                return lesson
            }
        }
        return nil
    }

    /// Whether a unit is open to play (S8). Units before the start point and the start unit are always
    /// open. A later unit opens when the unit before it is completed or skipped. A unit with any
    /// progress (a status or a completed lesson) is never locked, even if the start point moved (S57).
    public func isUnlocked(_ unitId: String, for profile: LearnerProfile?, progress: PathProgress) -> Bool {
        guard let index = units.firstIndex(where: { $0.id == unitId }) else { return false }
        if hasAnyProgress(units[index], progress: progress) { return true }
        guard let start = startIndex(for: profile) else { return true }
        if index <= start { return true }
        return progress.isDone(units[index - 1].id)
    }

    // MARK: - Struggling

    /// True when a lesson ended with enough wrong graded answers to count as struggling (S56).
    public static func isStruggling(wrongAnswers: Int) -> Bool {
        wrongAnswers >= strugglingThreshold
    }

    /// The prerequisite to suggest after a lesson in `unitId` ended with `wrongAnswers` wrong graded
    /// answers (S56): the first of the unit's prerequisites, in listed order, that the learner has not
    /// played through (not every one of its lessons completed). Reads lesson progress, not unit status,
    /// so a skipped unit with unplayed lessons is suggested. Nil when not struggling, when a suggestion
    /// for this unit was already shown, or when every prerequisite was played through.
    public func prerequisiteSuggestion(
        afterStrugglingIn unitId: String,
        wrongAnswers: Int,
        progress: PathProgress,
        alreadySuggestedFor: Set<String> = []
    ) -> PrerequisiteSuggestion? {
        guard Self.isStruggling(wrongAnswers: wrongAnswers),
              !alreadySuggestedFor.contains(unitId),
              let unit = unit(unitId) else { return nil }
        for prerequisiteId in unit.prerequisites {
            guard let prerequisite = self.unit(prerequisiteId) else { continue }
            if !isPlayedThrough(prerequisite, progress: progress) {
                return PrerequisiteSuggestion(
                    unitId: unitId,
                    suggestedUnit: prerequisite,
                    suggestedUnitWasSkipped: progress.unitStatus[prerequisite.id] == .skipped
                )
            }
        }
        return nil
    }

    /// Every one of the unit's lessons (not its checkpoint or boss level) completed at least once.
    public func isPlayedThrough(_ unit: Unit, progress: PathProgress) -> Bool {
        unit.lessonIds.allSatisfy(progress.completedLessonIds.contains)
    }

    // MARK: - Lookup

    public func unit(_ id: String) -> Unit? {
        units.first { $0.id == id }
    }

    /// The unit's 1-based number on the path ("Unit {n}"), or nil when it isn't on the path.
    public func number(of unitId: String) -> Int? {
        units.firstIndex { $0.id == unitId }.map { $0 + 1 }
    }

    // MARK: - Private

    private func startIndex(for profile: LearnerProfile?) -> Int? {
        let profile = LearnerProfile.resolved(profile)
        return units.firstIndex { !$0.skippableBy.contains(profile) }
    }

    private func unitsBeforeStart(for profile: LearnerProfile?) -> ArraySlice<Unit> {
        units[..<(startIndex(for: profile) ?? units.endIndex)]
    }

    private func hasAnyProgress(_ unit: Unit, progress: PathProgress) -> Bool {
        if progress.isDone(unit.id) { return true }
        let nodes = unit.lessonIds + [unit.checkpointLessonId, unit.bossLessonId].compactMap { $0 }
        return nodes.contains(where: progress.completedLessonIds.contains)
    }
}

/// A prerequisite to suggest on the path after a learner struggled (S56).
public struct PrerequisiteSuggestion: Hashable, Sendable {
    /// The unit the learner struggled in.
    public let unitId: String
    /// The unit to suggest.
    public let suggestedUnit: Unit
    /// The suggested unit was skipped, so the card adds the "You skipped it" line.
    public let suggestedUnitWasSkipped: Bool
}
