import Foundation

/// The few Supabase Auth (GoTrue) REST calls the app needs. No third-party SDK.
///
/// - Guests: `POST /signup` with an empty body creates an anonymous user.
/// - Sign in with Apple, native: `POST /token?grant_type=id_token` with Apple's identity token
///   and the raw nonce. With `link_identity` and the guest's access token it links Apple to the
///   guest instead (manual linking, `enable_manual_linking` in `backend/supabase/config.toml`),
///   so the user id, progress, and Sparks stay the same.
nonisolated struct AuthClient: Sendable {
    /// `<project>/auth/v1`.
    let authURL: URL
    let anonKey: String
    let transport: any HTTPTransport
    var now: @Sendable () -> Date = { Date() }

    func signUpAnonymously() async throws -> AuthSession {
        try session(from: await post("signup", body: EmptyBody()))
    }

    func refresh(refreshToken: String) async throws -> AuthSession {
        do {
            return try session(from: await post(
                "token", query: "refresh_token", body: RefreshBody(refreshToken: refreshToken)
            ))
        } catch AuthError.server(let status, _) where status == 400 || status == 401 || status == 403 {
            throw AuthError.invalidSession
        }
    }

    /// Signs in to the account that owns this Apple ID (creating one if none does).
    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession {
        try session(from: await post(
            "token", query: "id_token", body: IdTokenBody(idToken: idToken, nonce: nonce, linkIdentity: nil)
        ))
    }

    /// Links this Apple ID to the signed-in guest. Throws `.appleIDHasAccount` when another
    /// account already owns it. Returns the new session when the server sends one.
    func linkApple(idToken: String, nonce: String, accessToken: String) async throws -> AuthSession? {
        let data = try await post(
            "token",
            query: "id_token",
            body: IdTokenBody(idToken: idToken, nonce: nonce, linkIdentity: true),
            bearer: accessToken
        )
        return try? session(from: data)
    }

    /// Ends this device's session on the server. Best effort: never throws.
    func signOut(accessToken: String) async {
        var components = URLComponents(url: authURL.appending(path: "logout"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "scope", value: "local")]
        guard let url = components?.url else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        _ = try? await transport.send(request)
    }

    // MARK: - Requests

    private struct EmptyBody: Encodable {}

    private struct RefreshBody: Encodable {
        let refreshToken: String
    }

    private struct IdTokenBody: Encodable {
        var provider = "apple"
        let idToken: String
        let nonce: String
        let linkIdentity: Bool?
    }

    private func post(
        _ path: String,
        query grantType: String? = nil,
        body: some Encodable,
        bearer: String? = nil
    ) async throws -> Data {
        var components = URLComponents(url: authURL.appending(path: path), resolvingAgainstBaseURL: false)
        if let grantType {
            components?.queryItems = [URLQueryItem(name: "grant_type", value: grantType)]
        }
        guard let url = components?.url else { throw AuthError.notConfigured }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer ?? anonKey)", forHTTPHeaderField: "Authorization")
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(body)

        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.send(request)
        } catch {
            throw AuthError.network
        }
        guard (200..<300).contains(response.statusCode) else {
            let failure = try? Self.decoder.decode(ErrorBody.self, from: data)
            let code = failure?.errorCode ?? failure?.error
            if code == "identity_already_exists" { throw AuthError.appleIDHasAccount }
            throw AuthError.server(status: response.statusCode, code: code)
        }
        return data
    }

    // MARK: - Responses

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    private struct ErrorBody: Decodable {
        let errorCode: String?
        let error: String?
    }

    private struct TokenResponse: Decodable {
        struct User: Decodable {
            let id: String
            let isAnonymous: Bool?
        }

        let accessToken: String
        let refreshToken: String
        let expiresIn: Double?
        let expiresAt: Double?
        let user: User
    }

    private func session(from data: Data) throws -> AuthSession {
        let token: TokenResponse
        do {
            token = try Self.decoder.decode(TokenResponse.self, from: data)
        } catch {
            throw AuthError.server(status: 200, code: "invalid_response")
        }
        let expiresAt = token.expiresAt.map { Date(timeIntervalSince1970: $0) }
            ?? now().addingTimeInterval(token.expiresIn ?? 3600)
        return AuthSession(
            accessToken: token.accessToken,
            refreshToken: token.refreshToken,
            expiresAt: expiresAt,
            userId: token.user.id,
            isAnonymous: token.user.isAnonymous ?? false
        )
    }
}
