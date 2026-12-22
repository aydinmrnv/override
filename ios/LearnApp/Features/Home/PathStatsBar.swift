import Brand
import DesignSystem
import Models
import SwiftUI

/// Streak, Sparks and hearts, pinned under the navigation bar so they stay visible while the
/// path scrolls (docs/19-screens.md, 1.2). The offline note is pinned with them.
///
/// Pinned text stops growing at the first accessibility size, so the path keeps most of the
/// screen. Touch and hold shows a pill in the large content viewer.
struct PathStatsBar: View {
    let onSparks: () -> Void

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            // Wraps to a column when the pills don't fit side by side.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.xs) { pills }
                VStack(alignment: .leading, spacing: Spacing.xs) { pills }
            }
            OfflineBanner(message: Text("You're offline. Lessons still work, and your progress saves on this device."))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.xs)
    }

    @ViewBuilder
    private var pills: some View {
        let streak = progressStore?.streakDays ?? 0
        StatPill(.streak, value: streak, accessibilityLabel: Text("\(streak) day streak"))
            .accessibilityShowsLargeContentViewer {
                Label { Text("\(streak) day streak") } icon: { Image(systemName: "flame.fill") }
            }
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
        .accessibilityShowsLargeContentViewer {
            Label { Text("\(sparks) \(Brand.currencyName(for: sparks))") } icon: { Image(systemName: "bolt.fill") }
        }
        if heartsStore?.hasUnlimitedHearts == true {
            // Paid learners (docs/08-monetization.md).
            StatPill(unlimited: .hearts, accessibilityLabel: Text("Unlimited hearts"))
                .accessibilityShowsLargeContentViewer {
                    Label { Text("Unlimited hearts") } icon: { Image(systemName: "heart.fill") }
                }
        } else {
            // Refreshes each minute so refilled hearts show up.
            TimelineView(.everyMinute) { _ in
                let hearts = heartsStore?.available ?? Hearts.maximum
                StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts"))
                    .accessibilityShowsLargeContentViewer {
                        Label { Text("\(hearts) hearts") } icon: { Image(systemName: "heart.fill") }
                    }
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

#Preview("Largest Dynamic Type") {
    PathStatsBar(onSparks: {})
        .environment(ProgressStore.preview())
        .dynamicTypeSize(.accessibility5)
}
