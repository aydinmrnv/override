import SwiftUI

/// Code is the hero of every exercise (docs/11-design.md). Renders `[String]` lines in
/// SF Mono with line numbers and lightweight syntax highlighting, in one of four modes.
///
/// Lines are zero-based in every API (selection, highlights), matching exercise data.
/// Line numbers on screen and in VoiceOver are one-based.
public struct CodeBlock: View {
    public enum Mode {
        /// Just the code.
        case readOnly
        /// Every line is a button. Selection uses zero-based line indices.
        case tappableLines(selection: Binding<Set<Int>>, allowsMultiple: Bool)
        /// Full-row tint plus an icon (never color alone) on the given lines.
        case highlight([LineHighlight])
        /// Inline slots for `{{n}}` placeholders, filled from the binding (blank index to token).
        /// Tapping a filled slot clears it. `results` marks graded blanks right or wrong, and
        /// then taps do nothing.
        case blanks(Binding<[Int: String]>, results: [Int: Bool] = [:])
    }

    private let language: CodeLanguage
    private let mode: Mode
    private let showsAIBadge: Bool
    private let rowMinHeight: CGFloat?
    private let wrapsLines: Bool
    private let tokens: [[CodeToken]]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(HapticsPreference.enabledKey) private var hapticsEnabled = HapticsPreference.enabledByDefault
    @State private var viewportWidth: CGFloat = 0
    @State private var canScrollForward = false
    @State private var canScrollBack = false

