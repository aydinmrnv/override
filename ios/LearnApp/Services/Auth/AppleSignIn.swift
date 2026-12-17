import AuthenticationServices
import CryptoKit
import Foundation

/// The nonce for a Sign in with Apple request: Apple gets the SHA-256 hash, Supabase gets the
/// raw value and checks that it hashes to the one inside the identity token.
nonisolated enum AppleNonce {
    private static let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")

    static func random(length: Int = 32) -> String {
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in charset.randomElement(using: &generator) ?? "0" })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// What the app keeps from an Apple ID credential.
nonisolated struct AppleCredential: Equatable, Sendable {
    let idToken: String
    /// Short-lived code the server trades for a token to revoke at account deletion.
    let authorizationCode: String?

    init(idToken: String, authorizationCode: String?) {
        self.idToken = idToken
        self.authorizationCode = authorizationCode
    }

    init(_ credential: ASAuthorizationAppleIDCredential) throws {
        guard let tokenData = credential.identityToken,
              let token = String(data: tokenData, encoding: .utf8)
        else { throw AuthError.missingAppleToken }
        idToken = token
        authorizationCode = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
    }
}

extension ASAuthorizationAppleIDRequest {
    /// No name or email: the app needs neither (docs/17-operations.md, privacy).
    func configure(nonce: String) {
        requestedScopes = []
        self.nonce = AppleNonce.sha256(nonce)
    }
}

extension Error {
    /// True when the learner closed the Apple sheet.
    var isAppleSignInCancel: Bool {
        (self as? ASAuthorizationError)?.code == .canceled
    }
}
