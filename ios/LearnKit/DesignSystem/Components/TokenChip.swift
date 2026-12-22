import SwiftUI

/// A tappable word-bank chip (docs/19-screens.md, `TokenChip`): Fill the Blank word banks and
/// the parts to place in System Design. A used chip stays in place, quieter and dashed but still readable,
/// so the bank never reflows under the learner's finger.
public struct TokenChip: View {
    public enum Style: Sendable {
        /// Plain text, in the body font.
        case text
        /// Code tokens, in SF Mono.
        case code
    }

    private let text: String
    private let style: Style
    private let isUsed: Bool
    private let accessibilityLabel: Text?
    private let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// - Parameters:
    ///   - text: The token, shown verbatim (content text).
    ///   - style: `.code` for code tokens.
    ///   - isUsed: The token is placed already. Its text turns quiet, its outline dashed, and it can't be tapped.
    ///   - accessibilityLabel: Spoken label. Defaults to the text.
    public init(_ text: String, style: Style = .text, isUsed: Bool = false, accessibilityLabel: Text? = nil, action: @escaping () -> Void) {
        self.text = text
        self.style = style
        self.isUsed = isUsed
        self.accessibilityLabel = accessibilityLabel
        self.action = action
    }

    public var body: some View {
        Button {
            if !isUsed { action() }
        } label: {
            Text(verbatim: text)
                .font(style == .code ? LearnFont.code : LearnFont.body.weight(.medium))
                .foregroundStyle(isUsed ? LearnColor.textTertiary : LearnColor.textPrimary)
                .multilineTextAlignment(.leading)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, Spacing.xs)
                .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
                .background(isUsed ? Color.clear : LearnColor.surfaceElevated, in: shape)
                .overlay { shape.strokeBorder(LearnColor.border, style: StrokeStyle(lineWidth: Size.borderWidth, dash: isUsed ? Self.dash : [])) }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        // Not `disabled`, which would fade the text below readable contrast.
        .allowsHitTesting(!isUsed)
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: isUsed)
        .accessibilityLabel(accessibilityLabel ?? Text(verbatim: text))
        .accessibilityHidden(isUsed)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
    }

    private static var dash: [CGFloat] { [Spacing.xxs, Spacing.xxs] }
}

/// Lays children out left to right and wraps to a new row when one is full, like words in a
/// paragraph. Used for word banks and for prompts with inline blanks.
public struct FlowLayout: Layout {
    private let spacing: CGFloat
    private let lineSpacing: CGFloat

    public init(spacing: CGFloat = Spacing.xs, lineSpacing: CGFloat = Spacing.xs) {
        self.spacing = spacing
        self.lineSpacing = lineSpacing
    }

    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + lineSpacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width.map { min($0, width) } ?? width, height: height)
    }

    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = row.sizes[index - row.indices.lowerBound]
                // Center each item on the row so text and chips line up.
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private struct Row {
        var indices: Range<Int>
        var sizes: [CGSize]
        var width: CGFloat
        var height: CGFloat
    }

    private func arrange(_ subviews: Subviews, width maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row(indices: 0..<0, sizes: [], width: 0, height: 0)
        for index in subviews.indices {
            // An item wider than the row is offered the full width and wraps its own text.
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > maxWidth {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            let needed = current.sizes.isEmpty ? size.width : current.width + spacing + size.width
            if needed > maxWidth, !current.sizes.isEmpty {
                rows.append(current)
                current = Row(indices: index..<index, sizes: [], width: 0, height: 0)
            }
            current.width = current.sizes.isEmpty ? size.width : current.width + spacing + size.width
            current.sizes.append(size)
            current.indices = current.indices.lowerBound..<(index + 1)
            current.height = max(current.height, size.height)
        }
        if !current.sizes.isEmpty { rows.append(current) }
        return rows
    }
}

#Preview("Word bank") {
    FlowLayout {
        TokenChip("in 3 bullets") {}
        TokenChip("for a 10-year-old", isUsed: true) {}
        TokenChip("under 100 words") {}
        TokenChip("<=", style: .code) {}
        TokenChip("make it good") {}
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
}

#Preview("Word bank, dark, large text") {
    FlowLayout {
        TokenChip("in 3 bullets") {}
        TokenChip("for a 10-year-old") {}
        TokenChip("under 100 words", isUsed: true) {}
    }
    .padding(Spacing.screen)
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility3)
}