    /// - Parameters:
    ///   - lines: Code lines, authored for phone width (about 38 characters).
    ///   - language: Drives highlighting and how symbols are spoken.
    ///   - mode: Interaction mode.
    ///   - showsAIBadge: Shows the "AI wrote this" header for AI-written code.
    ///   - rowMinHeight: Height of read-only and highlighted rows. Pass `Size.minTouchTarget` when
    ///     the lines are tappable before or after, so they keep their height between modes.
    ///   - wrapsLines: Wraps long lines instead of scrolling sideways. For code that is only read
    ///     (`readOnly` and `highlight`): blanks and tappable lines ignore it.
    public init(
        _ lines: [String],
        language: CodeLanguage,
        mode: Mode = .readOnly,
        showsAIBadge: Bool = false,
        rowMinHeight: CGFloat? = nil,
        wrapsLines: Bool = false
    ) {
        self.language = language
        self.mode = mode
        self.showsAIBadge = showsAIBadge
        self.rowMinHeight = rowMinHeight
        self.wrapsLines = switch mode {
        case .readOnly, .highlight: wrapsLines
        case .tappableLines, .blanks: false
        }
        self.tokens = CodeTokenizer(language: language).tokenize(lines: lines)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if showsAIBadge {
                AIOutputHeader(.code)
                    .padding(.horizontal, Spacing.card)
            }
            codeLines
                // Above this size a phone fits too few characters to read a line (docs/11-design.md).
                .dynamicTypeSize(...CodeBlockMetrics.largestTextSize)
        }
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.codeBackground, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .sensoryFeedback(.selection, trigger: selection) { _, _ in hapticsEnabled }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: selection)
    }

    @ViewBuilder private var codeLines: some View {
        if wrapsLines {
            withChrome(rows)
        } else {
            sidewaysLines
        }
    }

    private var sidewaysLines: some View {
        ScrollViewReader { reader in
            scrollingLines
                .task(id: ScrollRequest(target: scrollTarget, viewportWidth: viewportWidth)) {
                    guard let scrollTarget, viewportWidth > 0 else { return }
                    withAnimation(reduceMotion ? nil : .spring(duration: Motion.quick)) {
                        // A blank moves the code only as far as it has to.
                        reader.scrollTo(scrollTarget, anchor: scrollTarget == .start ? .leading : nil)
                    }
                }
        }
    }

    /// Scrolls again when the target changes, and once the block knows its width.
    private struct ScrollRequest: Hashable {
        let target: CodeScrollTarget?
        let viewportWidth: CGFloat
    }

    private var scrollTarget: CodeScrollTarget? {
        switch mode {
        case .readOnly, .tappableLines: nil
        case .highlight(let highlights): highlights.isEmpty ? nil : .start
        case .blanks(let fills, let results):
            .forBlanks(tokens.flatMap(blankIndices), fills: fills.wrappedValue, results: results)
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { index, lineTokens in
                row(index, lineTokens)
                    .frame(minWidth: wrapsLines ? nil : viewportWidth, alignment: .leading)
            }
        }
    }

    private var scrollingLines: some View {
        withChrome(fadingLines)
    }

    private var fadingLines: some View {
        ScrollView(.horizontal) {
            rows
                // Measure the widest line so every row (and its tap area) spans the same width.
                .fixedSize(horizontal: true, vertical: false)
                .id(CodeScrollTarget.start)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentSize.width - geometry.visibleRect.maxX > CodeBlockMetrics.overflowThreshold
        } action: { _, canScroll in
            canScrollForward = canScroll
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.minX > CodeBlockMetrics.overflowThreshold
        } action: { _, canScroll in
            canScrollBack = canScroll
        }
        // Fades the code itself, so the row tint and outline behind and around it stay whole.
        .mask {
            HStack(spacing: 0) {
                edgeFade(isFaded: canScrollBack, from: .trailing, to: .leading)
                Rectangle()
                edgeFade(isFaded: canScrollForward, from: .leading, to: .trailing)
            }
        }
    }

    /// The tint and outline of marked rows, behind and around the code.
    private func withChrome(_ lines: some View) -> some View {
        lines
            .backgroundPreferenceValue(CodeRowChromeKey.self) { rows in
                chrome(rows) { row, shape in
                    shape.fill(row.tint.opacity(CodeBlockMetrics.rowTintOpacity))
                }
            }
            .overlayPreferenceValue(CodeRowChromeKey.self) { rows in
                chrome(rows.filter(\.isSelected)) { _, shape in
                    shape.strokeBorder(LearnColor.accent, lineWidth: CodeBlockMetrics.selectionBorderWidth)
                }
            }
    }

    private func edgeFade(isFaded: Bool, from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(colors: [.black, .black.opacity(isFaded ? 0 : 1)], startPoint: start, endPoint: end)
            .frame(width: CodeBlockMetrics.fadeEdgeWidth)
    }

    /// Draws something for each tinted row at the width of the block, not of the code, so it
    /// stays put while long lines scroll sideways.
    private func chrome(
        _ rows: [CodeRowChrome],
        @ViewBuilder content: @escaping (CodeRowChrome, RoundedRectangle) -> some View
    ) -> some View {
        GeometryReader { proxy in
            ForEach(rows) { row in
                let bounds = proxy[row.bounds]
                content(row, RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                    .frame(width: max(0, proxy.size.width - Spacing.xs * 2), height: bounds.height)
                    .offset(x: Spacing.xs, y: bounds.minY)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(_ index: Int, _ lineTokens: [CodeToken]) -> some View {
        let segments = CodeLineRow.segments(for: lineTokens, softBreaks: wrapsLines)
        let numberWidth = String(tokens.count).count
        switch mode {
        case .readOnly:
            CodeLineRow(
                number: index + 1, numberWidth: numberWidth, segments: segments,
                minHeight: rowMinHeight, wrapsLines: wrapsLines
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(index, lineTokens))

        case .highlight(let highlights):
            let kind = highlights.first { $0.line == index }?.kind
            CodeLineRow(
                number: index + 1, numberWidth: numberWidth, segments: segments,
                highlight: kind, showsMarkerColumn: true, minHeight: rowMinHeight, wrapsLines: wrapsLines
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                kind == .emphasis
                    ? CodeSpeech.highlightedLineLabel(number: index + 1, tokens: lineTokens, language: language)
                    : label(index, lineTokens)
            )
            .accessibilityValue(kind?.accessibilityValue ?? "")

        case .tappableLines(let selection, let allowsMultiple):
            let isSelected = selection.wrappedValue.contains(index)
            Button {
                selection.wrappedValue = CodeLineSelection.toggling(index, in: selection.wrappedValue, allowsMultiple: allowsMultiple)
            } label: {
                CodeLineRow(
                    number: index + 1, numberWidth: numberWidth, segments: segments,
                    isSelected: isSelected, minHeight: Size.minTouchTarget
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label(index, lineTokens))
            .accessibilityAddTraits(isSelected ? .isSelected : [])

        case .blanks(let fills, let results):
            let blanks = blankIndices(in: lineTokens)
            let clearable = results.isEmpty ? blanks.filter { !(fills.wrappedValue[$0] ?? "").isEmpty } : []
            CodeLineRow(
                number: index + 1, numberWidth: numberWidth, segments: segments,
                minHeight: Size.minTouchTarget, fills: fills.wrappedValue, results: results,
                onClearBlank: { fills.wrappedValue[$0] = nil }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label(index, lineTokens, fills: fills.wrappedValue))
            .accessibilityValue(CodeSpeech.blankResults(blanks, results: results))
            .accessibilityActions {
                ForEach(clearable, id: \.self) { blank in
                    Button(String(localized: "Clear blank \(blank + 1)", bundle: .module, comment: "VoiceOver action that empties a Fill the Blank slot.")) {
                        fills.wrappedValue[blank] = nil
                    }
                }
            }
        }
    }

    private func label(_ index: Int, _ lineTokens: [CodeToken], fills: [Int: String] = [:]) -> String {
        CodeSpeech.lineLabel(number: index + 1, tokens: lineTokens, language: language, fills: fills)
    }

    private func blankIndices(in lineTokens: [CodeToken]) -> [Int] {
        lineTokens.compactMap { token in
            if case .blank(let index) = token.kind { return index }
            return nil
        }
    }

    /// Drives the selection haptic and animation. Empty outside tappable mode.
    private var selection: Set<Int> {
        if case .tappableLines(let selection, _) = mode { return selection.wrappedValue }
        return []
    }
}
