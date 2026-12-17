import Foundation
import Models
import Testing
@testable import LearnApp

private func freshDefaults() -> UserDefaults {
    let name = "sparks.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

private let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

/// A scripted `/sparks` backend.
nonisolated private final class StubSparksAPI: SparksAPI, @unchecked Sendable {
    var claim: SparkClaim?
    var summary: SparksSummary?
    private(set) var claimCalls = 0
    private(set) var fetchCalls = 0

    init(claim: SparkClaim?, summary: SparksSummary?) {
        self.claim = claim
        self.summary = summary
    }

    func claimDaily() async throws -> SparkClaim {
        claimCalls += 1
        guard let claim else { throw URLError(.notConnectedToInternet) }
        return claim
    }

    func fetchSparks() async throws -> SparksSummary {
        fetchCalls += 1
        guard let summary else { throw URLError(.notConnectedToInternet) }
        return summary
    }
}

private let dailyAllowance = SparkAllowance(kind: .daily, amount: 10, period: "2026-12-20", claimed: true)

struct SparkModelTests {
    @Test func decodesTheDocumentedSparksResponse() throws {
        let json = """
        {
          "balance": 38,
          "allowance": { "kind": "daily", "amount": 10, "period": "2026-12-20", "claimed": true },
          "entries": [ { "id": "6f1c0a5e-8f7a-4b8e-9a51-6f7f9a8f0c11", "delta": 10, "reason": "daily_grant", "refId": "2026-12-20", "createdAt": "2026-12-20T08:00:00Z" } ]
        }
        """
        let summary = try JSONDecoder().decode(SparksSummary.self, from: Data(json.utf8))
        #expect(summary.balance == 38)
        #expect(summary.allowance == dailyAllowance)
        #expect(summary.entries.first?.reason == "daily_grant")
        #expect(summary.entries.first?.delta == 10)
    }

    @Test func decodesTheDocumentedClaimResponse() throws {
        let json = #"{ "granted": 10, "reason": "daily_grant", "period": "2026-12-20", "alreadyClaimed": false, "balance": 38 }"#
        let claim = try JSONDecoder().decode(SparkClaim.self, from: Data(json.utf8))
        #expect(claim == SparkClaim(granted: 10, reason: "daily_grant", period: "2026-12-20", alreadyClaimed: false, balance: 38))
    }

    @Test func unknownLedgerReasonsStillDecode() throws {
        let json = #"{ "id": "a", "delta": -1, "reason": "spend_something_new", "refId": null, "createdAt": "2026-12-20T08:00:00Z" }"#
        let entry = try JSONDecoder().decode(SparkLedgerEntry.self, from: Data(json.utf8))
        #expect(entry.reason == "spend_something_new")
        #expect(entry.refId == nil)
    }

    @Test func nextDailyPeriodIsTomorrow() {
        let next = dailyAllowance.nextPeriodStart(calendar: utc)
        #expect(next == utc.date(from: DateComponents(year: 2026, month: 12, day: 21)))
    }

    @Test func nextMonthlyPeriodRollsOverTheYear() {
        let allowance = SparkAllowance(kind: .monthly, amount: 1500, period: "2026-12", claimed: true)
        #expect(allowance.nextPeriodStart(calendar: utc) == utc.date(from: DateComponents(year: 2027, month: 1, day: 1)))
    }

    @Test func malformedPeriodHasNoNextStart() {
        let allowance = SparkAllowance(kind: .monthly, amount: 1500, period: "2026-12-20", claimed: true)
        #expect(allowance.nextPeriodStart(calendar: utc) == nil)
    }

    @Test func affordability() {
        #expect(SparkCheck.canAfford(balance: 1, cost: 1))
        #expect(!SparkCheck.canAfford(balance: 0, cost: 1))
        #expect(!SparkCheck.canAfford(balance: 2, cost: 3))
        // Unknown balance: the server's gate decides.
        #expect(SparkCheck.canAfford(balance: nil, cost: 1))
        // Free steps never need Sparks.
        #expect(SparkCheck.canAfford(balance: 0, cost: 0))
    }
}

@MainActor
struct SparksStoreTests {
    @Test func startsUnknownWithoutCache() {
        let store = SparksStore(defaults: freshDefaults())
        #expect(store.balance == nil)
        #expect(store.canAfford(1))
    }

    @Test func refreshWithoutSessionDoesNothing() async {
        let store = SparksStore(defaults: freshDefaults())
        await store.refresh()
        #expect(store.balance == nil)
        #expect(store.allowance == nil)
    }

    @Test func refreshClaimsThenReadsTheBalance() async {
        let api = StubSparksAPI(
            claim: SparkClaim(granted: 10, reason: "daily_grant", period: "2026-12-20", alreadyClaimed: false, balance: 38),
            summary: SparksSummary(balance: 38, allowance: dailyAllowance)
        )
        let store = SparksStore(defaults: freshDefaults(), api: api)
        await store.refresh()
        #expect(api.claimCalls == 1)
        #expect(api.fetchCalls == 1)
        #expect(store.balance == 38)
        #expect(store.allowance == dailyAllowance)
        #expect(!store.isRefreshing)
    }

    @Test func offlineRefreshKeepsTheCachedBalance() async {
        let defaults = freshDefaults()
        let online = SparksStore(defaults: defaults, api: StubSparksAPI(
            claim: nil,
            summary: SparksSummary(balance: 7, allowance: dailyAllowance)
        ))
        await online.refresh()
        #expect(online.balance == 7)

        let relaunched = SparksStore(defaults: defaults, api: StubSparksAPI(claim: nil, summary: nil))
        #expect(relaunched.balance == 7)
        await relaunched.refresh()
        #expect(relaunched.balance == 7)
    }

    @Test func aiResponsesAndOutOfSparksUpdateTheBalance() {
        let store = SparksStore(defaults: freshDefaults())
        store.update(remaining: 4)
        #expect(store.balance == 4)
        #expect(store.canAfford(1))
        store.markEmpty()
        #expect(store.balance == 0)
        #expect(!store.canAfford(1))
        store.update(remaining: -3)
        #expect(store.balance == 0)
    }
}
