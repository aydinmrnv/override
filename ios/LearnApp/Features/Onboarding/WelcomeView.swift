import AuthenticationServices
import Brand
import DesignSystem
import SwiftUI

/// S1. One line of promise on a blue screen, then straight to a puzzle (docs/19-screens.md).
/// "I already have an account" signs in with Apple. An account with progress goes straight to
/// the path; one without continues onboarding.
struct WelcomeView: View {
    let onStart: () -> Void
    /// Restores the account's progress or goes on. Throws when that could not be checked.
    var onSignedIn: () async throws -> Void = {}

    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(\.authorizationController) private var authorizationController
    @State private var isSigningIn = false
    @State private var signInFailed = false
    /// "I already have an account" was tapped while offline.
    @State private var showsConnectNote = false
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Height left for the brand block above the pinned buttons.
    @State private var freeHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            // Tighter at accessibility sizes, so the account button shows above Start on small iPhones.
            VStack(spacing: dynamicTypeSize.isAccessibilitySize ? Spacing.xs : Spacing.md) {
                brand
                if dynamicTypeSize.isAccessibilitySize { accountButton }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
            // At least as tall as the free space, so the block sits in the middle of it.
            .frame(maxWidth: .infinity, minHeight: freeHeight)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { freeHeight = $0 }
        // Covers the status bar, so scrolled text never shows behind the clock.
        .safeAreaInset(edge: .top, spacing: 0) {
            Color.clear
                .frame(height: Spacing.xxs)
                .background(LearnColor.hero, ignoresSafeAreaEdges: .top)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Spacing.xs) {
                Button {
                    onboarding?.accountWasDeleted = false
                    onStart()
                } label: {
                    Text("Start")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(HeroButtonStyle())
                .disabled(isSigningIn)
                // At accessibility sizes this scrolls with the text, so only Start is pinned.
                if !dynamicTypeSize.isAccessibilitySize { accountButton }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
            .background(LearnColor.hero)
        }
        .foregroundStyle(LearnColor.textOnHero)
        .background(LearnColor.hero)
        .background { LightStatusBar() }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private var brand: some View {
        if onboarding?.accountWasDeleted == true {
            Text("Your account was deleted.", comment: "Shown once on Welcome after account deletion.")
                .font(LearnFont.callout)
                .onAppear {
                    AccessibilityNotification.Announcement(
                        String(localized: "Your account was deleted.")
                    ).post()
                }
        }
        if !dynamicTypeSize.isAccessibilitySize { AppMark() }
        Text(verbatim: Brand.appName)
            .font(LearnFont.headline)
            .accessibilityAddTraits(.isHeader)
        Text("AI writes the code. You engineer it.", comment: "Onboarding welcome headline.")
            .font(LearnFont.display)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var accountButton: some View {
        if auth?.isAvailable == true {
            if showsConnectNote, network?.isOnline == false {
                Text("Connect to sign in.", comment: "Sign in is not possible while offline.")
                    .font(LearnFont.callout)
            } else if signInFailed {
                Text("That didn't work. Try again.", comment: "Sign in error.")
                    .font(LearnFont.callout)
            }
            Button {
                // Set here, not in the task, so a second tap can't start another sign in.
                isSigningIn = true
                Task { await signIn() }
            } label: {
                Group {
                    if isSigningIn {
                        ProgressView()
                            .tint(LearnColor.textOnHero)
                            .accessibilityLabel(Text("Signing in", comment: "Progress while Sign in with Apple finishes."))
                    } else {
                        Text("I already have an account", comment: "Welcome: signs in with Apple.")
                            .font(LearnFont.button)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            }
            .disabled(isSigningIn)
        }
    }
}

/// The app icon's art, with the corners and the dark backing the Home Screen gives it.
private struct AppMark: View {
    private let shape = RoundedRectangle(cornerRadius: Radius.large, style: .continuous)

    var body: some View {
        Image(.appMark)
            .resizable()
            .scaledToFit()
            .frame(width: WelcomeMetrics.markSize, height: WelcomeMetrics.markSize)
            .background(LearnColor.surfaceElevated)
            .clipShape(shape)
            .overlay { shape.strokeBorder(LearnColor.border, lineWidth: Size.borderWidth) }
            .accessibilityHidden(true)
    }
}

extension WelcomeView {
    /// Returning learner: switch to the Apple ID's account (never link the fresh guest).
    private func signIn() async {
        defer { isSigningIn = false }
        guard let auth else { return }
        showsConnectNote = network?.isOnline == false
        guard !showsConnectNote else { return }
        do {
            let (credential, nonce) = try await SignInModel.requestCredential(using: authorizationController)
            try await auth.switchToAppleAccount(credential, nonce: nonce)
            try await onSignedIn()
            signInFailed = false
        } catch {
            signInFailed = !error.isAppleSignInCancel
        }
    }
}

enum WelcomeMetrics {
    /// The app mark on Welcome.
    static let markSize: CGFloat = 88
    /// Height of the symbol at the top of the later onboarding steps.
    static let iconSize: CGFloat = 64
}

#Preview("Light") { NavigationStack { WelcomeView(onStart: {}) } }

#Preview("Dark") { NavigationStack { WelcomeView(onStart: {}) }.preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    NavigationStack { WelcomeView(onStart: {}) }.dynamicTypeSize(.accessibility5)
}
