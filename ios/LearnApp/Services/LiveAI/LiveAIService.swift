import Foundation
import Models
import Network
import Observation

/// The live AI calls a lesson needs (docs/13-backend-api.md, AI). The live implementation goes
/// through `APIClient` with the signed-in session; previews and tests pass a stub.
nonisolated protocol LiveAIAPI: Sendable {
    func teachBack(exerciseId: String, answer: String) async throws -> RubricResponse
    func explain(itemId: String, answer: String) async throws -> RubricResponse
    func promptDuel(goalId: String, prompt: String) async throws -> PromptDuelResponse
}

/// Live AI for lesson steps. Injected through `@Environment(LiveAIService.self)`.
///
/// Knows whether live AI can be tried at all (a session exists and the device is online). Every
/// call reports `LiveAIFailure` so the step can swap in its saved version.
@Observable
final class LiveAIService {
    /// Nil until the learner has a session, and in builds without a backend.
    @ObservationIgnored var api: (any LiveAIAPI)?
    private(set) var isOnline = true

    /// Lives as long as the app's instance. Updates arrive on the main queue.
    @ObservationIgnored private let monitor: NWPathMonitor?

    init(api: (any LiveAIAPI)? = nil, monitorsNetwork: Bool = false) {
        self.api = api
        guard monitorsNetwork else {
            monitor = nil
            return
        }
        let monitor = NWPathMonitor()
        self.monitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor in self?.isOnline = online }
        }
        monitor.start(queue: .main)
    }

    var isConfigured: Bool { api != nil }

    func teachBack(exerciseId: String, answer: String) async throws(LiveAIFailure) -> RubricResponse {
        try await call { try await $0.teachBack(exerciseId: exerciseId, answer: answer) }
    }

    func explain(itemId: String, answer: String) async throws(LiveAIFailure) -> RubricResponse {
        try await call { try await $0.explain(itemId: itemId, answer: answer) }
    }

    func promptDuel(goalId: String, prompt: String) async throws(LiveAIFailure) -> PromptDuelResponse {
        try await call { try await $0.promptDuel(goalId: goalId, prompt: prompt) }
    }

    private func call<T: Sendable>(_ work: (any LiveAIAPI) async throws -> T) async throws(LiveAIFailure) -> T {
        guard let api else { throw .server(code: "UNAUTHORIZED") }
        do {
            return try await work(api)
        } catch {
            throw LiveAIFailure(error)
        }
    }
}

/// `LiveAIAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionLiveAIAPI: LiveAIAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func teachBack(exerciseId: String, answer: String) async throws -> RubricResponse {
        try await api.teachBack(TeachItBackRequest(exerciseId: exerciseId, answer: answer), accessToken: token())
    }

    func promptDuel(goalId: String, prompt: String) async throws -> PromptDuelResponse {
        try await api.promptDuel(PromptDuelRequest(goalId: goalId, prompt: prompt), accessToken: token())
    }

    func explain(itemId: String, answer: String) async throws -> RubricResponse {
        try await api.explain(ExplainRequest(itemId: itemId, answer: answer), accessToken: token())
    }
}
