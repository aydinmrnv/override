import DesignSystem
import SwiftUI

/// The blue field on top of a reward screen (docs/11-design.md, The look): a mark with the
/// sparkles behind it, the title, and a short line when there is something to add. Lesson
/// complete, the checkpoint result, the streak milestone, and the daily puzzle use it.
struct RewardHero<Mark: View, Detail: View>: View {
    let title: Text
    let isCelebrating: Bool
    @ViewBuilder let mark: Mark
    @ViewBuilder let detail: Detail

    var body: some View {
        VStack(spacing: Spacing.sm) {
            mark
                .background { CelebrationBurst(isActive: isCelebrating) }
            VStack(spacing: Spacing.xxs) {
                title
                    .font(LearnFont.display)
                    .accessibilityAddTraits(.isHeader)
                detail
                    .font(LearnFont.callout)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.lg)
        .frame(maxWidth: .infinity)
        .heroArea()
    }
}

extension View {
    /// Keeps the clock white on blue, also when the page below the `RewardHero` scrolls under it.
    /// For a screen without a navigation bar.
    func heroStatusBar() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear
                .frame(height: 0)
                .background(LearnColor.hero, ignoresSafeAreaEdges: .top)
        }
        .background { LightStatusBar() }
    }
}

/// The ring from the app icon with a symbol in it: one part for each lesson or question.
struct RewardRing: View {
    let done: Int
    let total: Int
    let systemImage: String

    var body: some View {
        ProgressRing(
            done: done, total: total, lineWidth: Size.rewardRingLine,
            color: LearnColor.textOnHero, dotColor: LearnColor.heroMark
        )
        .overlay {
            Image(systemName: systemImage)
                .resizable()
                .scaledToFit()
                .fontWeight(.bold)
                .frame(width: Size.unitRing / 3, height: Size.unitRing / 3)
        }
        .accessibilityHidden(true)
    }
}

private struct RewardHeroPreview: View {
    var body: some View {
        ScrollView {
            RewardHero(title: Text(verbatim: "Lesson complete"), isCelebrating: true) {
                RewardRing(done: 1, total: 2, systemImage: "checkmark")
            } detail: {
                Text(verbatim: "Today: 1 of 2 lessons")
            }
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { RewardHeroPreview() }

#Preview("Dark") { RewardHeroPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { RewardHeroPreview().dynamicTypeSize(.accessibility5) }
