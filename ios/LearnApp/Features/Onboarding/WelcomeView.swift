import Brand
import DesignSystem
import SwiftUI

/// S1. One line of promise, then straight to a puzzle (docs/19-screens.md).
///
/// "I already have an account" joins once Sign in with Apple exists (issue #30).
struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(spacing: Spacing.md) {
            ScrollView {
                VStack(spacing: Spacing.md) {
                    Image(systemName: "sparkle.magnifyingglass")
                        .font(.system(.largeTitle))
                        .imageScale(.large)
                        .foregroundStyle(LearnColor.accent)
                        .frame(minHeight: WelcomeMetrics.iconSize)
                        .accessibilityHidden(true)
                    Text(verbatim: Brand.appName)
                        .font(LearnFont.largeTitle)
                        .foregroundStyle(LearnColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("The AI answers. You catch what it made up.", comment: "Onboarding welcome headline.")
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
            PrimaryButton("Start", action: onStart)
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.sm)
        .background(LearnColor.background)
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

enum WelcomeMetrics {
    /// The app mark's height (S1: 64pt).
    static let iconSize: CGFloat = 64
}

#Preview("Light") { NavigationStack { WelcomeView {} } }

#Preview("Dark") { NavigationStack { WelcomeView {} }.preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") {
    NavigationStack { WelcomeView {} }.dynamicTypeSize(.accessibility5)
}
