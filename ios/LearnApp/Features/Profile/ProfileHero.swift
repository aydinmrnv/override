import DesignSystem
import SwiftUI

/// The blue field that leads Profile: the streak, the other stats in one row, and for a guest the
/// button to save them.
struct ProfileHero: View {
    let streakDays: Int
    let longestStreak: Int
    let totalXP: Int
    let lessons: Int
    /// Nil when the learner is signed in.
    var onSaveProgress: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text("\(streakDays) day streak")
                .font(LearnFont.display)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(Text("Current streak, \(streakDays) days"))
                .accessibilityAddTraits(.isHeader)
            stats
            if let onSaveProgress {
                Button(action: onSaveProgress) {
                    Text("Save your progress")
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(HeroButtonStyle())
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.top, Spacing.xs)
        .padding(.bottom, Spacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroArea()
    }

    /// Three columns, or one below the other at accessibility text sizes.
    private var stats: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
        return layout {
            stat(longestStreak, Text("Longest streak"), spoken: Text("Longest streak, \(longestStreak) days"))
            stat(totalXP, Text("Total XP"), spoken: Text("Total XP, \(totalXP)"))
            stat(lessons, Text("Lessons completed"), spoken: Text("Lessons completed, \(lessons)"))
        }
    }

    private func stat(_ value: Int, _ label: Text, spoken: Text) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text(value, format: .number)
                .font(LearnFont.title)
            label
                .font(LearnFont.footnote)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }
}

private struct ProfileHeroPreview: View {
    var body: some View {
        ScrollView {
            ProfileHero(streakDays: 12, longestStreak: 21, totalXP: 1840, lessons: 34) {}
        }
        .background(LearnColor.background)
    }
}

#Preview("Light") { ProfileHeroPreview() }

#Preview("Dark") { ProfileHeroPreview().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { ProfileHeroPreview().dynamicTypeSize(.accessibility5) }
