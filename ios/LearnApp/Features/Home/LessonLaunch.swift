import Foundation

/// A lesson to open in the runner, and how (docs/19-screens.md, S9 and S10).
struct LessonLaunch: Identifiable, Hashable {
    let lessonId: String
    let mode: LessonSession.Mode

    var id: String { "\(lessonId)-\(mode)" }
}

/// What tapping Start or Replay on the path does. Pure, so the hearts rules are testable.
enum LessonLaunchRule {
    enum Outcome: Hashable {
        /// Open the runner.
        case open(LessonLaunch)
        /// A free learner with 0 hearts tapped Start: show `OutOfHeartsSheet` instead.
        case outOfHearts
    }

    /// Start opens the lesson unless a free learner is out of hearts. Replay and review never
    /// need hearts, and a lesson can only be replayed once it is complete.
    static func outcome(
        lessonId: String,
        mode: LessonSession.Mode,
        isOutOfHearts: Bool,
        completedLessonIds: Set<String>
    ) -> Outcome? {
        switch mode {
        case .lesson:
            return isOutOfHearts ? .outOfHearts : .open(LessonLaunch(lessonId: lessonId, mode: .lesson))
        case .replay, .review:
            guard completedLessonIds.contains(lessonId) else { return nil }
            return .open(LessonLaunch(lessonId: lessonId, mode: mode))
        }
    }

    /// "Practice without hearts": the most recent completed lesson in review mode, or `nil`
    /// when nothing is complete yet (the option is then hidden).
    static func practice(mostRecentCompletedLessonId: String?) -> LessonLaunch? {
        mostRecentCompletedLessonId.map { LessonLaunch(lessonId: $0, mode: .review) }
    }
}
