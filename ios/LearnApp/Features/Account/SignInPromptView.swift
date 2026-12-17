import DesignSystem
import SwiftUI

/// S44. Sheet that asks a guest to save their progress (docs/19-screens.md).
/// Entry: Profile "Save your progress", Settings "Sign in with Apple", after the 3rd lesson.
struct SignInPromptView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var auth: AuthService?
    @State private var model = SignInModel()

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                Image(systemName: "icloud.and.arrow.up.fill")
                    .font(.system(.largeTitle))
                    .foregroundStyle(LearnColor.accent)
                    .accessibilityHidden(true)
                Text("Save your progress", comment: "Sign in prompt title.")
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(
                    "Sign in with Apple so your streak, XP, and purchases follow you to any device.",
                    comment: "Sign in prompt body."
                )
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textSecondary)
                if model.phase == .failed {
                    Text("That didn't work. Try again.", comment: "Sign in error.")
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.error)
                }
                AppleSignInButton(model: model)
                Button { dismiss() } label: {
                    Text("Not now", comment: "Closes the sign in prompt.")
                        .font(LearnFont.button)
                        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                }
                .foregroundStyle(LearnColor.accent)
            }
            .multilineTextAlignment(.center)
            .padding(Spacing.screen)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(LearnColor.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .signInConflictAlert(model, auth: auth)
        .onChange(of: model.phase) { _, phase in
            if phase == .done { dismiss() }
        }
    }
}

#Preview("Light") { Text(verbatim: "Profile").sheet(isPresented: .constant(true)) { SignInPromptView() } }

#Preview("Dark") {
    Text(verbatim: "Profile").sheet(isPresented: .constant(true)) { SignInPromptView() }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    Text(verbatim: "Profile").sheet(isPresented: .constant(true)) { SignInPromptView() }
        .dynamicTypeSize(.accessibility5)
}
