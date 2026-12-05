import DesignSystem
import Models
import SwiftUI

/// The stat tiles on lesson complete (docs/19-screens.md, S29): XP (ticks up, with bonus
/// labels), accuracy, time, and hearts left when hearts are tracked. Tiles sit in a row and
/// stack when the row does not fit (large Dynamic Type). Each tile is one VoiceOver element.
struct LessonCompleteStats: View {
    let summary: LessonCompleteSummary
    /// XP on screen. Animates from 0 to `summary.xp.total` during the celebration.
    let displayedXP: Double

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Spacing.xs) { tiles }
            VStack(spacing: Spacing.xs) { tiles }
        }
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(
            systemImage: "bolt.fill",
            tint: LearnColor.celebration,
            label: Text("XP"),
            accessibilityLabel: Text("\(summary.xp.total) XP earned\(bonusSpeech)")
        ) {
            CountingText(value: displayedXP)
        } detail: {
            if summary.xp.completionBonus > 0 {
                Text("+\(summary.xp.completionBonus) lesson")
            }
            if summary.xp.perfectBonus > 0 {
                Text("+\(summary.xp.perfectBonus) perfect")
            }
        }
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

/// One stat: icon, big value, label, and optional detail lines.
private struct StatTile<Value: View, Detail: View>: View {
    let systemImage: String
    let tint: Color
    let label: Text
    let accessibilityLabel: Text
    @ViewBuilder let value: Value
    @ViewBuilder let detail: Detail

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: systemImage)
                .font(LearnFont.headline)
                .foregroundStyle(tint)
            value
                .font(LearnFont.title)
                .foregroundStyle(LearnColor.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
            label
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
            detail
                .font(LearnFont.caption)
                .foregroundStyle(LearnColor.textSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(Spacing.card)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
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
