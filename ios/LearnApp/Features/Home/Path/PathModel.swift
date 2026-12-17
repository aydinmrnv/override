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
/// - Checkpoint and boss nodes are "coming soon" until their screens exist (#65, #89).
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
    }

    nonisolated struct Node: Hashable, Identifiable {
        nonisolated enum Kind: Hashable {
            /// 1-based lesson number within its unit.
            case lesson(number: Int)
            case checkpoint
            case boss
        }

        nonisolated enum State: Hashable {
            case locked, current, complete, comingSoon
        }

        let id: String
        let kind: Kind
        let title: String
        let state: State
        /// Lessons in the node's unit, for "Lesson 2 of 6".
        let lessonsInUnit: Int
        let estimatedMinutes: Int?

        /// Whether tapping opens a lesson (Start or Replay).
        var isPlayable: Bool { state == .current || state == .complete }
    }

    let units: [UnitSection]
    /// The lesson to scroll to and start next, or `nil` when everything playable is done.
    let currentLessonId: String?

    /// True when every playable lesson is complete.
    var isEverythingComplete: Bool {
        currentLessonId == nil && units.contains { $0.nodes.contains { $0.state == .complete } }
    }

    /// - Parameters:
    ///   - units: Every unit, in any order. Sorted by id (`u01`, `u02`, ...).
    ///   - lessons: Lessons that exist in content, by id.
    ///   - isPlayable: Whether this build can play a lesson (it has playable steps).
    ///   - completedLessonIds: Lessons the learner finished at least once.
    init(
        units: [Models.Unit],
        lessons: [String: Lesson],
        isPlayable: (Lesson) -> Bool,
        completedLessonIds: Set<String>
    ) {
        var currentId: String?
        var sections: [UnitSection] = []
        for (index, unit) in units.sorted(by: { $0.id < $1.id }).enumerated() {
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
                nodes.append(Node(id: checkpointId, kind: .checkpoint, title: "", state: .comingSoon,
                                  lessonsInUnit: unit.lessonIds.count, estimatedMinutes: nil))
            }
            if let bossId = unit.bossLessonId {
                nodes.append(Node(id: bossId, kind: .boss, title: "", state: .comingSoon,
                                  lessonsInUnit: unit.lessonIds.count, estimatedMinutes: nil))
            }
            sections.append(UnitSection(
                id: unit.id,
                number: index + 1,
                title: unit.title,
                completed: unit.lessonIds.filter(completedLessonIds.contains).count,
                total: unit.lessonIds.count,
                nodes: nodes
            ))
        }
        self.units = sections
        self.currentLessonId = currentId
    }
}

extension PathModel {
    /// The path for the bundled content and the learner's progress.
    nonisolated init(library: ContentLibrary, completedLessonIds: Set<String>) {
        self.init(
            units: Array(library.units.values),
            lessons: library.lessons,
            isPlayable: { !library.playableItems(in: $0).isEmpty },
            completedLessonIds: completedLessonIds
        )
    }
}
