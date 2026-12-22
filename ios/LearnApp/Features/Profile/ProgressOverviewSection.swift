import DesignSystem
import SwiftUI

/// Top of Profile (docs/19-screens.md, S38 items 1, 2, 3, and 5): the guest header, the 2x2
/// stats, the streak freezes, and the streak calendar. Shows this device's progress, so it never
/// waits for the network.
struct ProgressOverviewSection: View {
    @Environment(ProgressStore.self) private var progress: ProgressStore?
    @Environment(AuthService.self) private var auth: AuthService?
    /// Opens `SignInPromptView`.
    let onSaveProgress: () -> Void

    private var isGuest: Bool {
        guard let auth else { return false }
        return auth.isAvailable && !auth.isSignedIn
    }

    var body: some View {
        if let progress {
            Section {
                if isGuest { guestHeader }
                VStack(spacing: Spacing.xs) {
                    StatTileRow {
                        currentStreak(progress.streakDays)
                        longestStreak(progress.streak.longest)
                    }
                    StatTileRow {
                        totalXP(progress.totalXP)
                        lessons(progress.completedLessonIds.count)
                    }
                }
                // The List rounds the section's corners, which would cut into the first tile.
                .padding(.top, isGuest ? 0 : Spacing.xs)
                freezes(progress.streak.freezes)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            Section {
                StreakCalendar(
                    today: progress.today,
                    practiceDays: progress.practiceDays,
                    frozenDays: Set(progress.streak.frozenDays)
                )
            } header: {
                Text("Streak calendar")
            }
            .listRowBackground(LearnColor.surface)
        }
    }

    private var guestHeader: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Guest")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                // Clear of the section's rounded corner, in line with the other section headers.
                .padding(.horizontal, Spacing.sm)
                .padding(.top, Spacing.xs)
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
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: "snowflake")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text("\(count) streak freezes ready.")
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(LearnFont.footnote)
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, Spacing.xs)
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
