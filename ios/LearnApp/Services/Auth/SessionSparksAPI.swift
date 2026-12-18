import Foundation
import Models

/// `SparksAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionSparksAPI: SparksAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func fetchSparks() async throws -> SparksSummary {
        try await api.getSparks(accessToken: token())
    }

    func claimDaily() async throws -> SparkClaim {
        try await api.claimDaily(accessToken: token())
    }
}

/// `ProgressAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionProgressAPI: ProgressAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func sync(_ events: [ProgressEvent]) async throws -> ProgressSyncResponse {
        try await api.syncProgress(events, accessToken: token())
    }
}
