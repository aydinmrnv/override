import Foundation
import Models

/// The learning path as data (docs/19-screens.md, S8): units in order, each with its lesson
/// nodes, then its checkpoint and boss nodes. Pure, so node states are testable.
///
/// Rules:
/// - Lessons unlock one at a time in path order. The first playable lesson that is not
///   complete is current; playable lessons after it are locked; completed lessons stay
///   complete wherever they are (test out can complete later ones).
/// - A lesson that is not in the bundled packs yet, or has nothing this build can play, is
///   "coming soon" and never blocks the lessons after it.
/// - A unit's checkpoint comes after its lessons in the same order: once the unit's playable
///   lessons are done it is current, and the next unit waits for it. A locked checkpoint can
///   still be opened to test out (docs/19-screens.md, S30). A checkpoint without content is
///   coming soon and never blocks.
/// - A boss level is optional and never gates progress (S32, docs/19-screens.md Part 4,
///   items 2 and 23). It is available once the unit's checkpoint is passed (or, for a unit
///   whose checkpoint has no content yet, once its playable lessons are done), locked before
///   that, and coming soon without content. It is never the current node.
/// - Early access (docs/19-screens.md S8 states): a unit whose `freeFrom` is still ahead is
///   playable as normal for paid learners (tagged "Early access"). For free learners every
///   node is locked, nothing in it is ever current or a test out, and it never blocks the
///   units after it; tapping one opens the paywall (trigger `early_access`).
nonisolated struct PathModel: Hashable {
    nonisolated struct UnitSection: Hashable, Identifiable {
        let id: String
        /// 1-based position on the path.
        let number: Int
        let title: String
        /// Completed lessons of this unit.
        let completed: Int
        /// Lessons in this unit, coming soon ones included.
        let total: Int
        let nodes: [Node]
        /// Set while the unit is early access.
        var earlyAccess: EarlyAccess?
        /// The published guides the unit is built on, for the header's Guides button.
        var guides: [BasedOn] = []
    }

    nonisolated enum EarlyAccess: Hashable {
        /// Paid: playable now, tagged "Early access".
        case open
        /// Free: locked until this local day (`YYYY-MM-DD`).
        case lockedUntil(String)
    }

    nonisolated struct Node: Hashable, Identifiable {
        nonisolated enum Kind: Hashable {
            /// 1-based lesson number within its unit.
            case lesson(number: Int)
            case checkpoint
            case boss
        }

        nonisolated enum State: Hashable {
            /// `available`: open but not next on the path (a boss level).
            case locked, current, available, complete, comingSoon
        }

        let id: String
        let kind: Kind
        let title: String
        let state: State
        /// Lessons in the node's unit, for "Lesson 2 of 6".
        let lessonsInUnit: Int
        let estimatedMinutes: Int?
        /// Graded questions, for "13 questions from the whole unit" and a boss level's steps.
        /// 0 for lessons.
        var questionCount = 0
        /// In an early access unit the learner can't play yet (free): tapping opens the paywall.
        var isEarlyAccessLocked = false

        /// Whether tapping opens a lesson (Start or Replay), or a locked checkpoint (test out).
        var isPlayable: Bool {
            guard !isEarlyAccessLocked else { return false }
            return state == .current || state == .available || state == .complete
                || (kind == .checkpoint && state == .locked)
        }
    }

    let units: [UnitSection]
    /// The lesson or checkpoint to scroll to and start next, or `nil` when everything playable is done.
    let currentLessonId: String?

    /// Whether the current node is one of the first two of the path, so it is on screen (or
    /// close to it) without scrolling.
    var isCurrentNearTop: Bool {
        units.first?.nodes.prefix(2).contains { $0.id == currentLessonId } ?? false
    }

    /// True when every playable lesson is complete.
    var isEverythingComplete: Bool {
        currentLessonId == nil && units.contains { $0.nodes.contains { $0.state == .complete } }
    }

    /// - Parameters:
    ///   - units: Every unit, in any order. Sorted by id (`s01`, `s02`, ...).
    ///   - lessons: Lessons that exist in content, by id.
    ///   - isPlayable: Whether this build can play a lesson (it has playable steps).
    ///   - completedLessonIds: Lessons the learner finished at least once.
    ///   - questionCount: Graded questions this build can play in a lesson (checkpoint
    ///     questions, boss level steps).
    ///   - isPaid: Paid learners play early access units now.
    ///   - today: The learner's local day (`YYYY-MM-DD`), for early access. Nil: no unit is early.
    init(
        units: [Models.Unit],
        lessons: [String: Lesson],
        isPlayable: (Lesson) -> Bool,
        completedLessonIds: Set<String>,
        questionCount: (Lesson) -> Int = { _ in 0 },
        isPaid: Bool = false,
        today: String? = nil
    ) {
        var currentId: String?
        var sections: [UnitSection] = []
        for (index, unit) in units.sorted(by: { $0.id < $1.id }).enumerated() {
            let isEarly = today.map { unit.isEarlyAccess(today: $0) } ?? false
            if isEarly, !isPaid {
                sections.append(Self.lockedEarlySection(unit, number: index + 1, lessons: lessons,
                                                        completedLessonIds: completedLessonIds))
                continue
            }
            var nodes: [Node] = []
            for (lessonIndex, lessonId) in unit.lessonIds.enumerated() {
                let lesson = lessons[lessonId]
                let playable = lesson.map(isPlayable) ?? false
                let state: Node.State
                if !playable {
                    state = .comingSoon
                } else if completedLessonIds.contains(lessonId) {
                    state = .complete
                } else if currentId == nil {
                    state = .current
                    currentId = lessonId
                } else {
                    state = .locked
                }
                nodes.append(Node(
                    id: lessonId,
                    kind: .lesson(number: lessonIndex + 1),
                    title: lesson?.title ?? "",
                    state: state,
                    lessonsInUnit: unit.lessonIds.count,
                    estimatedMinutes: lesson?.estimatedMinutes
                ))
            }
            if let checkpointId = unit.checkpointLessonId {
                let checkpoint = lessons[checkpointId]
                let state: Node.State
                if !(checkpoint.map(isPlayable) ?? false) {
                    state = .comingSoon
                } else if completedLessonIds.contains(checkpointId) {
                    state = .complete
                } else if currentId == nil {
                    state = .current
                    currentId = checkpointId
                } else {
                    state = .locked
                }
                nodes.append(Node(
                    id: checkpointId,
                    kind: .checkpoint,
                    title: checkpoint?.title ?? "",
                    state: state,
                    lessonsInUnit: unit.lessonIds.count,
                    estimatedMinutes: checkpoint?.estimatedMinutes,
                    questionCount: checkpoint.map(questionCount) ?? 0
                ))
            }
            if let bossId = unit.bossLessonId {
                let boss = lessons[bossId]
                // Lessons and checkpoint done (coming soon ones don't count).
                let unitDone = nodes.allSatisfy { $0.state == .complete || $0.state == .comingSoon }
                let state: Node.State = if !(boss.map(isPlayable) ?? false) {
                    .comingSoon
                } else if completedLessonIds.contains(bossId) {
                    .complete
                } else if unitDone {
                    .available
                } else {
                    .locked
                }
                nodes.append(Node(
                    id: bossId,
                    kind: .boss,
                    title: boss?.title ?? "",
                    state: state,
                    lessonsInUnit: unit.lessonIds.count,
                    estimatedMinutes: boss?.estimatedMinutes,
                    questionCount: boss.map(questionCount) ?? 0
                ))
            }
            sections.append(UnitSection(
                id: unit.id,
                number: index + 1,
                title: unit.title,
                completed: unit.lessonIds.filter(completedLessonIds.contains).count,
                total: unit.lessonIds.count,
                nodes: nodes,
                earlyAccess: isEarly ? .open : nil,
                guides: unit.basedOn
            ))
        }
        self.units = sections
        self.currentLessonId = currentId
    }

    /// A free learner's early access unit: every node locked, none current.
    private static func lockedEarlySection(
        _ unit: Models.Unit,
        number: Int,
        lessons: [String: Lesson],
        completedLessonIds: Set<String>
    ) -> UnitSection {
        var nodes: [Node] = []
        for (lessonIndex, lessonId) in unit.lessonIds.enumerated() {
            nodes.append(Node(
                id: lessonId,
                kind: .lesson(number: lessonIndex + 1),
                title: lessons[lessonId]?.title ?? "",
                state: .locked,
                lessonsInUnit: unit.lessonIds.count,
                estimatedMinutes: lessons[lessonId]?.estimatedMinutes,
                isEarlyAccessLocked: true
            ))
        }
        for (id, kind) in [(unit.checkpointLessonId, Node.Kind.checkpoint), (unit.bossLessonId, .boss)] {
            guard let id else { continue }
            nodes.append(Node(
                id: id,
                kind: kind,
                title: lessons[id]?.title ?? "",
                state: .locked,
                lessonsInUnit: unit.lessonIds.count,
                estimatedMinutes: lessons[id]?.estimatedMinutes,
                isEarlyAccessLocked: true
            ))
        }
        return UnitSection(
            id: unit.id,
            number: number,
            title: unit.title,
            completed: unit.lessonIds.filter(completedLessonIds.contains).count,
            total: unit.lessonIds.count,
            nodes: nodes,
            earlyAccess: .lockedUntil(unit.freeFrom ?? ""),
            guides: unit.basedOn
        )
    }
}

