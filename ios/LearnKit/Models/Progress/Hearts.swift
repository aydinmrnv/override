import Foundation

/// A free learner's hearts (docs/14-gamification.md, Hearts): 5 at most, 1 lost per wrong
/// answer, 1 back every 4 hours.
///
/// A pure value. Every time-based read takes `now`, so callers inject the clock and tests
/// never wait. Paid learners have unlimited hearts and skip this type (see `HeartsStore`).
///
/// Refill rule: the timer starts when the first heart is lost from a full set. Each full
/// interval since then gives one heart back and moves the timer forward by one interval, so
/// partial progress toward the next heart is kept. When the count is back at the maximum the
/// timer stops. If the device clock moves back before the timer start, the timer restarts at
/// the new time (the learner never waits more than one interval for the next heart).
public struct Hearts: Codable, Hashable, Sendable {
    /// Hearts in a full set.
    public static let maximum = 5
    /// Time for one heart to come back: 4 hours.
    public static let refillInterval: TimeInterval = 4 * 60 * 60

    /// A full set with no timer running.
    public static let full = Hearts(count: maximum, refillStartedAt: nil)

    /// Hearts as last stored. Read `refilled(at:)` or `count(at:)` for the value right now.
    public private(set) var count: Int
    /// When the timer for the next heart started, or `nil` when the set is full.
    public private(set) var refillStartedAt: Date?

    /// Clamps `count` to `0...maximum`. A full set drops the timer.
    public init(count: Int, refillStartedAt: Date?) {
        let clamped = min(max(count, 0), Self.maximum)
        self.count = clamped
        self.refillStartedAt = clamped == Self.maximum ? nil : refillStartedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            count: try container.decode(Int.self, forKey: .count),
            refillStartedAt: try container.decodeIfPresent(Date.self, forKey: .refillStartedAt)
        )
    }

    public var isFull: Bool { count == Self.maximum }

    /// The state at `now`, with every heart earned since the timer started added back.
    public func refilled(at now: Date) -> Hearts {
        guard !isFull else { return .full }
        // Clock moved back before the timer start, or a hand-built value without a timer:
        // restart the timer now.
        guard let start = refillStartedAt, start <= now else {
            return Hearts(count: count, refillStartedAt: now)
        }
        let earned = Int(now.timeIntervalSince(start) / Self.refillInterval)
        guard earned > 0 else { return self }
        return Hearts(
            count: count + earned,
            refillStartedAt: start.addingTimeInterval(Double(earned) * Self.refillInterval)
        )
    }

    /// Hearts available at `now`.
    public func count(at now: Date) -> Int {
        refilled(at: now).count
    }

    /// When the next heart comes back, or `nil` when the set is full at `now`.
    public func nextRefill(at now: Date) -> Date? {
        refilled(at: now).refillStartedAt.map { $0.addingTimeInterval(Self.refillInterval) }
    }

    /// Seconds until the next heart, or `nil` when the set is full at `now`.
    public func timeUntilNextRefill(at now: Date) -> TimeInterval? {
        nextRefill(at: now).map { max(0, $0.timeIntervalSince(now)) }
    }

    /// Applies the refill up to `now`, then removes one heart. At 0 it only applies the refill.
    /// Losing the first heart of a full set starts the timer at `now`.
    public mutating func loseOne(at now: Date) {
        let current = refilled(at: now)
        guard current.count > 0 else {
            self = current
            return
        }
        self = Hearts(
            count: current.count - 1,
            refillStartedAt: current.isFull ? now : current.refillStartedAt
        )
    }
}
