import Foundation
import Models
import Synchronization
import Testing
@testable import LearnApp

/// Answers requests by "METHOD /path?query" and records every request.
nonisolated final class StubTransport: HTTPTransport {
    struct Reply: Sendable {
        let status: Int
        let body: String
    }

    private let state = Mutex<(replies: [String: [Reply]], requests: [URLRequest], offline: Bool)>(([:], [], false))

    /// Queues replies for a route. The last one repeats.
    func on(_ route: String, _ replies: Reply...) {
        state.withLock { $0.replies[route, default: []].append(contentsOf: replies) }
    }

    func goOffline() {
        state.withLock { $0.offline = true }
    }

    var requests: [URLRequest] { state.withLock { $0.requests } }

    func routes() -> [String] { requests.map(Self.route) }

    static func route(_ request: URLRequest) -> String {
        let url = request.url!
        let query = url.query().map { "?\($0)" } ?? ""
        return "\(request.httpMethod ?? "GET") \(url.path())\(query)"
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let route = Self.route(request)
        let reply: Reply? = try state.withLock { state in
            state.requests.append(request)
            if state.offline { throw URLError(.notConnectedToInternet) }
            guard var queue = state.replies[route], let first = queue.first else { return nil }
            if queue.count > 1 { queue.removeFirst() }
            state.replies[route] = queue
            return first
        }
        let found = reply ?? Reply(status: 404, body: #"{"error_code":"no_stub"}"#)
        let response = HTTPURLResponse(url: request.url!, statusCode: found.status, httpVersion: nil, headerFields: nil)!
        return (Data(found.body.utf8), response)
    }
}

private let baseURL = URL(string: "https://project.example.invalid")!
private let guestId = "11111111-1111-4111-8111-111111111111"
private let appleUserId = "22222222-2222-4222-8222-222222222222"

private func tokenJSON(user: String, anonymous: Bool, access: String = "access", refresh: String = "refresh") -> String {
    """
    {"access_token":"\(access)","token_type":"bearer","expires_in":3600,"expires_at":4102444800,\
    "refresh_token":"\(refresh)","user":{"id":"\(user)","is_anonymous":\(anonymous)}}
    """
}

private func session(user: String = guestId, anonymous: Bool = true, expiresAt: Date = .distantFuture) -> AuthSession {
    AuthSession(
        accessToken: "old-access", refreshToken: "old-refresh", expiresAt: expiresAt, userId: user, isAnonymous: anonymous
    )
}

@MainActor
private func makeService(
    stored: AuthSession? = nil,
    transport: StubTransport,
    store: InMemorySessionStore? = nil
) -> (AuthService, InMemorySessionStore) {
    let store = store ?? InMemorySessionStore(stored)
    let service = AuthService(
        client: AuthClient(authURL: baseURL.appending(path: "auth/v1"), anonKey: "anon", transport: transport),
        api: APIClient(functionsURL: baseURL.appending(path: "functions/v1"), anonKey: "anon", transport: transport),
        store: store,
        now: { Date(timeIntervalSince1970: 1_800_000_000) }
    )
    return (service, store)
}

private func jsonBody(_ request: URLRequest) -> [String: Any] {
    (request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]) ?? [:]
}

@MainActor
struct AuthServiceTests {
    @Test func firstLaunchCreatesAGuest() async {
        let transport = StubTransport()
        transport.on("POST /auth/v1/signup", .init(status: 200, body: tokenJSON(user: guestId, anonymous: true)))
        let (auth, store) = makeService(transport: transport)
        #expect(auth.status == .none)

        await auth.start()

        #expect(auth.status == .guest)
        #expect(auth.userId == guestId)
        #expect(store.load()?.accessToken == "access")
        #expect(transport.requests.first?.value(forHTTPHeaderField: "apikey") == "anon")
    }

    @Test func startKeepsAnExistingSession() async {
        let transport = StubTransport()
        let (auth, _) = makeService(stored: session(), transport: transport)
        await auth.start()
        #expect(auth.status == .guest)
        #expect(transport.requests.isEmpty)
    }

