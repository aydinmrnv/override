import Foundation

// The daily goal is counted in lessons (docs/19-screens.md, Part 4 item 8): 1, 2, or 3 lessons
// a day, about 5 minutes each. Replays, reviews, and checkpoints count. The daily puzzle does
// not. `DailyGoal` itself is the onboarding answer (`Onboarding/OnboardingAnswers.swift`);
// this adds the progress math.
extension DailyGoal {
    /// The goal for `lessonsPerDay`, clamped to 1...3.
    public init(lessonsPerDay: Int) {
        let clamped = min(max(lessonsPerDay, DailyGoal.one.rawValue), DailyGoal.three.rawValue)
        self = DailyGoal(rawValue: clamped) ?? .default
    }

    public var lessonsPerDay: Int { lessons }

    /// Progress toward the goal after `lessonsDone` lessons today.
    public func progress(lessonsDone: Int) -> DayProgress {
        DayProgress(done: max(0, lessonsDone), target: lessons)
    }

    /// "Today: 1 of 2 lessons".
    public struct DayProgress: Hashable, Sendable {
        /// Lessons done today. Can pass `target`.
        public let done: Int
        public let target: Int

        public var isMet: Bool { done >= target }

        /// 0 to 1, for the ring.
        public var fraction: Double {
            target > 0 ? min(1, Double(done) / Double(target)) : 1
        }
    }
}
