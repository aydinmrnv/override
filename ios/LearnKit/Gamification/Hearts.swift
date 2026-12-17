import Foundation

/// Hearts for free learners (see docs/14-gamification.md and docs/08-monetization.md).
///
/// Free learners have 5 hearts, lose 1 per wrong fixed-key (tier A) answer, and get
/// 1 back every 4 hours. Paid learners have unlimited hearts. This type is pure: the
/// clock is always passed in, so refill math is testable and never reads `Date()`.
///
/// Storage: `count` plus `refillStartedAt`, the moment the current refill period began.
/// `refillStartedAt` is nil whenever the learner is full.
public struct Hearts: Codable, Equatable, Sendable {
    public static let maximum = 5
    public static let refillInterval: TimeInterval = 4 * 60 * 60

    /// Hearts as last stored. Read `refilled(at:)` for the value at a given moment.
    public private(set) var count: Int
    /// Start of the running refill period, or nil when full.
    public private(set) var refillStartedAt: Date?

    /// A full set of hearts.
    public static let full = Hearts(count: maximum, refillStartedAt: nil)

    public init(count: Int, refillStartedAt: Date?) {
        let clamped = min(max(count, 0), Self.maximum)
        self.count = clamped
        self.refillStartedAt = clamped == Self.maximum ? nil : refillStartedAt
    }

    public var isFull: Bool { count == Self.maximum }
    public var isEmpty: Bool { count == 0 }

    /// The hearts at `now`, with every refill that has come due applied.
    ///
    /// Clock changes: if `now` is earlier than the stored refill start (the device clock
    /// was set back), the refill period restarts at `now`. The learner keeps their hearts
    /// and gets no free refills, and the timer can never be stuck far in the future.
    public func refilled(at now: Date) -> Hearts {
        guard !isFull else { return .full }
        guard let start = refillStartedAt else {
            // Not full but no timer (should not happen once stored): start one now.
            return Hearts(count: count, refillStartedAt: now)
        }
        let elapsed = now.timeIntervalSince(start)
        guard elapsed >= 0 else { return Hearts(count: count, refillStartedAt: now) }

        let due = Int((elapsed / Self.refillInterval).rounded(.down))
        guard due > 0 else { return self }
        let newCount = min(count + due, Self.maximum)
        guard newCount < Self.maximum else { return .full }
        let nextStart = start.addingTimeInterval(Double(due) * Self.refillInterval)
        return Hearts(count: newCount, refillStartedAt: nextStart)
    }

    /// When the next heart arrives, or nil when full.
    public func nextRefill(at now: Date) -> Date? {
        let current = refilled(at: now)
        return current.refillStartedAt?.addingTimeInterval(Self.refillInterval)
    }

    /// When all hearts are back, or nil when full.
    public func fullAt(at now: Date) -> Date? {
        let current = refilled(at: now)
        guard let start = current.refillStartedAt else { return nil }
        let missing = Self.maximum - current.count
        return start.addingTimeInterval(Double(missing) * Self.refillInterval)
    }

    /// The hearts after losing one at `now`. Losing a heart while full starts the refill
    /// timer; losing one while a timer runs keeps that timer. At 0 nothing changes.
    public func losingOne(at now: Date) -> Hearts {
        let current = refilled(at: now)
        guard current.count > 0 else { return current }
        return Hearts(count: current.count - 1, refillStartedAt: current.refillStartedAt ?? now)
    }
}

/// Whether the learner has hearts at all. Paid learners are unlimited; the real
/// entitlement arrives with RevenueCat in M6, so callers pass a plain flag for now.
public enum HeartPlan: Sendable, Equatable {
    case free
    case unlimited

    public init(hasUnlimitedHearts: Bool) {
        self = hasUnlimitedHearts ? .unlimited : .free
    }
}

/// How a lesson is being played, which decides whether wrong answers cost hearts.
public enum LessonMode: Sendable, Equatable {
    /// A new lesson on the path.
    case standard
    /// Replay of a completed lesson. Also the review mode at 0 hearts: no hearts lost, half XP.
    case replay
    /// A checkpoint or test-out attempt. The 80% pass mark is the gate, so no hearts.
    case checkpoint
}

/// What decided whether an answer was right (docs/05-exercise-types.md, Grading tiers).
public enum GradingTier: Sendable, Equatable {
    /// A. Compared to a stored, pipeline-verified key. The only tier that can cost a heart.
    case fixedKey
    /// B. Fixed checks on live model output (Prompt Duel).
    case liveChecks
    /// C. Fixed rubric applied by a model (Teach It Back, Explain steps).
    case rubric
}

/// The heart rules in one place. Views and the lesson runner never decide these.
public enum HeartRules {
    /// Whether a wrong answer costs a heart.
    public static func wrongAnswerCostsHeart(tier: GradingTier, mode: LessonMode, plan: HeartPlan) -> Bool {
        plan == .free && mode == .standard && tier == .fixedKey
    }

    /// Whether a new standard lesson can start. Replays and checkpoints always can.
    public static func canStart(_ mode: LessonMode, hearts: Hearts, plan: HeartPlan, at now: Date) -> Bool {
        guard plan == .free, mode == .standard else { return true }
        return !hearts.refilled(at: now).isEmpty
    }

    /// Applies one graded answer and reports what the lesson runner should do next.
    public static func apply(
        correct: Bool,
        tier: GradingTier,
        mode: LessonMode,
        plan: HeartPlan,
        to hearts: Hearts,
        at now: Date
    ) -> HeartOutcome {
        let current = hearts.refilled(at: now)
        guard !correct, wrongAnswerCostsHeart(tier: tier, mode: mode, plan: plan) else {
            return HeartOutcome(hearts: current, lostHeart: false, next: .continueLesson)
        }
        let after = current.losingOne(at: now)
        let lost = after.count < current.count
        if after.isEmpty {
            return HeartOutcome(hearts: after, lostHeart: lost, next: .outOfHearts(nextRefill: after.nextRefill(at: now)))
        }
        return HeartOutcome(hearts: after, lostHeart: lost, next: .continueLesson)
    }
}

/// The result of applying one answer to the hearts.
public struct HeartOutcome: Sendable, Equatable {
    public enum Next: Sendable, Equatable {
        case continueLesson
        /// End the lesson gracefully. Offer review mode (replay) or waiting until
        /// `nextRefill`. The upgrade offer joins this screen with the paywall in M6.
        case outOfHearts(nextRefill: Date?)
    }

    public let hearts: Hearts
    public let lostHeart: Bool
    public let next: Next
}
