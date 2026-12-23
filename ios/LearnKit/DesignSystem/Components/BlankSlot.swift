import SwiftUI

/// One inline blank in Fill the Blank, the same in a sentence and in code
/// (docs/19-screens.md, S18): dashed while empty, an accent outline once filled, and a tint
/// with an icon after checking.
///
/// It is a button only while `onTap` is set. After checking it is plain content at full
/// strength, never a disabled button, which would fade the answer being judged.
/// Its container speaks for it (the whole sentence or code line), so it has no label itself.
public struct BlankSlot: View {
    public enum Status: Hashable, Sendable {
        /// Not checked yet.
        case idle
        /// Empty, and the next chip goes here.
        case next
        case correct
        case incorrect
    }

    private let token: String?
    private let style: TokenChip.Style
    private let status: Status
    private let onTap: (() -> Void)?

    @Environment(\.isOnStage) private var isOnStage

    /// - Parameters:
    ///   - token: The placed token, or nil while empty.
    ///   - style: `.code` sits in a line of code, `.text` in a sentence.
    ///   - status: Display state. Grading happens in LearnKit's Grading, never here.
    ///   - onTap: Picks an empty slot or takes a token back. Nil when taps do nothing.
    public init(_ token: String?, style: TokenChip.Style = .text, status: Status = .idle, onTap: (() -> Void)? = nil) {
        self.token = token.flatMap { $0.isEmpty ? nil : $0 }
        self.style = style
        self.status = status
        self.onTap = onTap
    }

    public var body: some View {
        // The same height empty, filled and checked, so a line of code never jumps.
        let target = slot
            .frame(minHeight: Size.minTouchTarget)
            .contentShape(Rectangle())
            .shake(whenWrong: status == .incorrect)
        if let onTap {
            Button(action: onTap) { target }
                .buttonStyle(.plain)
        } else {
            target
        }
    }

    private var slot: some View {
        HStack(spacing: Spacing.xxs) {
            if let token {
                Text(verbatim: token)
                    .foregroundStyle(LearnColor.textPrimary)
                    .multilineTextAlignment(.leading)
            } else {
                // Keeps an empty slot as tall as the text around it. Hidden, so it is not
                // a text of its own for accessibility.
                Text(verbatim: " ").hidden()
            }
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(stroke)
            }
        }
        .font(style == .code ? LearnFont.code : LearnFont.body.weight(.medium))
        .padding(.horizontal, style == .code ? Spacing.xxs : Spacing.xs)
        .frame(minWidth: minWidth, minHeight: style == .code ? nil : Size.minTouchTarget)
        .background(background, in: shape)
        .overlay { shape.strokeBorder(stroke, style: StrokeStyle(lineWidth: lineWidth, dash: token == nil ? Self.dash : [])) }
        .padding(.horizontal, style == .code ? Spacing.xxs : 0)
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.small, style: .continuous) }

    private var minWidth: CGFloat { style == .code ? Size.minTouchTarget : Size.minTouchTarget * 2 }

    private var systemImage: String? {
        switch status {
        case .idle, .next: nil
        case .correct: "checkmark.circle.fill"
        case .incorrect: "xmark.circle.fill"
        }
    }

    private var stroke: Color {
        switch status {
        case .idle: token == nil ? LearnColor.textTertiary : LearnColor.accent
        case .next: LearnColor.accent
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        }
    }

    private var lineWidth: CGFloat { status == .idle ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth }

    private var background: Color {
        switch status {
        case .idle, .next: isOnStage ? LearnColor.stage : LearnColor.surfaceElevated
        case .correct: LearnColor.success.opacity(OptionCardMetrics.tintOpacity)
        case .incorrect: LearnColor.error.opacity(OptionCardMetrics.tintOpacity)
        }
    }

    private static var dash: [CGFloat] { [Spacing.xxs, Spacing.xxs] }
}

private struct BlankSlotPreviewList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach([TokenChip.Style.text, .code], id: \.self) { style in
                BlankSlot(nil, style: style) {}
                BlankSlot(nil, style: style, status: .next) {}
                BlankSlot("in 3 bullets", style: style) {}
                BlankSlot("in 3 bullets", style: style, status: .correct)
                BlankSlot("make it good", style: style, status: .incorrect)
            }
        }
        .padding(Spacing.screen)
        .background(LearnColor.background)
    }
}

#Preview("Light") { BlankSlotPreviewList() }

#Preview("Dark") { BlankSlotPreviewList().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { ScrollView { BlankSlotPreviewList() }.dynamicTypeSize(.accessibility5) }
