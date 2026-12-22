import Foundation

/// The learner's daily streak (docs/14-gamification.md, Streaks). A pure value: every call
/// takes the day it happens on, so tests never depend on the clock or the device time zone.
///
/// Rules:
/// - A day counts when the daily goal is met (`recordGoalMet(on:isPaid:)`). The same day never
///   counts twice.
/// - A missed day uses a streak freeze automatically when the learner comes back
///   (`settle(today:)`). Every missed day needs its own freeze; with too few, the streak resets
///   and no freeze is spent.
/// - Free learners earn 1 freeze at the 7 and 30 day milestones. Paid learners are topped up to
///   2 freezes once per calendar month (`grantMonthlyFreezes(on:)`).
/// - A day earlier than the last safe day (flying west across midnight) changes nothing, so
///   travel never breaks or double counts a streak.
public struct Streak: Codable, Hashable, Sendable {
    /// Days that get a celebration (7, 30, 100).
    public static let milestones = [7, 30, 100]
    /// Milestones that give a free learner 1 streak freeze.
    public static let freeFreezeMilestones: Set<Int> = [7, 30]
    /// Freezes a paid learner has after the monthly grant.
    public static let paidMonthlyFreezes = 2
    /// How many frozen days are kept (for the week dots in the streak sheet).
    public static let frozenDaysKept = 14

    public static let empty = Streak()

    /// Days in a row the goal was met, kept alive by freezes.
    public private(set) var current: Int
    /// Best `current` ever.
    public private(set) var longest: Int
    /// The last day the daily goal was met.
    public private(set) var lastActiveDay: LocalDay?
    /// The last day the streak is safe through: the last active day, or a later frozen day.
    public private(set) var safeThrough: LocalDay?
    /// Freezes ready to use.
    public private(set) var freezes: Int
    /// Days a freeze saved, oldest first, at most `frozenDaysKept`.
    public private(set) var frozenDays: [LocalDay]
    /// Month of the last paid monthly grant ("2026-12").
    public private(set) var freezesGrantedMonth: String?

    public init(
        current: Int = 0,
        longest: Int = 0,
        lastActiveDay: LocalDay? = nil,
        safeThrough: LocalDay? = nil,
        freezes: Int = 0,
        frozenDays: [LocalDay] = [],
        freezesGrantedMonth: String? = nil
    ) {
        self.current = max(0, current)
        self.longest = max(self.current, longest)
        self.lastActiveDay = lastActiveDay
        self.safeThrough = safeThrough ?? lastActiveDay
        self.freezes = max(0, freezes)
        self.frozenDays = Array(frozenDays.suffix(Self.frozenDaysKept))
        self.freezesGrantedMonth = freezesGrantedMonth
    }

    /// What `settle(today:)` did.
    public enum Settlement: Hashable, Sendable {
        /// Nothing was missed.
        case unchanged
        /// `count` freezes saved the streak of `streak` days.
        case freezesUsed(count: Int, streak: Int)
        /// The streak of `previous` days reset to 0.
        case lost(previous: Int)
    }

    /// The streak grew by one day.
    public struct Growth: Hashable, Sendable {
        public let from: Int
        public let to: Int
        /// Set when `to` is a milestone (7, 30, 100).
        public let milestone: Int?
        /// A free learner earned a freeze at this milestone.
        public let earnedFreeze: Bool
    }

    /// True when the goal was already met on `day` (or a later day, after travel).
    public func counts(_ day: LocalDay) -> Bool {
        guard let safe = safeThrough, current > 0 else { return false }
        return safe >= day
    }

    /// The streak as it shows on `today`, without changing anything: 0 when a missed day is
    /// not covered by freezes.
    public func length(on today: LocalDay) -> Int {
        var copy = self
        _ = copy.settle(today: today)
        return copy.current
    }

    /// The last day `length(on:)` is above 0 if no goal is met again: the day after the last
    /// safe day, plus one more per freeze. `nil` when there is no streak.
    public var aliveThrough: LocalDay? {
        guard current > 0, let safe = safeThrough else { return nil }
        return safe.adding(days: freezes + 1)
    }

    /// Accounts for every day missed between the last safe day and `today`. Uses one freeze per
    /// missed day if there are enough; otherwise resets the streak and keeps the freezes.
    /// Calling it again on the same day changes nothing.
    public mutating func settle(today: LocalDay) -> Settlement {
        guard current > 0, let safe = safeThrough else { return .unchanged }
        let missed = safe.days(to: today) - 1
        guard missed > 0 else { return .unchanged }
        guard freezes >= missed else {
            let previous = current
            current = 0
            return .lost(previous: previous)
        }
        freezes -= missed
        frozenDays.append(contentsOf: (1...missed).map { safe.adding(days: $0) })
        frozenDays = Array(frozenDays.suffix(Self.frozenDaysKept))
        safeThrough = today.adding(days: -1)
        return .freezesUsed(count: missed, streak: current)
    }

    /// The daily goal was met on `day`. Settles missed days first. Returns `nil` when `day`
    /// already counted.
    ///
    /// - Parameter isPaid: Paid learners get monthly freezes instead of milestone freezes.
    @discardableResult
    public mutating func recordGoalMet(on day: LocalDay, isPaid: Bool) -> Growth? {
        _ = settle(today: day)
        guard !counts(day) else { return nil }
        let from = current
        current += 1
        longest = max(longest, current)
        lastActiveDay = day
        safeThrough = day
        let milestone = Self.milestones.contains(current) ? current : nil
        let earnedFreeze = !isPaid && Self.freeFreezeMilestones.contains(current)
        if earnedFreeze { freezes += 1 }
        return Growth(from: from, to: current, milestone: milestone, earnedFreeze: earnedFreeze)
    }

    /// Paid: tops freezes up to `paidMonthlyFreezes` once per calendar month of `day`. Freezes
    /// do not stack past that. Returns true when freezes were added.
    @discardableResult
    public mutating func grantMonthlyFreezes(on day: LocalDay) -> Bool {
        guard freezesGrantedMonth != day.monthKey else { return false }
        freezesGrantedMonth = day.monthKey
        guard freezes < Self.paidMonthlyFreezes else { return false }
        freezes = Self.paidMonthlyFreezes
        return true
    }

    /// The next milestone above `current`, or `nil` past the last one.
    public var nextMilestone: Int? {
        Self.milestones.first { $0 > current }
    }
}
