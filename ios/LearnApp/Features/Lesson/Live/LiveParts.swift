import Brand
import DesignSystem
import Models
import SwiftUI

/// The small note on a live step playing its saved version (docs/19-screens.md, "Live AI
/// rules"): info icon and footnote text. Never a banner, never a modal.
struct FallbackNote: View {
    let reason: LiveFallbackReason

    var body: some View {
        Label {
            message
        } icon: {
            Image(systemName: "info.circle")
                .accessibilityHidden(true)
        }
        .font(LearnFont.footnote)
        .foregroundStyle(LearnColor.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var message: Text {
        switch reason {
        case .offline:
            Text("You're offline, so this is a saved version.")
        case .resting:
            Text("The AI is resting until tomorrow, so this is a saved version. No \(Brand.currencyName) used.")
        case .tripped:
            Text("The AI tripped, so here's a saved version. Your \(Brand.currencyNameSingular) is back.")
        case .noSparks, .unavailable:
            Text("Saved version. No \(Brand.currencyName) used.")
        }
    }
}

/// The cost label next to a live AI button ("1 Spark").
struct SparkCost: View {
    let cost: Int

    var body: some View {
        Label {
            if cost == 1 {
                Text("1 \(Brand.currencyNameSingular)")
            } else {
                Text("\(cost) \(Brand.currencyName)")
            }
        } icon: {
            Image(systemName: "bolt.fill")
                .foregroundStyle(LearnColor.accent)
                .accessibilityHidden(true)
        }
        .font(LearnFont.footnote.weight(.semibold))
        .foregroundStyle(LearnColor.textSecondary)
    }
}

/// A typed answer or prompt with a character cap. The counter appears near the cap.
struct CappedTextEditor: View {
    @Binding var text: String
    let placeholder: LocalizedStringKey
    let maxCharacters: Int
    /// The counter appears at this many characters.
    let counterFrom: Int
    let accessibilityLabel: Text
    var isDisabled = false

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            TextEditor(text: $text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($isFocused)
                .frame(minHeight: Size.textEditorMinHeight)
                .padding(Spacing.xs)
                .background(LearnColor.surface, in: shape)
                .overlay(shape.strokeBorder(isFocused ? LearnColor.accent : LearnColor.border, lineWidth: Size.borderWidth))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(LearnFont.body)
                            .foregroundStyle(LearnColor.textTertiary)
                            .padding(.horizontal, Spacing.sm)
                            .padding(.vertical, Spacing.sm)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .disabled(isDisabled)
                .accessibilityLabel(accessibilityLabel)
                .onChange(of: text) { _, newValue in
                    if newValue.count > maxCharacters { text = String(newValue.prefix(maxCharacters)) }
                }
            if text.count >= counterFrom {
                Text("\(text.count) of \(maxCharacters)")
                    .font(LearnFont.caption)
                    .foregroundStyle(LearnColor.textSecondary)
                    .monospacedDigit()
            }
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }
}

/// The button that sends to the AI, with its cost, or inline progress while waiting.
struct LiveSendButton: View {
    let title: LocalizedStringKey
    let cost: Int
    let isSending: Bool
    let isEnabled: Bool
    var progressText: LocalizedStringKey = "The AI is checking..."
    let action: () -> Void

    var body: some View {
        VStack(spacing: Spacing.xs) {
            if isSending {
                HStack(spacing: Spacing.xs) {
                    ProgressView()
                    Text(progressText)
                        .font(LearnFont.callout)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
                .accessibilityElement(children: .combine)
            } else {
                SparkCost(cost: cost)
                PrimaryButton(title, action: action)
                    .disabled(!isEnabled)
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.xs)
        .background(LearnColor.background)
    }
}

/// A placeholder card while the AI works.
struct LiveSkeletonCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(verbatim: "Nailed it.")
                .font(LearnFont.headline)
            Text(verbatim: "Missing: a key idea from the reference answer goes here.")
                .font(LearnFont.body)
            Text(verbatim: "One sentence of advice from the checker.")
                .font(LearnFont.body)
        }
        .redacted(reason: .placeholder)
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surfaceElevated, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// "+15 XP".
struct XPChip: View {
    let xp: Int

    var body: some View {
        Text("+\(xp) XP")
            .font(LearnFont.footnote.weight(.bold))
            .foregroundStyle(LearnColor.textOnAccent)
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xxs)
            .background(LearnColor.accent, in: Capsule())
    }
}

#Preview("Live parts") {
    VStack(spacing: Spacing.md) {
        FallbackNote(reason: .offline)
        FallbackNote(reason: .tripped)
        SparkCost(cost: 1)
        LiveSkeletonCard()
        XPChip(xp: 15)
    }
    .padding()
}
