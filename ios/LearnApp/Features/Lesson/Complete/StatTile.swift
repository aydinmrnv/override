import DesignSystem
import SwiftUI

/// Stat tiles side by side with equal heights, or stacked as compact rows at accessibility
/// text sizes.
struct StatTileRow<Content: View>: View {
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        // The fixed height is the tallest tile's; every tile then fills it.
        layout { content }
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One stat: icon, big value, label, and optional detail lines, as one VoiceOver element. A
/// tile, or a compact row (label leading, value trailing) at accessibility text sizes. Used by
/// lesson complete, the checkpoint result, and the streak milestone.
struct StatTile<Value: View, Detail: View>: View {
    let systemImage: String
    let tint: Color
    let label: Text
    let accessibilityLabel: Text
    @ViewBuilder let value: Value
    @ViewBuilder let detail: Detail

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize { row } else { tile }
        }
        .padding(Spacing.card)
        .statTileSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var tile: some View {
        VStack(spacing: Spacing.xxs) {
            icon
            styledValue
            styledLabel
                // Never breaks a word: shrinks a little on narrow phones instead.
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            styledDetail
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var row: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.xs) {
                    icon
                    styledLabel
                    Spacer(minLength: Spacing.xs)
                    styledValue
                }
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    HStack(spacing: Spacing.xs) {
                        icon
                        styledLabel
                    }
                    styledValue
                }
            }
            styledDetail
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var icon: some View {
        Image(systemName: systemImage)
            .font(LearnFont.headline)
            .foregroundStyle(tint)
    }

    private var styledValue: some View {
        value
            .font(LearnFont.title)
            .foregroundStyle(LearnColor.textPrimary)
            .monospacedDigit()
            .lineLimit(1)
    }

    private var styledLabel: some View {
        label
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
    }

    private var styledDetail: some View {
        detail
            .font(LearnFont.caption)
            .foregroundStyle(LearnColor.textSecondary)
    }
}

extension View {
    /// The card behind a stat.
    func statTileSurface() -> some View {
        background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                    .strokeBorder(LearnColor.border, lineWidth: Size.borderWidth)
            )
    }
}
