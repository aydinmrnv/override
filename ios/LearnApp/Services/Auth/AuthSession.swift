import Foundation

/// A Supabase Auth session as the app keeps it (in the Keychain).
/// Guests have an anonymous session; linking Sign in with Apple keeps the same `userId`.
nonisolated struct AuthSession: Codable, Equatable, Sendable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userId: String
    /// True for guests. False once Sign in with Apple is linked.
    var isAnonymous: Bool

    /// True when the access token expires within `leeway`, so it should be refreshed first.
    func needsRefresh(at now: Date, leeway: TimeInterval = 60) -> Bool {
        expiresAt.timeIntervalSince(now) < leeway
    }
}

/// Everything that can go wrong signing in, linking, or deleting.
nonisolated enum AuthError: Error, Equatable, Sendable {
    /// No API URL or anon key in this build (see `ios/Config`).
    case notConfigured
    /// Offline or the server could not be reached.
    case network
    /// The Apple ID is already linked to another account (S44: "This Apple ID already has progress.").
    case appleIDHasAccount
    /// The refresh token was rejected: the session is gone.
    case invalidSession
    /// Apple returned no identity token.
    case missingAppleToken
    /// Any other server error, with the HTTP status and the server's error code.
    case server(status: Int, code: String?)
}
