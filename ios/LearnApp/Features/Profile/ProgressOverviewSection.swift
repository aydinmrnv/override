import DesignSystem
import SwiftUI

/// Top of Profile (docs/19-screens.md, S38 item 1): the streak and the other stats on the blue
/// field. Shows this device's progress, so it never waits for the network.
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
            } header: {
                // A header, because the List rounds and insets its rows.
                ProfileHero(
                    streakDays: progress.streakDays,
                    longestStreak: progress.streak.longest,
                    totalXP: progress.totalXP,
                    lessons: progress.completedLessonIds.count,
                    onSaveProgress: isGuest ? onSaveProgress : nil
                )
                .textCase(nil)
                .listRowInsets(EdgeInsets())
            }
            .listSectionMargins(.horizontal, 0)
        }
    }
}

/// The streak calendar with the streak freezes (docs/19-screens.md, S38 items 2 and 3).
struct StreakSection: View {
    @Environment(ProgressStore.self) private var progress: ProgressStore?

    var body: some View {
        if let progress {
            Section {
                StreakCalendar(
                    today: progress.today,
                    practiceDays: progress.practiceDays,
                    frozenDays: Set(progress.streak.frozenDays)
                )
                freezes(progress.streak.freezes)
            } header: {
                Text("Streak calendar")
            }
            .listRowBackground(LearnColor.surface)
        }
    }

    private func freezes(_ count: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: "snowflake")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
            Text("\(count) streak freezes ready.")
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(LearnFont.body)
    }
}

#Preview("Light") {
    List { ProgressOverviewSection {}; StreakSection() }.environment(ProgressStore.preview())
}

#Preview("Dark") {
    List { ProgressOverviewSection {}; StreakSection() }
        .environment(ProgressStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    List { ProgressOverviewSection {}; StreakSection() }
        .environment(ProgressStore.preview())
        .dynamicTypeSize(.accessibility5)
}
