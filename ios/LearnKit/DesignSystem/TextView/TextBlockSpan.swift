import SwiftUI

/// One tappable unit of text in a `TextBlock`: a sentence or a phrase.
/// `id` is what an exercise key refers to (Tap the Part, Spot the Hallucination).
public struct TextBlockSpan: Identifiable, Hashable, Sendable {
    public let id: String
    public let text: String

    public init(id: String, text: String) {
        self.id = id
        self.text = text
    }
}

/// A marked span in `TextBlock`'s highlight mode. Always a tint plus an icon plus a
/// spoken state, never color alone.
public struct TextHighlight: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// The problem: an unsupported claim, a vague or unsafe part of a prompt (error tint).
        case problem
        /// Supported or correct (success tint).
        case correct
        /// The part an explanation points at (accent tint).
        case emphasis
    }

    public let span: String
    public let kind: Kind

    public init(span: String, kind: Kind) {
        self.span = span
        self.kind = kind
    }

    public static func problem(_ span: String) -> TextHighlight { TextHighlight(span: span, kind: .problem) }
    public static func correct(_ span: String) -> TextHighlight { TextHighlight(span: span, kind: .correct) }
    public static func emphasis(_ span: String) -> TextHighlight { TextHighlight(span: span, kind: .emphasis) }

    /// The highlight for `span`, if any. When a span is listed twice, the first entry wins
    /// (the same rule as `CodeBlock`).
    public static func kind(for span: String, in highlights: [TextHighlight]) -> Kind? {
        highlights.first { $0.span == span }?.kind
    }
}

extension TextHighlight.Kind {
    var tint: Color {
        switch self {
        case .problem: LearnColor.error
        case .correct: LearnColor.success
        case .emphasis: LearnColor.accent
        }
    }

    var systemImage: String {
        switch self {
        case .problem: "exclamationmark.triangle.fill"
        case .correct: "checkmark.circle.fill"
        case .emphasis: "arrow.right"
        }
    }

    var accessibilityValue: String {
        switch self {
        case .problem: String(localized: "Problem", bundle: .module, comment: "VoiceOver state of a text part marked as the problem, such as an unsupported claim.")
        case .correct: String(localized: "Correct", bundle: .module, comment: "VoiceOver state of a text part marked as supported or correct.")
        case .emphasis: String(localized: "Highlighted", bundle: .module, comment: "VoiceOver state of the text part an explanation points at.")
        }
    }
}

/// The visual parts of one span row: optional marker icon and the text.
/// Accessibility is applied by `TextBlock`, which knows the mode.
struct TextSpanRow: View {
    let text: String
    let font: Font
    var isSelected = false
    var highlight: TextHighlight.Kind?
    var showsMarkerColumn = false
    var minHeight: CGFloat?

    @ScaledMetric(relativeTo: .body) private var verticalPadding = CodeBlockMetrics.rowVerticalPadding
    @ScaledMetric(relativeTo: .body) private var markerWidth = CodeBlockMetrics.markerColumnWidth

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            if showsMarkerColumn {
                Group {
                    if let highlight {
                        Image(systemName: highlight.systemImage)
                            .foregroundStyle(highlight.tint)
                    } else {
                        Text(verbatim: " ")
                    }
                }
                .font(font)
                .frame(width: markerWidth)
            }
            Text(verbatim: text)
                .font(font)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, verticalPadding)
        .padding(.horizontal, Spacing.xs)
        .frame(minHeight: minHeight)
        .background(background, in: shape)
        .overlay {
            if isSelected {
                shape.strokeBorder(LearnColor.accent, lineWidth: CodeBlockMetrics.selectionBorderWidth)
            }
        }
        .contentShape(shape)
    }

    private var background: Color {
        if let highlight { return highlight.tint.opacity(CodeBlockMetrics.rowTintOpacity) }
        if isSelected { return LearnColor.accent.opacity(CodeBlockMetrics.rowTintOpacity) }
        return LearnColor.accent.opacity(0)
    }
}
