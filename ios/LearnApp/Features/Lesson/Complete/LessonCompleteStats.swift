import DesignSystem
import Models
import SwiftUI

/// The stats on lesson complete (docs/19-screens.md, S29): XP across the full width (ticks up,
/// with its bonuses), then accuracy, time, and hearts left (when hearts are tracked) in a row.
/// At accessibility text sizes each one is a compact row. Each is one VoiceOver element.
struct LessonCompleteStats: View {
    let summary: LessonCompleteSummary
    /// XP on screen. Animates from 0 to `summary.xp.total` during the celebration.
    let displayedXP: Double
    /// Turns true when the screen appears: the stats come in one after another.
    let isShown: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: Spacing.xs) {
            xp
                .modifier(StaggeredEntrance(isShown: isShown, order: 0))
            StatTileRow { tiles }
        }
    }

    private var xp: some View {
        // The bonuses share the XP's line when they fit, and go under it when they don't.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: Spacing.sm))
        return layout {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                Image(systemName: "bolt.fill")
                    .font(LearnFont.title)
                    .foregroundStyle(LearnColor.celebration)
                CountingText(value: displayedXP)
                    .font(LearnFont.largeTitle)
                    .foregroundStyle(LearnColor.textPrimary)
                    .monospacedDigit()
                Text("XP")
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.sm) { bonuses }
                VStack(alignment: .leading, spacing: 0) { bonuses }
            }
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
        }
        .padding(.horizontal, Spacing.card)
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity)
        .statTileSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(summary.xp.total) XP earned\(bonusSpeech)"))
    }

    @ViewBuilder
    private var bonuses: some View {
        if summary.xp.completionBonus > 0 {
            Text("+\(summary.xp.completionBonus) lesson")
                .lineLimit(1)
        }
        if summary.xp.perfectBonus > 0 {
            Text("+\(summary.xp.perfectBonus) perfect")
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(
            systemImage: "target",
            tint: LearnColor.success,
            label: Text("Accuracy"),
            accessibilityLabel: Text("Accuracy \(summary.accuracyPercent) percent")
        ) {
            Text("\(summary.accuracyPercent)%")
        } detail: {
            EmptyView()
        }
        .modifier(StaggeredEntrance(isShown: isShown, order: 1))
        StatTile(
            systemImage: "clock.fill",
            tint: LearnColor.accent,
            label: Text("Time"),
            accessibilityLabel: Text("Time \(durationSpeech)")
        ) {
            Text(verbatim: summary.formattedDuration)
        } detail: {
            EmptyView()
        }
        .modifier(StaggeredEntrance(isShown: isShown, order: 2))
        if let hearts = summary.heartsLeft {
            StatTile(
                systemImage: "heart.fill",
                tint: LearnColor.error,
                label: Text("Hearts"),
                accessibilityLabel: Text("\(hearts) hearts left")
            ) {
                Text(hearts, format: .number)
            } detail: {
                EmptyView()
            }
            .modifier(StaggeredEntrance(isShown: isShown, order: 3))
        }
    }

    private var bonusSpeech: String {
        var parts: [String] = []
        if summary.xp.completionBonus > 0 {
            parts.append(String(localized: "\(summary.xp.completionBonus) lesson bonus"))
        }
        if summary.xp.perfectBonus > 0 {
            parts.append(String(localized: "\(summary.xp.perfectBonus) perfect bonus"))
        }
        return parts.isEmpty ? "" : ", " + parts.joined(separator: ", ")
    }

    /// "4 minutes, 12 seconds" for VoiceOver.
    private var durationSpeech: String {
        Duration.seconds(summary.durationSeconds)
            .formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }
}

/// A whole number that ticks up as `value` animates.
struct CountingText: View, Animatable {
    var value: Double

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(Int(value.rounded(.down)), format: .number)
    }
}
