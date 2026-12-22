import Brand
import DesignSystem
import Models
import SwiftUI

/// Streak, Sparks and hearts, pinned under the navigation bar so they stay visible while the
/// path scrolls (docs/19-screens.md, 1.2). The offline note is pinned with them.
///
/// At accessibility text sizes the note would fill half the screen, so only an offline symbol is
/// pinned, and `HomeView` puts the note itself at the top of the path.
struct PathStatsBar: View {
    static let offlineMessage: LocalizedStringResource = "You're offline. Lessons still work, and your progress saves on this device."

    let onSparks: () -> Void

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @Environment(NetworkMonitor.self) private var network: NetworkMonitor?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            // Wraps to more rows when the pills don't fit side by side.
            FlowLayout {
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
        .padding(.vertical, Spacing.xs)
    }

    private var offlineSymbol: some View {
        Image(systemName: "wifi.slash")
            .font(LearnFont.headline)
            .foregroundStyle(LearnColor.textSecondary)
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: Size.minTouchTarget)
            .accessibilityLabel(Text(Self.offlineMessage))
    }

    @ViewBuilder
    private var pills: some View {
        let streak = progressStore?.streakDays ?? 0
        StatPill(.streak, value: streak, accessibilityLabel: Text("\(streak) day streak"))
        let sparks = sparksStore?.balance ?? 0
        // Opens the Spark store (S41).
        Button(action: onSparks) {
            StatPill(
                .sparks,
                value: sparks,
                accessibilityLabel: Text("\(sparks) \(Brand.currencyName(for: sparks))")
            )
            .frame(minHeight: Size.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens the \(Brand.currencyName) store"))
        if heartsStore?.hasUnlimitedHearts == true {
            // Paid learners (docs/08-monetization.md).
            StatPill(unlimited: .hearts, accessibilityLabel: Text("Unlimited hearts"))
        } else {
            // Refreshes each minute so refilled hearts show up.
            TimelineView(.everyMinute) { _ in
                let hearts = heartsStore?.available ?? Hearts.maximum
                StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts"))
            }
        }
    }
}

#Preview("Light, offline") {
    PathStatsBar(onSparks: {})
        .environment(HeartsStore(defaults: UserDefaults()))
        .environment(ProgressStore.preview())
        .environment(NetworkMonitor(isOnline: false))
}

#Preview("Dark, paid") {
    PathStatsBar(onSparks: {})
        .environment(HeartsStore(defaults: UserDefaults(), hasUnlimitedHearts: true))
        .environment(ProgressStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type, offline") {
    PathStatsBar(onSparks: {})
        .environment(ProgressStore.preview())
        .environment(NetworkMonitor(isOnline: false))
        .dynamicTypeSize(.accessibility5)
}
