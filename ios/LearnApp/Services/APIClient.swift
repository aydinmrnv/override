import Foundation
import Models

/// Typed calls to the product's own API (Supabase Edge Functions, docs/13-backend-api.md).
/// The caller passes the access token, which `AuthService` keeps fresh.
actor APIClient {
    /// `<project>/functions/v1`.
    let functionsURL: URL
    let anonKey: String
    let transport: any HTTPTransport

    init(functionsURL: URL, anonKey: String, transport: any HTTPTransport) {
        self.functionsURL = functionsURL
        self.anonKey = anonKey
        self.transport = transport
    }

    /// `DELETE /me`: deletes the account and all server data. `appleAuthorizationCode` lets the
    /// server revoke the Sign in with Apple token; guests send none.
    func deleteMe(accessToken: String, appleAuthorizationCode: String?) async throws -> DeleteMeResponse {
        try await send(
            "me",
            method: "DELETE",
            body: DeleteMeRequest(appleAuthorizationCode: appleAuthorizationCode),
            accessToken: accessToken
        )
    }

    /// `PATCH /me`: saves onboarding answers, the daily goal, and the time zone. The server
    /// answers with the `GET /me` body; the app only needs to know it succeeded.
    func patchMe(_ patch: ProfilePatch, accessToken: String) async throws -> PatchMeAck {
        try await send("me", method: "PATCH", body: patch, accessToken: accessToken)
    }

    /// `GET /me`, only the learner's plan. Gives up early, because a learner is waiting to start.
    func getMyPlan(accessToken: String) async throws -> LearningPlan? {
        let me: MyPlanResponse = try await send(
            "me", method: "GET", body: Optional<EmptyRequest>.none, accessToken: accessToken, timeout: Self.planTimeout
        )
        return me.profile.learningPlan
    }

    /// Seconds `getMyPlan` waits.
    static let planTimeout: TimeInterval = 10

    /// `POST /ai/plan`: changes the AI proposes to the learner's plan. Free.
    func plan(_ body: PlanAIRequest, accessToken: String) async throws -> PlanAIResponse {
        try await send("ai/plan", method: "POST", body: body, accessToken: accessToken, timeout: Self.liveAITimeout)
    }

    /// `GET /sparks`: balance, allowance, and recent ledger entries.
    func getSparks(accessToken: String) async throws -> SparksSummary {
        try await send("sparks", method: "GET", body: Optional<EmptyRequest>.none, accessToken: accessToken)
    }

    /// `POST /sparks/claim-daily`: grants today's (or this month's) allowance if not yet claimed.
    func claimDaily(accessToken: String) async throws -> SparkClaim {
        try await send("sparks/claim-daily", method: "POST", body: Optional<EmptyRequest>.none, accessToken: accessToken)
    }

    /// `GET /founding-remaining`: founding lifetime spots left. Public, no session needed.
    func getFoundingRemaining() async throws -> FoundingSpots {
        try await send("founding-remaining", method: "GET", body: Optional<EmptyRequest>.none, accessToken: nil)
    }

    /// `POST /ai/teach-back`: grades one sentence against the item's stored rubric (1 Spark).
    func teachBack(_ body: TeachItBackRequest, accessToken: String) async throws -> RubricResponse {
        try await send("ai/teach-back", method: "POST", body: body, accessToken: accessToken, timeout: Self.liveAITimeout)
    }

    /// `POST /ai/prompt-duel`: a literal assistant answers the prompt; the goal's stored checks
    /// score the answer and a stored rubric scores the prompt (1 Spark).
    func promptDuel(_ body: PromptDuelRequest, accessToken: String) async throws -> PromptDuelResponse {
        try await send("ai/prompt-duel", method: "POST", body: body, accessToken: accessToken, timeout: Self.liveAITimeout)
    }

    /// `POST /ai/explain-bug`: grades why a claim is wrong against the item's stored explanation
    /// (1 Spark). The path keeps its pre-pivot name.
    func explain(_ body: ExplainRequest, accessToken: String) async throws -> RubricResponse {
        try await send("ai/explain-bug", method: "POST", body: body, accessToken: accessToken, timeout: Self.liveAITimeout)
    }

    /// Live AI calls give up after 20 seconds and fall back (docs/19-screens.md, "Live AI rules").
    static let liveAITimeout: TimeInterval = 20

    /// `POST /progress/sync`: stores a batch of progress events (at most
    /// `ProgressSyncRequest.maxEvents`) and returns the streak, XP total, and Spark balance.
    func syncProgress(_ events: [ProgressEvent], accessToken: String) async throws -> ProgressSyncResponse {
        try await send("progress/sync", method: "POST", body: ProgressSyncRequest(events: events), accessToken: accessToken)
    }

    /// `GET /progress`: the account's completed lessons, streak, and XP, for a new device.
    func getProgress(accessToken: String) async throws -> ProgressSnapshot {
        try await send("progress", method: "GET", body: Optional<EmptyRequest>.none, accessToken: accessToken)
    }

    /// `GET /daily-bug`: today's Daily Catch and the learner's result.
    func getDailyBug(accessToken: String) async throws -> DailyBugToday {
        try await send("daily-bug", method: "GET", body: Optional<EmptyRequest>.none, accessToken: accessToken)
    }

    /// `POST /daily-bug/result`: saves a Daily Catch result once and returns the percentile.
    func postDailyBugResult(_ body: DailyBugResultRequest, accessToken: String) async throws -> DailyBugResultResponse {
        try await send("daily-bug/result", method: "POST", body: body, accessToken: accessToken)
    }

    /// `POST /progress/merge-guest`: moves the guest's synced progress into this account and
    /// deletes the guest (issue #212). `guestAccessToken` is the session the learner just left.
    func mergeGuest(guestAccessToken: String, accessToken: String) async throws -> MergeGuestResponse {
        try await send(
            "progress/merge-guest",
            method: "POST",
            body: MergeGuestRequest(guestAccessToken: guestAccessToken),
            accessToken: accessToken
        )
    }

    private func send<Response: Decodable & Sendable>(
        _ path: String,
        method: String,
        body: (some Encodable & Sendable)?,
        accessToken: String?,
        timeout: TimeInterval? = nil
    ) async throws -> Response {
        var request = URLRequest(url: functionsURL.appending(path: path))
        request.httpMethod = method
        if let timeout { request.timeoutInterval = timeout }
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(body)
        }
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.send(request)
        } catch let error as URLError where error.code == .timedOut {
            throw APIError.timeout
        } catch {
            throw APIError.network
        }
        guard (200..<300).contains(response.statusCode) else {
            let failure = try? JSONDecoder().decode(APIErrorBody.self, from: data)
            throw APIError.server(status: response.statusCode, code: failure?.error.code ?? "INTERNAL")
        }
        do {
            return try JSONDecoder().decode(Response.self, from: data)
        } catch {
            throw APIError.invalidResponse
        }
    }
}

