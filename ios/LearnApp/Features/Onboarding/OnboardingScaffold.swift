import DesignSystem
import SwiftUI

/// Shared layout of an onboarding step: a thin progress bar (no step numbers), scrolling
/// content, and a footer pinned to the bottom so the main button stays reachable at every
/// text size.
struct OnboardingScaffold<Content: View, Footer: View>: View {
    let progress: Double
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(LearnColor.background)
        .safeAreaInset(edge: .top, spacing: 0) {
            OnboardingProgressBar(progress: progress)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: Spacing.xs) { footer }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
                .background(LearnColor.background)
        }
    }
}

/// The thin bar at the top of each onboarding step.
struct OnboardingProgressBar: View {
    let progress: Double

    var body: some View {
        ProgressView(value: progress)
            .tint(LearnColor.accent)
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.xs)
            .accessibilityLabel(Text("Setup progress", comment: "VoiceOver label of the onboarding progress bar."))
    }
}
