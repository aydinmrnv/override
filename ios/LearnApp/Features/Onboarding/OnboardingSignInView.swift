import DesignSystem
import SwiftUI

/// S5. Save progress: Sign in with Apple, or continue as a guest (docs/19-screens.md).
struct OnboardingSignInView: View {
    let progress: Double
    let onContinue: () -> Void

    @Environment(AuthService.self) private var auth: AuthService?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var model = SignInModel()

    var body: some View {
        OnboardingScaffold(progress: progress) {
            VStack(spacing: Spacing.md) {
                if !dynamicTypeSize.isAccessibilitySize {
                    Image(systemName: "icloud.and.arrow.up.fill")
                        .font(.system(.largeTitle))
                        .imageScale(.large)
                        .foregroundStyle(LearnColor.accent)
                        .frame(minHeight: WelcomeMetrics.iconSize)
                        .accessibilityHidden(true)
                }
                Text("Save your progress", comment: "Sign in prompt title.")
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    "Sign in with Apple to keep your streak and progress on every device.",
                    comment: "Onboarding sign in body (S5)."
                )
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                if model.phase == .failed {
                    Text("That didn't work. Try again or continue as guest.", comment: "Onboarding sign in error (S5).")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.error)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.xl)
        } footer: {
            AppleSignInButton(model: model)
        } secondary: {
            Button(action: onContinue) {
                Text("Continue as guest", comment: "Skips Sign in with Apple in onboarding.")
                    .font(LearnFont.button)
                    .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            }
            .foregroundStyle(LearnColor.accent)
            .disabled(model.phase == .working)
        }
        .signInConflictAlert(model, auth: auth)
        .onChange(of: model.phase) { _, phase in
            if phase == .done { onContinue() }
        }
    }
}

#Preview("Light") { NavigationStack { OnboardingSignInView(progress: 1) {} } }

#Preview("Dark") {
    NavigationStack { OnboardingSignInView(progress: 1) {} }.preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    NavigationStack { OnboardingSignInView(progress: 1) {} }.dynamicTypeSize(.accessibility5)
}
