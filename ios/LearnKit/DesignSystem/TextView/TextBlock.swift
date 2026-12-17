import SwiftUI

/// Text in an exercise: a prompt, an AI answer, or a source (docs/05-exercise-types.md).
/// Most prompting content is text, so this is the text counterpart of `CodeBlock`.
///
/// Text is split into spans (sentences or phrases) so Tap the Part and Spot the
/// Hallucination can select them by id. Read-only text flows as one paragraph. Tappable and
/// highlighted text shows one span per row, so every span gets a full-width 44pt target and
/// its own VoiceOver element. Selection rules are shared with `CodeBlock` (`SpanSelection`).
public struct TextBlock: View {
    public enum Style: Sendable, CaseIterable {
        /// A prompt someone wrote to an AI.
        case prompt
        /// An answer the AI gave. Shows the "AI said this" header and a dashed outline.
        case aiAnswer
        /// A source the answer should be based on (an article, a table, an email).
        case source
    }

    public enum Mode {
        /// Just the text, as one paragraph.
        case readOnly
        /// Every span is a button. Selection uses span ids.
        case tappableSpans(selection: Binding<Set<String>>, allowsMultiple: Bool)
        /// Tint plus an icon (never color alone) on the given spans.
        case highlight([TextHighlight])
    }

    private let spans: [TextBlockSpan]
    private let style: Style
    private let mode: Mode
    private let showsHeader: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(HapticsPreference.enabledKey) private var hapticsEnabled = HapticsPreference.enabledByDefault

    /// - Parameters:
    ///   - spans: The text, in reading order. Read-only mode joins spans with a space.
    ///   - style: Prompt, AI answer, or source. Sets the header and font.
    ///   - mode: Interaction mode.
    ///   - showsHeader: Shows the "Prompt", "AI said this", or "Source" label.
    public init(_ spans: [TextBlockSpan], style: Style, mode: Mode = .readOnly, showsHeader: Bool = true) {
        self.spans = spans
        self.style = style
        self.mode = mode
        self.showsHeader = showsHeader
    }

    /// A single read-only paragraph.
    public init(_ text: String, style: Style, showsHeader: Bool = true) {
        self.init([TextBlockSpan(id: "0", text: text)], style: style, showsHeader: showsHeader)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if showsHeader {
                header
                    .padding(.horizontal, Spacing.xs)
            }
            content
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.background, in: cardShape)
        .overlay(cardShape.strokeBorder(outlineColor, style: outlineStyle))
        .sensoryFeedback(.selection, trigger: selection) { _, _ in hapticsEnabled }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: selection)
    }

    /// Confident mode (docs/11-design.md, "AI badge and the two modes"): an AI answer gets a
    /// dashed outline that says "check this". Prompts and sources keep the solid hairline.
    private var outlineColor: Color {
        style == .aiAnswer ? LearnColor.textTertiary : LearnColor.border
    }

    private var outlineStyle: StrokeStyle {
        style == .aiAnswer
            ? StrokeStyle(lineWidth: Size.borderWidth, dash: [Spacing.xxs, Spacing.xxs])
            : StrokeStyle(lineWidth: Size.borderWidth)
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    @ViewBuilder private var header: some View {
        switch style {
        case .aiAnswer:
            AIOutputHeader(.text)
        case .prompt:
            TextBlockLabel(text: Text("Prompt", bundle: .module, comment: "Label above a prompt written to an AI."))
        case .source:
            TextBlockLabel(text: Text("Source", bundle: .module, comment: "Label above the source an AI answer should be based on."))
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .readOnly:
            Text(verbatim: spans.map(\.text).joined(separator: " "))
                .font(style.font)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.xs)

        case .highlight(let highlights):
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                ForEach(spans) { span in
                    let kind = TextHighlight.kind(for: span.id, in: highlights)
                    TextSpanRow(text: span.text, font: style.font, highlight: kind, showsMarkerColumn: true)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(verbatim: span.text))
                        .accessibilityValue(Text(verbatim: kind?.accessibilityValue ?? ""))
                }
            }

        case .tappableSpans(let selection, let allowsMultiple):
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                ForEach(spans) { span in
                    let isSelected = selection.wrappedValue.contains(span.id)
                    Button {
                        selection.wrappedValue = SpanSelection.toggling(
                            span.id, in: selection.wrappedValue, allowsMultiple: allowsMultiple
                        )
                    } label: {
                        TextSpanRow(text: span.text, font: style.font, isSelected: isSelected, minHeight: Size.minTouchTarget)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: span.text))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
    }

    /// Drives the selection haptic and animation. Empty outside tappable mode.
    private var selection: Set<String> {
        if case .tappableSpans(let selection, _) = mode { return selection.wrappedValue }
        return []
    }
}

extension TextBlock.Style {
    var font: Font {
        switch self {
        case .prompt, .aiAnswer: LearnFont.body
        case .source: LearnFont.callout
        }
    }

    var background: Color {
        switch self {
        case .prompt, .source: LearnColor.surface
        case .aiAnswer: LearnColor.surfaceElevated
        }
    }
}

/// The small label above a prompt or source, styled like `AIOutputHeader`'s label.
private struct TextBlockLabel: View {
    let text: Text

    var body: some View {
        text
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}
