import Foundation
import Models
import Testing
@testable import LearnApp

/// A scripted `/founding-remaining` backend.
nonisolated private final class StubFoundingAPI: FoundingAPI, @unchecked Sendable {
    var spots: FoundingSpots?
    private(set) var calls = 0

    init(spots: FoundingSpots?) {
        self.spots = spots
    }

    func fetchFoundingSpots() async throws -> FoundingSpots {
        calls += 1
        guard let spots else { throw URLError(.notConnectedToInternet) }
        return spots
    }
}

struct FoundingSpotsTests {
    @Test func liveOfferShowsTheFoundingOffering() {
        let spots = FoundingSpots(total: 500, remaining: 312, live: true)
        #expect(spots.isOfferLive)
        #expect(PaywallOfferingChoice.choose(for: spots) == .founding)
    }

    @Test(arguments: [0, -4])
    func noSpotsLeftShowsStandard(remaining: Int) {
        let spots = FoundingSpots(total: 500, remaining: remaining, live: true)
        #expect(spots.shownRemaining == 0)
        #expect(!spots.isOfferLive)
        #expect(PaywallOfferingChoice.choose(for: spots) == .standard)
    }

    @Test func endedOfferShowsStandardEvenWithSpots() {
        let spots = FoundingSpots(total: 500, remaining: 40, live: false)
        #expect(PaywallOfferingChoice.choose(for: spots) == .standard)
    }

    @Test func unknownCountUsesTheCurrentOffering() {
        #expect(PaywallOfferingChoice.choose(for: nil) == .current)
    }

    @Test func countNeverExceedsTotal() {
        #expect(FoundingSpots(total: 500, remaining: 900, live: true).shownRemaining == 500)
    }

    @Test func decodesTheServerResponse() throws {
        let json = Data(#"{"total":500,"remaining":312,"live":true}"#.utf8)
        #expect(try JSONDecoder().decode(FoundingSpots.self, from: json) == FoundingSpots(total: 500, remaining: 312, live: true))
    }
}

@MainActor
struct FoundingStoreTests {
    @Test func refreshLoadsTheCount() async {
        let api = StubFoundingAPI(spots: FoundingSpots(total: 500, remaining: 10, live: true))
        let store = FoundingStore(api: api)
        await store.refresh()
        #expect(store.spots?.remaining == 10)
        #expect(store.offeringChoice == .founding)
    }

    @Test func refreshIsThrottledToFiveMinutes() async {
        var clock = Date(timeIntervalSince1970: 0)
        let api = StubFoundingAPI(spots: FoundingSpots(total: 500, remaining: 10, live: true))
        let store = FoundingStore(api: api, now: { clock })
        await store.refresh()
        clock = clock.addingTimeInterval(299)
        await store.refresh()
        #expect(api.calls == 1)
        clock = clock.addingTimeInterval(1)
        await store.refresh()
        #expect(api.calls == 2)
    }

    @Test func failureKeepsTheLastValue() async {
        let api = StubFoundingAPI(spots: nil)
        let store = FoundingStore(api: api, spots: FoundingSpots(total: 500, remaining: 5, live: true))
        await store.refresh()
        #expect(store.spots?.remaining == 5)
    }

    @Test func noAPIMeansCurrentOffering() async {
        let store = FoundingStore()
        await store.refresh()
        #expect(store.offeringChoice == .current)
    }
}
