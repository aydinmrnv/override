import DesignSystem
import SwiftUI

/// Top of Profile (docs/19-screens.md, S38 items 1, 2, and 5): the guest header, the 2x2 stats,
/// and the streak freezes. Shows this device's progress, so it never waits for the network.
struct ProgressOverviewSection: View {
    @Environment(ProgressStore.self) private var progress: ProgressStore?
    @Environment(AuthService.self) private var auth: AuthService?
    /// Opens `SignInPromptView`.
    let onSaveProgress: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isGuest: Bool {
        guard let auth else { return false }
        return auth.isAvailable && !auth.isSignedIn
    }

    var body: some View {
        if let progress {
            Section {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    if isGuest { guestHeader }
                    statRow {
                        currentStreak(progress.streakDays)
                        longestStreak(progress.streak.longest)
                    }
                    statRow {
                        totalXP(progress.totalXP)
                        lessons(progress.completedLessonIds.count)
                    }
                    freezes(progress.streak.freezes)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
    }

    /// Two tiles side by side, or one column at accessibility text sizes.
    private func statRow(@ViewBuilder _ tiles: () -> some View) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        return layout { tiles() }
    }

    private var guestHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Guest")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            SecondaryButton("Save your progress", action: onSaveProgress)
        }
        .padding(.bottom, Spacing.xs)
    }

    private func currentStreak(_ days: Int) -> some View {
        StatTile(
            systemImage: "flame.fill",
            tint: LearnColor.celebration,
            label: Text("Current streak"),
            accessibilityLabel: Text("Current streak, \(days) days")
        ) {
            Text(days, format: .number)
        } detail: {
            EmptyView()
        }
    }

    private func longestStreak(_ days: Int) -> some View {
        StatTile(
            systemImage: "trophy.fill",
            tint: LearnColor.celebration,
            label: Text("Longest streak"),
            accessibilityLabel: Text("Longest streak, \(days) days")
        ) {
            Text(days, format: .number)
        } detail: {
            EmptyView()
        }
    }

    private func totalXP(_ xp: Int) -> some View {
        StatTile(
            systemImage: "star.fill",
            tint: LearnColor.accent,
            label: Text("Total XP"),
            accessibilityLabel: Text("Total XP, \(xp)")
        ) {
            Text(xp, format: .number)
        } detail: {
            EmptyView()
        }
    }

    private func lessons(_ count: Int) -> some View {
        StatTile(
            systemImage: "checkmark.circle.fill",
            tint: LearnColor.success,
            label: Text("Lessons completed"),
            accessibilityLabel: Text("Lessons completed, \(count)")
        ) {
            Text(count, format: .number)
        } detail: {
            EmptyView()
        }
    }

    private func freezes(_ count: Int) -> some View {
        Label {
            Text("\(count) streak freezes ready.")
                .foregroundStyle(LearnColor.textSecondary)
        } icon: {
            Image(systemName: "snowflake")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
        .font(LearnFont.footnote)
        .padding(.top, Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Light") {
    List { ProgressOverviewSection {} }.environment(ProgressStore.preview())
}

#Preview("Dark") {
    List { ProgressOverviewSection {} }
        .environment(ProgressStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    List { ProgressOverviewSection {} }
        .environment(ProgressStore.preview())
        .dynamicTypeSize(.accessibility5)
}
