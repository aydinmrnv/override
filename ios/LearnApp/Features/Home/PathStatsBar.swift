import Brand
import DesignSystem
import Models
import SwiftUI

/// Streak, Sparks and hearts on blue, pinned under the navigation bar so they stay visible while
/// the path scrolls (docs/19-screens.md, 1.2). The offline note is pinned with them.
///
/// At accessibility text sizes the note would fill half the screen, so only an offline symbol is
/// pinned, and `HomeView` puts the note itself at the top of the path.
struct PathStatsBar: View {
    static let offlineMessage: LocalizedStringResource = "You're offline. Lessons still work, and your progress saves on this device."

    let onStreak: () -> Void
    let onSparks: () -> Void
    let onHearts: () -> Void

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            // Wraps to more rows when the pills don't fit side by side.
            FlowLayout(spacing: Spacing.sm) {
                pills
                if dynamicTypeSize.isAccessibilitySize, network?.isOnline == false {
                    offlineSymbol
                }
            }
            if !dynamicTypeSize.isAccessibilitySize {
                OfflineBanner(message: Text(Self.offlineMessage))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.screen)
        .padding(.bottom, Spacing.xs)
        .statPillOnHero()
        .background(LearnColor.hero)
    }

    private var offlineSymbol: some View {
        Image(systemName: "wifi.slash")
            .font(LearnFont.headline)
            .foregroundStyle(LearnColor.textOnHero)
            .frame(minHeight: Size.minTouchTarget)
            .accessibilityLabel(Text(Self.offlineMessage))
    }

    @ViewBuilder
    private var pills: some View {
        let streak = progressStore?.streakDays ?? 0
        // Opens the streak sheet (S10).
        pillButton(Text("\(streak) day streak"), hint: Text("Shows your streak"), action: onStreak) {
            StatPill(.streak, value: streak, accessibilityLabel: Text("\(streak) day streak"))
        }
        let sparks = sparksStore?.balance ?? 0
        let sparksLabel = Text("\(sparks) \(Brand.currencyName(for: sparks))")
        // Opens the Spark store (S41).
        pillButton(sparksLabel, hint: Text("Opens the \(Brand.currencyName) store"), action: onSparks) {
            StatPill(.sparks, value: sparks, accessibilityLabel: sparksLabel)
        }
        // Opens the hearts sheet (S11).
        if heartsStore?.hasUnlimitedHearts == true {
            // Paid learners (docs/08-monetization.md).
            pillButton(Text("Unlimited hearts"), hint: Text("Shows your hearts"), action: onHearts) {
                StatPill(unlimited: .hearts, accessibilityLabel: Text("Unlimited hearts"))
            }
        } else {
            // Refreshes each minute so refilled hearts show up.
            TimelineView(.everyMinute) { _ in
                let hearts = heartsStore?.available ?? Hearts.maximum
                pillButton(Text("\(hearts) hearts"), hint: Text("Shows your hearts"), action: onHearts) {
                    StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts"))
                }
            }
        }
    }

    private func pillButton(
        _ label: Text,
        hint: Text,
        action: @escaping () -> Void,
        @ViewBuilder pill: () -> some View
    ) -> some View {
        Button(action: action) {
            pill()
                .frame(minHeight: Size.minTouchTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

#Preview("Light, offline") {
    PathStatsBar(onStreak: {}, onSparks: {}, onHearts: {})
        .environment(HeartsStore(defaults: UserDefaults()))
        .environment(ProgressStore.preview())
        .environment(NetworkMonitor(isOnline: false))
}

#Preview("Dark, paid") {
    PathStatsBar(onStreak: {}, onSparks: {}, onHearts: {})
        .environment(HeartsStore(defaults: UserDefaults(), hasUnlimitedHearts: true))
        .environment(ProgressStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type, offline") {
    PathStatsBar(onStreak: {}, onSparks: {}, onHearts: {})
        .environment(ProgressStore.preview())
        .environment(NetworkMonitor(isOnline: false))
        .dynamicTypeSize(.accessibility5)
}
