import AuthenticationServices
import DesignSystem
import SwiftUI

/// The system Sign in with Apple button, wired to a `SignInModel`. Follows the color scheme.
struct AppleSignInButton: View {
    let model: SignInModel
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.analytics) private var analytics

    var body: some View {
        SignInWithAppleButton(.continue) { request in
            model.prepare(request)
        } onCompletion: { result in
            guard let auth else { return }
            Task { await model.complete(result, auth: auth) }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: Size.appleButtonHeight)
        .clipShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .disabled(model.phase == .working || auth?.isAvailable != true)
        .opacity(model.phase == .working ? Opacity.disabled : 1)
        .overlay {
            if model.phase == .working {
                ProgressView()
                    .accessibilityLabel(Text("Signing in", comment: "Progress while Sign in with Apple finishes."))
            }
        }
        .onChange(of: model.phase) { _, phase in
            if phase == .done { analytics.track(.signIn(method: "apple")) }
        }
    }
}

extension View {
    /// S44: "This Apple ID already has progress." with "Use that progress" and "Cancel".
    func signInConflictAlert(_ model: SignInModel, auth: AuthService?) -> some View {
        alert(
            Text("This Apple ID already has progress.", comment: "Alert when the Apple ID already has an account."),
            isPresented: Binding(
                get: { model.conflict != nil },
                set: { if !$0 { model.conflict = nil } }
            ),
            presenting: model.conflict
        ) { conflict in
            Button {
                guard let auth else { return }
                Task { await model.useExistingAccount(conflict, auth: auth) }
            } label: {
                Text("Use that progress", comment: "Switches to the Apple ID's existing account.")
            }
            Button(role: .cancel) {} label: {
                Text("Cancel", comment: "Generic cancel button.")
            }
        } message: { _ in
            Text(
                "Switch to it? Progress from this device stays here until it syncs.",
                comment: "Alert message when the Apple ID already has an account."
            )
        }
    }
}
