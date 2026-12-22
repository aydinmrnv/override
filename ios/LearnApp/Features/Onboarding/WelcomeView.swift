import AuthenticationServices
import Brand
import DesignSystem
import SwiftUI

/// S1. One line of promise, then straight to a puzzle (docs/19-screens.md).
/// "I already have an account" signs in with Apple, then onboarding continues.
struct WelcomeView: View {
    let onStart: () -> Void
    var onSignedIn: () -> Void = {}

    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(\.authorizationController) private var authorizationController
    @State private var isSigningIn = false
    @State private var signInFailed = false

    var body: some View {
        VStack(spacing: Spacing.md) {
            ScrollView {
                VStack(spacing: Spacing.md) {
                    if onboarding?.accountWasDeleted == true {
                        Text("Your account was deleted.", comment: "Shown once on Welcome after account deletion.")
                            .font(LearnFont.callout)
                            .foregroundStyle(LearnColor.textPrimary)
                            .onAppear {
                                AccessibilityNotification.Announcement(
                                    String(localized: "Your account was deleted.")
                                ).post()
                            }
                    }
                    Image(systemName: "hammer.fill")
                        .font(.system(.largeTitle))
                        .imageScale(.large)
                        .foregroundStyle(LearnColor.accent)
                        .frame(minHeight: WelcomeMetrics.iconSize)
                        .accessibilityHidden(true)
                    Text(verbatim: Brand.appName)
                        .font(LearnFont.largeTitle)
                        .foregroundStyle(LearnColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("AI writes the code. You engineer it.", comment: "Onboarding welcome headline.")
                        .font(LearnFont.title)
                        .foregroundStyle(LearnColor.textPrimary)
                    Text(verbatim: Brand.tagline)
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.xl)
            }
            .scrollBounceBehavior(.basedOnSize)
            PrimaryButton("Start") {
                onboarding?.accountWasDeleted = false
                onStart()
            }
            if auth?.isAvailable == true {
                if signInFailed {
                    Text("That didn't work. Try again.", comment: "Sign in error.")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.error)
                }
                Button {
                    Task { await signIn() }
                } label: {
                    Text("I already have an account", comment: "Welcome: signs in with Apple.")
                        .font(LearnFont.button)
                        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                }
                .foregroundStyle(LearnColor.accent)
                .disabled(isSigningIn)
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.sm)
        .background(LearnColor.background)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

extension WelcomeView {
    /// Returning learner: switch to the Apple ID's account (never link the fresh guest).
    private func signIn() async {
        guard let auth else { return }
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            let (credential, nonce) = try await SignInModel.requestCredential(using: authorizationController)
            try await auth.switchToAppleAccount(credential, nonce: nonce)
            signInFailed = false
            onSignedIn()
        } catch {
            signInFailed = !error.isAppleSignInCancel
        }
    }
}

enum WelcomeMetrics {
    /// The app mark's height (S1: 64pt).
    static let iconSize: CGFloat = 64
}

#Preview("Light") { NavigationStack { WelcomeView(onStart: {}) } }

#Preview("Dark") { NavigationStack { WelcomeView(onStart: {}) }.preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    NavigationStack { WelcomeView(onStart: {}) }.dynamicTypeSize(.accessibility5)
}
