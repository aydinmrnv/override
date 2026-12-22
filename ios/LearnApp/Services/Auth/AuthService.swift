import Foundation
import Models
import Observation

/// The learner's account (docs/09-architecture.md, Auth). Injected through
/// `@Environment(AuthService.self)`.
///
/// Every install starts as a guest: an anonymous Supabase user created on first launch.
/// Sign in with Apple links to that same user, so progress, Sparks, and the RevenueCat app
/// user id carry over. Works offline: without a session the app runs locally and the guest
/// is created on the next launch or call that needs the server.
@Observable
final class AuthService {
    enum Status: Equatable, Sendable {
        /// No session yet (first launch offline, or after sign out).
        case none
        case guest
        case signedIn
    }

    private(set) var status: Status
    private(set) var userId: String?

    @ObservationIgnored private var session: AuthSession?
    @ObservationIgnored private let client: AuthClient?
    @ObservationIgnored private let api: APIClient?
    @ObservationIgnored private let store: any SessionStore
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var refreshTask: Task<AuthSession, any Error>?
    @ObservationIgnored private var startTask: Task<Void, Never>?

    init(client: AuthClient?, api: APIClient?, store: any SessionStore, now: @escaping () -> Date = Date.init) {
        self.client = client
        self.api = api
        self.store = store
        self.now = now
        let stored = store.load()
        session = stored
        status = Self.status(for: stored)
        userId = stored?.userId
    }

    /// The app's instance: Keychain storage, URLSession, values from `AppConfig`.
    static func live(config: AppConfig? = .load()) -> AuthService {
        let store = KeychainSessionStore()
        guard let config, !config.supabaseAnonKey.isEmpty else {
            return AuthService(client: nil, api: nil, store: store)
        }
        let transport = URLSessionTransport()
        return AuthService(
            client: AuthClient(authURL: config.authURL, anonKey: config.supabaseAnonKey, transport: transport),
            api: APIClient(functionsURL: config.functionsURL, anonKey: config.supabaseAnonKey, transport: transport),
            store: store
        )
    }

    /// False in builds without an API URL and anon key: account features are hidden.
    var isAvailable: Bool { client != nil }

    var isSignedIn: Bool { status == .signedIn }

    /// Creates the guest session if there is none. Safe to call on every launch; errors
    /// (offline) are ignored and retried next time.
    func start() async {
        if let startTask {
            await startTask.value
            return
        }
        guard session == nil, let client else { return }
        let task = Task {
            if let guest = try? await client.signUpAnonymously(), session == nil {
                setSession(guest)
            }
        }
        startTask = task
        await task.value
        startTask = nil
    }

