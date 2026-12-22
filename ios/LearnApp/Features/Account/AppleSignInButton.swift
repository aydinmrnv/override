import AuthenticationServices
import Brand
import DesignSystem
import SwiftUI

/// The system Sign in with Apple button, wired to a `SignInModel`. Follows the color scheme.
struct AppleSignInButton: View {
    let model: SignInModel
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.analytics) private var analytics

    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    /// The system button draws its label to fit its height, so the height follows the text size.
    @ScaledMetric(relativeTo: .headline) private var scaledHeight = Size.appleButtonHeight

    private var height: CGFloat {
        min(max(scaledHeight, Size.appleButtonHeight), Size.appleButtonMaxHeight)
    }

    private var isOffline: Bool { network?.isOnline == false }

    var body: some View {
        VStack(spacing: Spacing.xs) {
            if isOffline { ConnectToSignInNote() }
            button
        }
    }

    private var button: some View {
        SignInWithAppleButton(.continue) { request in
            model.prepare(request)
        } onCompletion: { result in
            guard let auth else { return }
            Task { await model.complete(result, auth: auth) }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .disabled(model.phase == .working || isOffline || auth?.isAvailable != true)
        .opacity(model.phase == .working || isOffline ? Opacity.disabled : 1)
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

/// "Connect to sign in.", shown while offline (S1, S5).
struct ConnectToSignInNote: View {
    var body: some View {
        Text("Connect to sign in.", comment: "Sign in is not possible while offline.")
            .font(LearnFont.callout)
            .foregroundStyle(LearnColor.textSecondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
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
                "Use it? Lessons and XP from this device are added to that account. \(Brand.currencyName) stay behind.",
                comment: "Alert message when the Apple ID already has an account. The argument is Brand.currencyName."
            )
        }
    }
}

#Preview("Light") {
    AppleSignInButton(model: SignInModel()).padding(Spacing.screen)
}

#Preview("Dark, offline") {
    AppleSignInButton(model: SignInModel())
        .padding(Spacing.screen)
        .environment(NetworkMonitor(isOnline: false))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    AppleSignInButton(model: SignInModel()).padding(Spacing.screen).dynamicTypeSize(.accessibility5)
}
