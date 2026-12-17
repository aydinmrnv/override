import AuthenticationServices
import Observation
import SwiftUI

/// Drives one Sign in with Apple attempt (S5, S44, and Welcome's "I already have an account").
@Observable
final class SignInModel {
    enum Phase: Equatable {
        case idle, working, failed, done
    }

    /// An Apple ID that already has its own account, waiting for the learner to choose.
    struct Conflict: Equatable {
        let credential: AppleCredential
        let nonce: String
    }

    private(set) var phase: Phase = .idle
    /// Non-nil shows "This Apple ID already has progress." (S44).
    var conflict: Conflict?

    @ObservationIgnored private var nonce = AppleNonce.random()

    /// Called by `SignInWithAppleButton` before the sheet opens.
    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        nonce = AppleNonce.random()
        request.configure(nonce: nonce)
    }

    /// Called by `SignInWithAppleButton` when the sheet closes.
    func complete(_ result: Result<ASAuthorization, any Error>, auth: AuthService) async {
        switch result {
        case .failure(let error):
            phase = error.isAppleSignInCancel ? .idle : .failed
        case .success(let authorization):
            guard let apple = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let credential = try? AppleCredential(apple)
            else {
                phase = .failed
                return
            }
            await signIn(credential, nonce: nonce, auth: auth)
        }
    }

    /// Links a guest (or signs in when there is no guest). A conflict waits for the learner.
    func signIn(_ credential: AppleCredential, nonce: String, auth: AuthService) async {
        phase = .working
        do {
            try await auth.signInWithApple(credential, nonce: nonce)
            phase = .done
        } catch AuthError.appleIDHasAccount {
            conflict = Conflict(credential: credential, nonce: nonce)
            phase = .idle
        } catch {
            phase = .failed
        }
    }

    /// "Use that progress": switch to the Apple ID's account.
    func useExistingAccount(_ conflict: Conflict, auth: AuthService) async {
        self.conflict = nil
        phase = .working
        do {
            try await auth.switchToAppleAccount(conflict.credential, nonce: conflict.nonce)
            phase = .done
        } catch {
            phase = .failed
        }
    }

    /// Shows the Apple sheet without the system button, for "I already have an account"
    /// and the re-authentication before account deletion.
    static func requestCredential(using controller: AuthorizationController) async throws -> (AppleCredential, String) {
        let nonce = AppleNonce.random()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.configure(nonce: nonce)
        let result = try await controller.performRequest(request)
        guard case .appleID(let apple) = result else { throw AuthError.missingAppleToken }
        return (try AppleCredential(apple), nonce)
    }
}
