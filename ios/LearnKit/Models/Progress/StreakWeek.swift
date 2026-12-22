import Foundation

/// The last 7 days for the streak sheet (docs/19-screens.md, S10), oldest first, ending today.
public struct StreakWeek: Hashable, Sendable {
    public enum Status: Hashable, Sendable {
        case done, frozen, missed
        /// Today, with the goal not met yet.
        case today
    }

    public struct Day: Hashable, Sendable, Identifiable {
        public let day: LocalDay
        public let status: Status
        public var id: LocalDay { day }
    }

    public let days: [Day]

    /// - Parameters:
    ///   - goalDays: Days with enough lessons for the daily goal. They cover days of an earlier
    ///     streak; the days of the running streak come from `streak` itself.
    public init(streak: Streak, goalDays: Set<LocalDay>, today: LocalDay) {
        let done = goalDays.union(Self.runDays(of: streak))
        let frozen = Set(streak.frozenDays)
        days = (0..<7).map { index in
            let day = today.adding(days: index - 6)
            let status: Status = if done.contains(day) {
                .done
            } else if frozen.contains(day) {
                .frozen
            } else {
                day == today ? .today : .missed
            }
            return Day(day: day, status: status)
        }
    }

    /// The days that count in the running streak: back from the last one, skipping frozen days.
    /// At most a week of them, and never further back than the frozen days on record.
    private static func runDays(of streak: Streak) -> Set<LocalDay> {
        guard var day = streak.lastActiveDay else { return [] }
        let frozen = Set(streak.frozenDays)
        var result: Set<LocalDay> = []
        while result.count < min(streak.current, 7) {
            if !frozen.contains(day) { result.insert(day) }
            day = day.adding(days: -1)
        }
        return result
    }
}
