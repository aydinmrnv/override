import Foundation
import Models

/// `POST /ai/plan` (docs/13-backend-api.md). Tests and previews pass a stub.
nonisolated protocol PlanAPI: Sendable {
    func plan(_ request: PlanAIRequest) async throws -> PlanAIResponse
}

/// The body of `POST /ai/plan` (`PlanRequestSchema`).
nonisolated struct PlanAIRequest: Encodable, Hashable, Sendable {
    nonisolated enum Mode: String, Encodable, Sendable {
        case onboarding, chat
    }

    let mode: Mode
    let plan: LearningPlan
    /// What the learner typed.
    var message: String?
}

/// The parts of the response the app reads (`PlanResponseSchema`).
nonisolated struct PlanAIResponse: Decodable, Hashable, Sendable {
    let reply: String?
    let changes: PlanChanges
}

/// `PlanAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionPlanAPI: PlanAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func plan(_ request: PlanAIRequest) async throws -> PlanAIResponse {
        try await api.plan(request, accessToken: token())
    }
}
