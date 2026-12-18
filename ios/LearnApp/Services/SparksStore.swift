import Foundation
import Models
import Observation

/// The two Spark calls the store needs (docs/13-backend-api.md, Sparks). The live
/// implementation goes through `APIClient` with the signed-in session; tests pass a stub.
nonisolated protocol SparksAPI: Sendable {
    func fetchSparks() async throws -> SparksSummary
    func claimDaily() async throws -> SparkClaim
}

/// The learner's Spark balance (docs/08-monetization.md, Sparks). Injected through
/// `@Environment(SparksStore.self)`.
///
/// The ledger lives on the server, so this only mirrors it: the balance from the last
/// `/sparks` call, an AI response's `sparksRemaining`, or an `OUT_OF_SPARKS` error. The
/// last known balance is cached so the top bar has a number offline.
@Observable
final class SparksStore {
    static let balanceKey = "sparks.balance"

    /// The last known balance, or `nil` before the first sync on this device.
    private(set) var balance: Int?
    /// The current allowance, known after a successful `/sparks` call.
    private(set) var allowance: SparkAllowance?
    /// True while a refresh is in flight.
    private(set) var isRefreshing = false

    /// Nil until the learner has a session (guest or signed in). Calls are skipped until then.
    @ObservationIgnored var api: (any SparksAPI)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = SharedContainer.sharedDefaults() ?? .standard, api: (any SparksAPI)? = nil) {
        self.defaults = defaults
        self.api = api
        balance = defaults.object(forKey: Self.balanceKey) as? Int
    }

    /// Claims the allowance (safe on every app open, the server ignores repeats) and then
    /// reads the balance and allowance. Errors keep the cached values.
    func refresh() async {
        guard let api, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        if let claim = try? await api.claimDaily() {
            setBalance(claim.balance)
        }
        if let summary = try? await api.fetchSparks() {
            setBalance(summary.balance)
            allowance = summary.allowance
        }
    }

    /// Reads the balance from the server (no claim). Returns it, or nil when the call fails.
    @discardableResult
    func syncBalance() async -> Int? {
        guard let api, let summary = try? await api.fetchSparks() else { return nil }
        setBalance(summary.balance)
        allowance = summary.allowance
        return summary.balance
    }

    /// Whether the learner can pay `cost` now. An unknown balance lets the server decide.
    func canAfford(_ cost: Int) -> Bool {
        SparkCheck.canAfford(balance: balance, cost: cost)
    }

    /// The balance an AI response reported (`sparksRemaining`).
    func update(remaining: Int) {
        setBalance(remaining)
    }

    /// A call returned `OUT_OF_SPARKS`: the server says the learner can't pay.
    func markEmpty() {
        setBalance(0)
    }

    /// Forgets the cached balance (sign out, account switch, deletion), so the next
    /// account never shows the previous one's number.
    func reset() {
        balance = nil
        allowance = nil
        defaults.removeObject(forKey: Self.balanceKey)
    }

    private func setBalance(_ value: Int) {
        balance = max(0, value)
        defaults.set(balance, forKey: Self.balanceKey)
    }
}
