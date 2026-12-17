import Foundation

/// How many hearts a learner can spend right now.
public enum HeartCount: Equatable, Sendable {
    /// Paid learners never run out (docs/08-monetization.md).
    case unlimited
    case limited(Int)
}

/// Hearts for free learners: 5 at most, one refills every 4 hours
/// (docs/08-monetization.md). Paid learners have unlimited hearts and never lose one.
///
/// Stored as a count plus the moment the current refill timer started, so the
/// value can be computed for any time without a background job.
public struct Hearts: Equatable, Sendable, Codable {
    public static let maximum = 5
    public static let refillInterval: TimeInterval = 4 * 60 * 60

    public private(set) var stored: Int
    /// When the running refill timer started. Nil while hearts are full.
    public private(set) var refillStartedAt: Date?

    public init(stored: Int = Hearts.maximum, refillStartedAt: Date? = nil) {
        self.stored = min(max(stored, 0), Hearts.maximum)
        self.refillStartedAt = self.stored < Hearts.maximum ? refillStartedAt : nil
    }

    /// Hearts available at `now`, after any refills that happened since the last change.
    public func available(at now: Date, isPaid: Bool) -> HeartCount {
        isPaid ? .unlimited : .limited(settled(at: now).stored)
    }

    /// When the next heart comes back. Nil for paid learners and when hearts are full.
    public func nextRefill(at now: Date, isPaid: Bool) -> Date? {
        guard !isPaid else { return nil }
        return settled(at: now).refillStartedAt.map { $0.addingTimeInterval(Hearts.refillInterval) }
    }

    /// Spends one heart for a wrong answer. Does nothing for paid learners or at 0.
    public mutating func loseOne(at now: Date, isPaid: Bool) {
        guard !isPaid else { return }
        var next = settled(at: now)
        guard next.stored > 0 else { return }
        next.stored -= 1
        if next.refillStartedAt == nil { next.refillStartedAt = now }
        self = next
    }

    /// The same hearts with every refill up to `now` applied.
    func settled(at now: Date) -> Hearts {
        guard stored < Hearts.maximum, let start = refillStartedAt, now > start else { return self }
        let refills = Int(now.timeIntervalSince(start) / Hearts.refillInterval)
        let count = min(Hearts.maximum, stored + refills)
        guard count < Hearts.maximum else { return Hearts(stored: Hearts.maximum) }
        return Hearts(
            stored: count,
            refillStartedAt: start.addingTimeInterval(Double(refills) * Hearts.refillInterval)
        )
    }
}