extension PathModel {
    /// The path for the bundled content and the learner's progress.
    nonisolated init(
        library: ContentLibrary,
        completedLessonIds: Set<String>,
        isPaid: Bool = false,
        today: String? = nil
    ) {
        self.init(
            units: Array(library.units.values),
            lessons: library.lessons,
            isPlayable: { !library.playableItems(in: $0).isEmpty },
            completedLessonIds: completedLessonIds,
            questionCount: { library.playableExercises(in: $0).count },
            isPaid: isPaid,
            today: today
        )
    }

    /// How a checkpoint node opens (S30). A locked checkpoint is a test out: a pass marks every
    /// lesson and earlier checkpoint up to it complete (coming soon ones too, so they show as
    /// done once they ship). Boss levels are never marked. `nil` for other nodes.
    nonisolated func checkpointLaunch(for node: Node) -> CheckpointLaunch? {
        guard node.kind == .checkpoint, node.isPlayable,
              let section = units.first(where: { $0.nodes.contains { $0.id == node.id } }) else { return nil }
        let isTestOut = node.state == .locked
        var marked: [String] = []
        var firstUnit = section.number
        if isTestOut {
            for unit in units where unit.number <= section.number {
                let ids = unit.nodes
                    .filter { $0.kind != .boss && $0.state != .complete && $0.id != node.id }
                    .map(\.id)
                if !ids.isEmpty, marked.isEmpty { firstUnit = unit.number }
                marked += ids
            }
        }
        return CheckpointLaunch(
            unitId: section.id,
            unitNumber: section.number,
            isTestOut: isTestOut,
            testOutLessonIds: marked,
            firstTestOutUnit: firstUnit,
            isRetake: node.state == .complete
        )
    }
}
