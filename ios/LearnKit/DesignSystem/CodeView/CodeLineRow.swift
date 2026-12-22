import SwiftUI

/// A highlighted line in `CodeBlock`'s highlight mode. Lines are zero-based, like
/// `bugLines` and `answerLines` in exercise data (docs/12-data-models.md).
public struct LineHighlight: Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        /// The line with the bug (error tint + icon).
        case bug
        /// The corrected line (success tint + icon).
        case fixed
        /// The line being executed, for Code X-ray (accent tint + icon).
        case current
        /// A line a teach card points at (accent tint + icon). VoiceOver reads it as
        /// "Line 2, highlighted: ..." (docs/19-screens.md, S14).
        case emphasis
    }

    public let line: Int
    public let kind: Kind

    public init(line: Int, kind: Kind) {
        self.line = line
        self.kind = kind
    }

    public static func bug(_ line: Int) -> LineHighlight { LineHighlight(line: line, kind: .bug) }
    public static func fixed(_ line: Int) -> LineHighlight { LineHighlight(line: line, kind: .fixed) }
    public static func current(_ line: Int) -> LineHighlight { LineHighlight(line: line, kind: .current) }
    public static func emphasis(_ line: Int) -> LineHighlight { LineHighlight(line: line, kind: .emphasis) }
}

extension LineHighlight.Kind {
    var tint: Color {
        switch self {
        case .bug: LearnColor.error
        case .fixed: LearnColor.success
        case .current, .emphasis: LearnColor.accent
        }
    }

    var systemImage: String {
        switch self {
        case .bug: "exclamationmark.triangle.fill"
        case .fixed: "checkmark.circle.fill"
        case .current: "arrowtriangle.right.fill"
        case .emphasis: "arrow.right"
        }
    }

    /// Spoken state, so the highlight never relies on color alone. Empty for `.emphasis`,
    /// whose state is part of the line label instead.
    var accessibilityValue: String {
        switch self {
        case .bug: String(localized: "Bug", bundle: .module, comment: "VoiceOver state of a code line marked as the bug.")
        case .fixed: String(localized: "Fixed", bundle: .module, comment: "VoiceOver state of a corrected code line.")
        case .current: String(localized: "Current line", bundle: .module, comment: "VoiceOver state of the line being executed.")
        case .emphasis: ""
        }
    }
}

extension CodeToken.Kind {
    var color: Color {
        switch self {
        case .plain, .blank: LearnColor.textPrimary
        case .keyword: LearnColor.codeKeyword
        case .string: LearnColor.codeString
        case .number: LearnColor.codeNumber
        case .comment: LearnColor.codeComment
        case .function: LearnColor.codeFunction
        case .punctuation: LearnColor.codePunctuation
        }
    }
}

/// Where a highlighted or selected row is, so `CodeBlock` can draw its tint and outline.
struct CodeRowChrome: Identifiable, Sendable {
    /// The line number.
    let id: Int
    let bounds: Anchor<CGRect>
    let tint: Color
    let isSelected: Bool
}

struct CodeRowChromeKey: PreferenceKey {
    static var defaultValue: [CodeRowChrome] { [] }

    static func reduce(value: inout [CodeRowChrome], nextValue: () -> [CodeRowChrome]) {
        value += nextValue()
    }
}

/// The visual parts of one code line: gutter, optional marker icon, and code with blanks.
/// Accessibility is applied by `CodeBlock`, which knows the mode.
struct CodeLineRow: View {
    enum Segment {
        case code(AttributedString)
        case blank(Int)
    }

    let number: Int
    let numberWidth: Int
    let segments: [Segment]
    var isSelected = false
    var highlight: LineHighlight.Kind?
    var showsMarkerColumn = false
    var minHeight: CGFloat?
    /// Long lines continue below, beside the line number, instead of running off the edge.
    var wrapsLines = false
    var fills: [Int: String] = [:]
    /// Graded blanks, by index. Empty before checking.
    var results: [Int: Bool] = [:]
    var onClearBlank: ((Int) -> Void)?

    @ScaledMetric(relativeTo: .body) private var verticalPadding = CodeBlockMetrics.rowVerticalPadding
    @ScaledMetric(relativeTo: .body) private var markerWidth = CodeBlockMetrics.markerColumnWidth

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: CodeBlockMetrics.gutterSpacing) {
            if showsMarkerColumn {
                Group {
                    if let highlight {
                        Image(systemName: highlight.systemImage)
                            .foregroundStyle(highlight.tint)
                    } else {
                        Text(verbatim: " ")
                    }
                }
                .font(LearnFont.codeLineNumber)
                .frame(width: markerWidth)
            }
            Text(verbatim: paddedNumber)
                .font(LearnFont.code)
                .foregroundStyle(LearnColor.textTertiary)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                    switch segment {
                    case .code(let text):
                        Text(text)
                    case .blank(let index):
                        BlankSlot(
                            fills[index],
                            style: .code,
                            status: results[index].map { $0 ? .correct : .incorrect } ?? .idle,
                            onTap: clearAction(index)
                        )
                        // Wider than the slot, so scrolling to it also clears the edge fade.
                        .background {
                            Color.clear
                                .padding(.horizontal, -CodeBlockMetrics.fadeEdgeWidth)
                                .id(CodeScrollTarget.blank(index))
                        }
                    }
                }
            }
            .font(LearnFont.code)
            .fixedSize(horizontal: !wrapsLines, vertical: true)
        }
        .padding(.vertical, verticalPadding)
        .padding(.horizontal, Spacing.xs)
        .frame(minHeight: minHeight)
        .frame(maxWidth: .infinity, alignment: .leading)
        // `CodeBlock` draws the tint and outline, so they don't scroll or fade with the code.
        .anchorPreference(key: CodeRowChromeKey.self, value: .bounds) { bounds in
            tint.map { [CodeRowChrome(id: number, bounds: bounds, tint: $0, isSelected: isSelected)] } ?? []
        }
        .contentShape(shape)
        .padding(.horizontal, Spacing.xs)
    }

    /// Only a filled blank that isn't checked yet can be tapped.
    private func clearAction(_ index: Int) -> (() -> Void)? {
        guard let onClearBlank, results.isEmpty, !(fills[index] ?? "").isEmpty else { return nil }
        return { onClearBlank(index) }
    }

    private var tint: Color? {
        highlight?.tint ?? (isSelected ? LearnColor.accent : nil)
    }

    private var paddedNumber: String {
        let text = String(number)
        return String(repeating: " ", count: max(0, numberWidth - text.count)) + text
    }

    /// Splits tokens into colored code runs and blank slots. With `softBreaks`, a line may also
    /// wrap after punctuation, where code has no spaces.
    static func segments(for tokens: [CodeToken], softBreaks: Bool = false) -> [Segment] {
        var result: [Segment] = []
        var run = AttributedString()
        for (position, token) in tokens.enumerated() {
            if case .blank(let index) = token.kind {
                if !run.characters.isEmpty { result.append(.code(run)) }
                run = AttributedString()
                result.append(.blank(index))
                continue
            }
            var text = token.text
            if softBreaks {
                text = SoftBreaks.adding(to: text)
                if token.kind == .punctuation, let last = token.text.last,
                   let next = tokens.dropFirst(position + 1).first?.text.first,
                   SoftBreaks.allowsBreak(after: last, before: next) {
                    text += SoftBreaks.mark
                }
            }
            var piece = AttributedString(text)
            piece.foregroundColor = token.kind.color
            run.append(piece)
        }
        if !run.characters.isEmpty || result.isEmpty { result.append(.code(run)) }
        return result
    }
}