/// Errors from the product API. `code` is the backend's error code (`UNAUTHORIZED`, `NOT_FOUND`, ...).
nonisolated enum APIError: Error, Equatable, Sendable {
    case network
    /// The request took longer than its timeout.
    case timeout
    case invalidResponse
    case server(status: Int, code: String)
}

/// The standard error body: `{ "error": { "code": "...", "message": "..." } }`.
nonisolated struct APIErrorBody: Decodable, Sendable {
    nonisolated struct Detail: Decodable, Sendable {
        let code: String
        let message: String
    }

    let error: Detail
}

/// No request body.
nonisolated struct EmptyRequest: Encodable, Sendable {}

/// The part of the `GET /me` body that holds the plan. Servers from before plans leave it out.
nonisolated struct MyPlanResponse: Decodable, Sendable {
    nonisolated struct Profile: Decodable, Sendable {
        let learningPlan: LearningPlan?
    }

    let profile: Profile
}

/// `DELETE /me` body (`DeleteMeBodySchema` in `backend/supabase/functions/_shared/schemas/me.ts`).
nonisolated struct DeleteMeRequest: Encodable, Sendable {
    let appleAuthorizationCode: String?

    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(appleAuthorizationCode, forKey: .appleAuthorizationCode)
    }

    private enum CodingKeys: String, CodingKey {
        case appleAuthorizationCode
    }
}

/// `PATCH /me` response. It is the `GET /me` body; no field is read yet.
nonisolated struct PatchMeAck: Decodable, Sendable {}

/// `DELETE /me` response (`DeleteMeResponseSchema`).
nonisolated struct DeleteMeResponse: Decodable, Equatable, Sendable {
    let deleted: Bool
    let appleTokenRevoked: Bool
}

/// `POST /progress/merge-guest` body (`MergeGuestRequestSchema`).
nonisolated struct MergeGuestRequest: Encodable, Sendable {
    let guestAccessToken: String
}

/// `POST /progress/merge-guest` response (`MergeGuestResponseSchema`).
nonisolated struct MergeGuestResponse: Decodable, Equatable, Sendable {
    let merged: Bool
    let lessons: Int
    let xp: Int
}