    @Test func thePlanComesFromTheAccount() async throws {
        let plan = LearningPlan(
            answers: PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp), units: [.init(unitId: "s01")]
        )
        let json = try #require(String(data: JSONEncoder().encode(plan), encoding: .utf8))
        let transport = StubTransport()
        let (auth, _) = makeService(stored: session(), transport: transport)
        // No answer from the server: no plan, and no error.
        #expect(await auth.fetchPlan() == nil)
        transport.on("GET /functions/v1/me", .init(status: 200, body: #"{"profile":{"id":"x","learningPlan":"# + json + "}}"))
        #expect(await auth.fetchPlan() == plan)
    }

    @Test func startOfflineStaysLocal() async {
        let transport = StubTransport()
        transport.goOffline()
        let (auth, store) = makeService(transport: transport)
        await auth.start()
        #expect(auth.status == .none)
        #expect(store.load() == nil)
    }

    @Test func expiredTokenIsRefreshed() async throws {
        let transport = StubTransport()
        transport.on(
            "POST /auth/v1/token?grant_type=refresh_token",
            .init(status: 200, body: tokenJSON(user: guestId, anonymous: true, access: "new-access"))
        )
        let (auth, _) = makeService(stored: session(expiresAt: .distantPast), transport: transport)

        #expect(try await auth.accessToken() == "new-access")
        #expect(jsonBody(transport.requests[0])["refresh_token"] as? String == "old-refresh")
    }

    @Test func rejectedRefreshTokenEndsTheSession() async {
        let transport = StubTransport()
        transport.on(
            "POST /auth/v1/token?grant_type=refresh_token",
            .init(status: 400, body: #"{"error_code":"refresh_token_not_found"}"#)
        )
        let (auth, store) = makeService(stored: session(expiresAt: .distantPast), transport: transport)

        await #expect(throws: AuthError.invalidSession) { try await auth.accessToken() }
        #expect(auth.status == .none)
        #expect(store.load() == nil)
    }

    @Test func guestLinksAppleAndKeepsTheSameUser() async throws {
        let transport = StubTransport()
        transport.on(
            "POST /auth/v1/token?grant_type=id_token",
            .init(status: 200, body: tokenJSON(user: guestId, anonymous: false, refresh: "linked-refresh"))
        )
        transport.on(
            "POST /auth/v1/token?grant_type=refresh_token",
            .init(status: 200, body: tokenJSON(user: guestId, anonymous: false, access: "signed-in"))
        )
        let (auth, _) = makeService(stored: session(), transport: transport)

        try await auth.signInWithApple(AppleCredential(idToken: "apple-jwt", authorizationCode: nil), nonce: "raw")

        #expect(auth.status == .signedIn)
        #expect(auth.userId == guestId)
        let link = transport.requests[0]
        #expect(link.value(forHTTPHeaderField: "Authorization") == "Bearer old-access")
        let body = jsonBody(link)
        #expect(body["provider"] as? String == "apple")
        #expect(body["id_token"] as? String == "apple-jwt")
        #expect(body["nonce"] as? String == "raw")
        #expect(body["link_identity"] as? Bool == true)
        #expect(jsonBody(transport.requests[1])["refresh_token"] as? String == "linked-refresh")
    }

    @Test func appleIDWithItsOwnAccountAsksFirstThenSwitches() async {
        let transport = StubTransport()
        transport.on(
            "POST /auth/v1/token?grant_type=id_token",
            .init(status: 422, body: #"{"code":422,"error_code":"identity_already_exists","msg":"Identity is already linked"}"#),
            .init(status: 200, body: tokenJSON(user: appleUserId, anonymous: false))
        )
        let (auth, _) = makeService(stored: session(), transport: transport)
        let model = SignInModel()
        let credential = AppleCredential(idToken: "apple-jwt", authorizationCode: nil)

        await model.signIn(credential, nonce: "raw", auth: auth)
        #expect(auth.status == .guest)
        #expect(model.phase == .idle)
        guard let conflict = model.conflict else {
            Issue.record("Expected the conflict alert")
            return
        }
        #expect(conflict.credential == credential)

        await model.useExistingAccount(conflict, auth: auth)
        #expect(model.phase == .done)
        #expect(model.conflict == nil)
        #expect(auth.status == .signedIn)
        #expect(auth.userId == appleUserId)
        // The switch signs in with the Apple token alone: no guest token, no link flag.
        let signIn = transport.requests[1]
        #expect(signIn.value(forHTTPHeaderField: "Authorization") == "Bearer anon")
        #expect(jsonBody(signIn)["link_identity"] == nil)
    }

    @Test func failedSignInShowsTheError() async {
        let transport = StubTransport()
        transport.on("POST /auth/v1/token?grant_type=id_token", .init(status: 500, body: "{}"))
        let (auth, _) = makeService(stored: session(), transport: transport)
        let model = SignInModel()
        await model.signIn(AppleCredential(idToken: "t", authorizationCode: nil), nonce: "n", auth: auth)
        #expect(model.phase == .failed)
        #expect(auth.status == .guest)
    }

    @Test func signOutEndsTheSession() async {
        let transport = StubTransport()
        transport.on("POST /auth/v1/logout?scope=local", .init(status: 204, body: ""))
        let (auth, store) = makeService(stored: session(user: appleUserId, anonymous: false), transport: transport)

        await auth.signOut()

        #expect(auth.status == .none)
        #expect(store.load() == nil)
        #expect(transport.routes() == ["POST /auth/v1/logout?scope=local"])
    }

    @Test func signOutOfflineStillClearsTheDevice() async {
        let transport = StubTransport()
        transport.goOffline()
        let (auth, store) = makeService(stored: session(user: appleUserId, anonymous: false), transport: transport)
        await auth.signOut()
        #expect(auth.status == .none)
        #expect(store.load() == nil)
    }

    @Test func deleteAccountSendsTheAppleCode() async throws {
        let transport = StubTransport()
        transport.on("DELETE /functions/v1/me", .init(status: 200, body: #"{"deleted":true,"appleTokenRevoked":true}"#))
        let (auth, store) = makeService(stored: session(user: appleUserId, anonymous: false), transport: transport)

        try await auth.deleteAccount(appleAuthorizationCode: "c0de")

        #expect(auth.status == .none)
        #expect(store.load() == nil)
        let request = transport.requests[0]
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer old-access")
        #expect(jsonBody(request) as? [String: String] == ["appleAuthorizationCode": "c0de"])
    }

    @Test func failedDeletionKeepsTheAccount() async {
        let transport = StubTransport()
        transport.on(
            "DELETE /functions/v1/me",
            .init(status: 500, body: #"{"error":{"code":"INTERNAL","message":"Something went wrong."}}"#)
        )
        let (auth, store) = makeService(stored: session(user: appleUserId, anonymous: false), transport: transport)

        await #expect(throws: APIError.server(status: 500, code: "INTERNAL")) {
            try await auth.deleteAccount(appleAuthorizationCode: nil)
        }
        #expect(auth.status == .signedIn)
        #expect(store.load() != nil)
    }

    @Test func guestResetDeletesServerDataAndSendsNoAppleCode() async {
        let transport = StubTransport()
        transport.on("DELETE /functions/v1/me", .init(status: 200, body: #"{"deleted":true,"appleTokenRevoked":false}"#))
        let (auth, _) = makeService(stored: session(), transport: transport)

        await auth.resetGuest()

        #expect(auth.status == .none)
        #expect(transport.routes() == ["DELETE /functions/v1/me"])
        #expect(jsonBody(transport.requests[0]).isEmpty)
    }

    @Test func guestResetOfflineStillClearsTheDevice() async {
        let transport = StubTransport()
        transport.goOffline()
        let (auth, store) = makeService(stored: session(), transport: transport)
        await auth.resetGuest()
        #expect(auth.status == .none)
        #expect(store.load() == nil)
    }

    @Test func unconfiguredBuildsHideAccounts() async {
        let auth = AuthService(client: nil, api: nil, store: InMemorySessionStore())
        #expect(!auth.isAvailable)
        await auth.start()
        #expect(auth.status == .none)
        await #expect(throws: AuthError.notConfigured) { try await auth.accessToken() }
    }
}

struct AuthSupportTests {
    @Test func nonceHashIsSHA256Hex() {
        #expect(AppleNonce.sha256("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
    }

    @Test func noncesAreRandom() {
        let a = AppleNonce.random()
        #expect(a.count == 32)
        #expect(a != AppleNonce.random())
    }

    @Test func sessionRefreshesShortlyBeforeExpiry() {
        let now = Date(timeIntervalSince1970: 1000)
        #expect(session(expiresAt: now.addingTimeInterval(30)).needsRefresh(at: now))
        #expect(!session(expiresAt: now.addingTimeInterval(600)).needsRefresh(at: now))
    }

    @Test(arguments: [
        "https://abc.supabase.co",
        "https://abc.supabase.co/",
        "https://abc.supabase.co/functions/v1",
        "https://abc.supabase.co/functions/v1/",
    ])
    func supabaseURLsComeFromTheAPIBaseURL(base: String) throws {
        let config = try #require(AppConfig(infoDictionary: [AppConfig.Key.apiBaseURL: base]))
        #expect(config.authURL.absoluteString.hasSuffix("abc.supabase.co/auth/v1"))
        #expect(config.functionsURL.absoluteString.hasSuffix("abc.supabase.co/functions/v1"))
        #expect(!config.authURL.absoluteString.contains("//auth"))
    }
}

@MainActor
struct SessionSparksTests {
    @Test func sparksCallsUseTheAccountToken() async throws {
        let transport = StubTransport()
        transport.on(
            "POST /functions/v1/sparks/claim-daily",
            .init(status: 200, body: #"{"granted":10,"reason":"daily_grant","period":"2026-12-20","alreadyClaimed":false,"balance":38}"#)
        )
        transport.on(
            "GET /functions/v1/sparks",
            .init(status: 200, body: """
            {"balance":38,"allowance":{"kind":"daily","amount":10,"period":"2026-12-20","claimed":true},\
            "entries":[{"id":"e1","delta":10,"reason":"daily_grant","refId":"2026-12-20","createdAt":"2026-12-20T08:00:00Z"}]}
            """)
        )
        let (auth, _) = makeService(stored: session(), transport: transport)
        let api = try #require(auth.sparksAPI())

        let claim = try await api.claimDaily()
        let summary = try await api.fetchSparks()

        #expect(claim.granted == 10)
        #expect(summary.balance == 38)
        #expect(summary.entries.count == 1)
        #expect(transport.requests.allSatisfy { $0.value(forHTTPHeaderField: "Authorization") == "Bearer old-access" })
        #expect(transport.requests.allSatisfy { $0.httpBody == nil })
    }

    @Test func storeRefreshesThroughTheSession() async throws {
        let transport = StubTransport()
        transport.on(
            "POST /functions/v1/sparks/claim-daily",
            .init(status: 200, body: #"{"granted":0,"reason":"daily_grant","period":"2026-12-20","alreadyClaimed":true,"balance":5}"#)
        )
        transport.on(
            "GET /functions/v1/sparks",
            .init(status: 200, body: #"{"balance":5,"allowance":{"kind":"daily","amount":10,"period":"2026-12-20","claimed":true},"entries":[]}"#)
        )
        let (auth, _) = makeService(stored: session(), transport: transport)
        let name = "tests.sparks.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        let store = SparksStore(defaults: defaults, api: auth.sparksAPI())

        await store.refresh()
        #expect(store.balance == 5)

        store.reset()
        #expect(store.balance == nil)
        #expect(SparksStore(defaults: defaults).balance == nil)
        defaults.removePersistentDomain(forName: name)
    }

    @Test func noAPIWithoutConfiguration() {
        #expect(AuthService(client: nil, api: nil, store: InMemorySessionStore()).sparksAPI() == nil)
    }
}

@MainActor
struct SessionProgressTests {
    @Test func syncPostsTheBatchWithTheAccountToken() async throws {
        let transport = StubTransport()
        transport.on(
            "POST /functions/v1/progress/sync",
            .init(status: 200, body: #"{"streak":{"current":1,"longest":1,"lastActiveDate":"2026-12-17","freezes":0},"xp":{"total":60},"sparks":{"balance":10}}"#)
        )
        let (auth, _) = makeService(stored: session(), transport: transport)
        let api = try #require(auth.progressAPI())

        let result = try await api.sync([ProgressEvent(kind: .seenItem(itemId: "h-1"))])

        #expect(result.xp.total == 60)
        let request = try #require(transport.requests.last)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer old-access")
        let body = try #require(request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        #expect((body["events"] as? [Any])?.count == 1)
    }
}
