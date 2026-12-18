import Foundation
import Models
import Observation

/// The public founding count call (`GET /founding-remaining`). Tests pass a stub.
nonisolated protocol FoundingAPI: Sendable {
    func fetchFoundingSpots() async throws -> FoundingSpots
}

/// Founding lifetime spots for the paywall: the count line and the offering choice
/// (docs/19-screens.md S40). Injected through `@Environment(FoundingStore.self)`.
///
/// The server caches the count for 5 minutes, so the store asks again at most that often.
/// A failed call keeps the last value; with none, the paywall shows the current offering
/// and no count line.
@Observable
final class FoundingStore {
    static let refreshInterval: TimeInterval = 5 * 60

    private(set) var spots: FoundingSpots?

    @ObservationIgnored var api: (any FoundingAPI)?
    @ObservationIgnored private var fetchedAt: Date?
    @ObservationIgnored private let now: () -> Date

    init(api: (any FoundingAPI)? = nil, spots: FoundingSpots? = nil, now: @escaping () -> Date = Date.init) {
        self.api = api
        self.spots = spots
        self.now = now
    }

    var offeringChoice: PaywallOfferingChoice { .choose(for: spots) }

    func refresh() async {
        guard let api else { return }
        if let fetchedAt, now().timeIntervalSince(fetchedAt) < Self.refreshInterval { return }
        guard let fresh = try? await api.fetchFoundingSpots() else { return }
        spots = fresh
        fetchedAt = now()
    }
}

/// `FoundingAPI` through `APIClient` (no session needed: the endpoint is public).
nonisolated struct PublicFoundingAPI: FoundingAPI {
    let api: APIClient

    func fetchFoundingSpots() async throws -> FoundingSpots {
        try await api.getFoundingRemaining()
    }
}