    /// The `PATCH /me` call with this account's token, or nil in builds without an API.
    func profileAPI() -> (any ProfileAPI)? {
        guard let api else { return nil }
        return SessionProfileAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// The `POST /ai/plan` call with this account's token, or nil in builds without an API.
    func planAPI() -> (any PlanAPI)? {
        guard let api else { return nil }
        return SessionPlanAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// A valid access token for the product API, refreshing or creating the guest as needed.
    func accessToken() async throws -> String {
        guard let client else { throw AuthError.notConfigured }
        guard let current = session else {
            let guest = try await client.signUpAnonymously()
            setSession(guest)
            return guest.accessToken
        }
        guard current.needsRefresh(at: now()) else { return current.accessToken }
        if let refreshTask {
            return try await refreshTask.value.accessToken
        }
        let task = Task { try await client.refresh(refreshToken: current.refreshToken) }
        refreshTask = task
        defer { refreshTask = nil }
        do {
            let refreshed = try await task.value
            setSession(refreshed)
            return refreshed.accessToken
        } catch AuthError.invalidSession {
            setSession(nil)
            throw AuthError.invalidSession
        }
    }

    /// Sign in with Apple. A guest is linked in place (same user id, nothing lost). Throws
    /// `.appleIDHasAccount` when the Apple ID already has its own account: the caller asks
    /// before calling `switchToAppleAccount`.
    func signInWithApple(_ credential: AppleCredential, nonce: String) async throws {
        guard let client else { throw AuthError.notConfigured }
        guard status == .guest else {
            try await switchToAppleAccount(credential, nonce: nonce)
            return
        }
        let token = try await accessToken()
        let linked = try await client.linkApple(idToken: credential.idToken, nonce: nonce, accessToken: token)
        // Refresh so the new access token no longer carries the anonymous claim.
        let refreshToken = linked?.refreshToken ?? session?.refreshToken ?? ""
        let fresh = (try? await client.refresh(refreshToken: refreshToken)) ?? linked
        guard let fresh else { throw AuthError.server(status: 200, code: "invalid_response") }
        setSession(fresh)
    }

    /// Leaves the guest and signs in to the Apple ID's existing account ("Use that progress").
    /// What the guest already synced moves into that account (`POST /progress/merge-guest`,
    /// issue #212); a failed merge never blocks the switch, the guest just stays on the server.
    func switchToAppleAccount(_ credential: AppleCredential, nonce: String) async throws {
        guard let client else { throw AuthError.notConfigured }
        let guestToken = status == .guest ? try? await accessToken() : nil
        setSession(try await client.signInWithApple(idToken: credential.idToken, nonce: nonce))
        if let guestToken, let api, let token = try? await accessToken() {
            _ = try? await api.mergeGuest(guestAccessToken: guestToken, accessToken: token)
        }
    }

    /// The Spark calls with this account's token, or nil in builds without an API.
    func sparksAPI() -> (any SparksAPI)? {
        guard let api else { return nil }
        return SessionSparksAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// The public founding count, available whenever the API is configured (no session needed).
    func foundingAPI() -> (any FoundingAPI)? {
        api.map { PublicFoundingAPI(api: $0) }
    }

    func liveAIAPI() -> (any LiveAIAPI)? {
        guard let api else { return nil }
        return SessionLiveAIAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// The progress sync call with this account's token, or nil in builds without an API.
    func progressAPI() -> (any ProgressAPI)? {
        guard let api else { return nil }
        return SessionProgressAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// The signed-in account's progress, or `nil` when it has none (or the server is older than
    /// this call). Throws when it could not be read, so nobody starts over by accident.
    func fetchProgress() async throws -> ProgressSnapshot? {
        guard let api else { return nil }
        do {
            let snapshot = try await api.getProgress(accessToken: accessToken())
            return snapshot.lessons.isEmpty ? nil : snapshot
        } catch APIError.server(status: _, code: "NOT_FOUND") {
            return nil
        }
    }

    /// The plan saved on the account, or `nil` when it has none or it can't be read.
    func fetchPlan() async -> LearningPlan? {
        guard let api, let token = try? await accessToken() else { return nil }
        return try? await api.getMyPlan(accessToken: token)
    }

    /// The Daily Catch calls with this account's token, or nil in builds without an API.
    func dailyCatchAPI() -> (any DailyCatchAPI)? {
        guard let api else { return nil }
        return SessionDailyCatchAPI(api: api) { [self] in try await self.accessToken() }
    }

    /// Ends the session on this device. The account and its progress stay on the server.
    func signOut() async {
        if let client, let token = session?.accessToken {
            await client.signOut(accessToken: token)
        }
        setSession(nil)
    }

    /// `DELETE /me`, then forgets the session. Signed-in learners pass the authorization code
    /// from a fresh Apple prompt so the server can revoke the Apple token.
    func deleteAccount(appleAuthorizationCode: String?) async throws {
        guard let api else { throw AuthError.notConfigured }
        let token = try await accessToken()
        _ = try await api.deleteMe(accessToken: token, appleAuthorizationCode: appleAuthorizationCode)
        setSession(nil)
    }

    /// Guest "Reset progress": deletes the guest's server data when online, then forgets the
    /// session either way. Never throws: the reset is about this device.
    func resetGuest() async {
        if status == .guest, let api, let token = try? await accessToken() {
            _ = try? await api.deleteMe(accessToken: token, appleAuthorizationCode: nil)
        }
        setSession(nil)
    }

    private func setSession(_ new: AuthSession?) {
        session = new
        store.save(new)
        status = Self.status(for: new)
        userId = new?.userId
    }

    private static func status(for session: AuthSession?) -> Status {
        guard let session else { return .none }
        return session.isAnonymous ? .guest : .signedIn
    }
}
