import Foundation

/// The learner's Spark allowance for the current period (`GET /sparks`, docs/13-backend-api.md).
/// Free learners get a daily top-up, paid learners a monthly one.
public struct SparkAllowance: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case daily, monthly
    }

    public let kind: Kind
    public let amount: Int
    /// The current period in the learner's timezone: `YYYY-MM-DD` (daily) or `YYYY-MM` (monthly).
    public let period: String
    public let claimed: Bool

    public init(kind: Kind, amount: Int, period: String, claimed: Bool) {
        self.kind = kind
        self.amount = amount
        self.period = period
        self.claimed = claimed
    }

    /// When the next allowance can be claimed: the day or month after `period`, at local
    /// midnight in `calendar`. Nil when `period` does not parse.
    public func nextPeriodStart(calendar: Calendar = .current) -> Date? {
        let parts = period.split(separator: "-").compactMap { Int($0) }
        var components = DateComponents()
        switch kind {
        case .daily:
            guard parts.count == 3 else { return nil }
            components.year = parts[0]
            components.month = parts[1]
            components.day = parts[2]
            guard let start = calendar.date(from: components) else { return nil }
            return calendar.date(byAdding: .day, value: 1, to: start)
        case .monthly:
            guard parts.count == 2 else { return nil }
            components.year = parts[0]
            components.month = parts[1]
            components.day = 1
            guard let start = calendar.date(from: components) else { return nil }
            return calendar.date(byAdding: .month, value: 1, to: start)
        }
    }
}

/// One row of the append-only Spark ledger. `reason` stays a string so new server
/// reasons never break decoding.
public struct SparkLedgerEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let delta: Int
    public let reason: String
    public let refId: String?
    public let createdAt: String

    public init(id: String, delta: Int, reason: String, refId: String?, createdAt: String) {
        self.id = id
        self.delta = delta
        self.reason = reason
        self.refId = refId
        self.createdAt = createdAt
    }
}

/// `GET /sparks` response (`SparksResponseSchema` in backend `_shared/schemas/sparks.ts`).
public struct SparksSummary: Codable, Equatable, Sendable {
    public let balance: Int
    public let allowance: SparkAllowance
    /// Most recent first, at most 50.
    public let entries: [SparkLedgerEntry]

    public init(balance: Int, allowance: SparkAllowance, entries: [SparkLedgerEntry] = []) {
        self.balance = balance
        self.allowance = allowance
        self.entries = entries
    }
}

/// `POST /sparks/claim-daily` response (`ClaimResponseSchema`).
public struct SparkClaim: Codable, Equatable, Sendable {
    /// Sparks added by this claim. 0 when already claimed or the allowance was full.
    public let granted: Int
    public let reason: String
    public let period: String
    public let alreadyClaimed: Bool
    public let balance: Int

    public init(granted: Int, reason: String, period: String, alreadyClaimed: Bool, balance: Int) {
        self.granted = granted
        self.reason = reason
        self.period = period
        self.alreadyClaimed = alreadyClaimed
        self.balance = balance
    }
}

/// Whether a Spark cost can be paid before a call is made. The server's AI gate always
/// decides; this only avoids a call that is sure to fail.
public enum SparkCheck {
    /// An unknown balance (`nil`, never synced) lets the call through, so the gate decides.
    public static func canAfford(balance: Int?, cost: Int) -> Bool {
        guard cost > 0, let balance else { return true }
        return balance >= cost
    }
}

/// Streak milestone Sparks. The server grants them during progress sync (`sync_progress`).
public enum StreakBonus {
    /// Sparks per milestone (docs/14-gamification.md): 7 days +20, 30 days +50, 100 days +150.
    public static func amount(forDays days: Int) -> Int {
        switch days {
        case 7: 20
        case 30: 50
        case 100: 150
        default: 0
        }
    }
}
