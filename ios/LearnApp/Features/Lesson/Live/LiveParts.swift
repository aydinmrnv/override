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
            Text(verbatim: Self.message(for: reason))
        } icon: {
            Image(systemName: "info.circle")
                .accessibilityHidden(true)
        }
        .font(LearnFont.footnote)
        .foregroundStyle(LearnColor.textSecondary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// Also announced when a failed call swaps in the saved version.
    static func message(for reason: LiveFallbackReason) -> String {
        switch reason {
        case .offline:
            String(localized: "You're offline, so this is a saved version.")
        case .resting:
            String(localized: "The AI is resting until tomorrow, so this is a saved version. No \(Brand.currencyName) used.")
        case .tripped:
            String(localized: "The AI tripped, so here's a saved version. Your \(Brand.currencyNameSingular) is back.")
        case .noSparks, .unavailable:
            String(localized: "Saved version. No \(Brand.currencyName) used.")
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
    /// Grows with the text size, so the whole placeholder fits.
    @ScaledMetric(relativeTo: .body) private var minHeight = Size.textEditorMinHeight

    var body: some View {
        VStack(alignment: .trailing, spacing: Spacing.xxs) {
            TextEditor(text: $text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .scrollContentBackground(.hidden)
                .focused($isFocused)
                .frame(minHeight: minHeight)
                .padding(Spacing.xs)
                .background(LearnColor.surface, in: shape)
                .overlay(shape.strokeBorder(isFocused ? LearnColor.accent : LearnColor.border, lineWidth: Size.borderWidth))
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .font(LearnFont.body)
                            .foregroundStyle(LearnColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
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
                LiveProgress(text: progressText)
            } else {
                SparkCost(cost: cost)
                PrimaryButton(title, action: action)
                    .disabled(!isEnabled)
            }
        }
        .padding(.horizontal, Spacing.screen)
        .padding(.vertical, Spacing.xs)
        .softEdgeBar(.bottom)
    }
}

/// Inline progress for a live call. After a while it says the call is still going
/// (docs/19-screens.md, "Live AI shows progress").
private struct LiveProgress: View {
    let text: LocalizedStringKey

    /// Seconds before the extra line. The call itself gives up after 20.
    private static let slowAfter = 8.0

    @State private var isSlow = false

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            HStack(spacing: Spacing.xs) {
                ProgressView()
                Text(text)
            }
            if isSlow { Text("Still working. Hang on.") }
        }
        .font(LearnFont.callout)
        .foregroundStyle(LearnColor.textSecondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
        .accessibilityElement(children: .combine)
        .task {
            try? await Task.sleep(for: .seconds(Self.slowAfter))
            if Task.isCancelled { return }
            isSlow = true
            AccessibilityNotification.Announcement(String(localized: "Still working. Hang on.")).post()
        }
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
        .learnCard(LearnColor.surfaceElevated)
        .accessibilityHidden(true)
    }
}

/// "+15 XP". Plain text like XP everywhere else, so it doesn't look like a button.
struct XPChip: View {
    let xp: Int

    var body: some View {
        Text("+\(xp) XP")
            .font(LearnFont.footnote.weight(.bold))
            .foregroundStyle(LearnColor.textPrimary)
    }
}

/// The title row of a result card, with the XP earned (if any) at the end of the row.
struct ResultTitleRow<Title: View>: View {
    let xp: Int
    @ViewBuilder let title: Title

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Beside the title, large text would leave too little width and break its words.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.xs))
        layout {
            title
                .frame(maxWidth: .infinity, alignment: .leading)
            if xp > 0 { XPChip(xp: xp) }
        }
    }
}

#Preview("Result title, largest type") {
    ResultTitleRow(xp: 15) {
        Text("Nailed it.")
            .font(LearnFont.headline)
    }
    .padding()
    .dynamicTypeSize(.accessibility5)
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
