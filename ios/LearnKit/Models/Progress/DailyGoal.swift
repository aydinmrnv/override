import Foundation

/// The daily goal, counted in lessons (docs/19-screens.md, Part 4 item 8): 1, 2, or 3 lessons a
/// day, about 5 minutes each. Replays, reviews, and checkpoints count. The daily puzzle does not.
public struct DailyGoal: Codable, Hashable, Sendable {
    /// The choices in onboarding and Settings.
    public static let options = [1, 2, 3]
    /// Default selected in onboarding (S6).
    public static let `default` = DailyGoal(lessonsPerDay: 1)
    /// Minutes shown next to each option ("about 5 min" per lesson).
    public static let minutesPerLesson = 5

    /// Lessons a day, clamped to the options.
    public let lessonsPerDay: Int

    public init(lessonsPerDay: Int) {
        self.lessonsPerDay = min(max(lessonsPerDay, Self.options[0]), Self.options[Self.options.count - 1])
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(lessonsPerDay: try container.decode(Int.self, forKey: .lessonsPerDay))
    }

    /// About how many minutes the goal takes.
    public var minutes: Int { lessonsPerDay * Self.minutesPerLesson }

    /// Progress toward the goal after `lessonsDone` lessons today.
    public func progress(lessonsDone: Int) -> DayProgress {
        DayProgress(done: max(0, lessonsDone), target: lessonsPerDay)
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
