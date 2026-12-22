import DesignSystem
import Models
import SwiftUI

/// Who says what to whom, from top to bottom: one column per actor, one arrow per message.
/// At accessibility text sizes it becomes a list of "Browser to Server" lines, because the
/// columns would be too narrow. VoiceOver reads each message with who sends it to whom.
struct TeachSequenceView: View {
    let sequence: TeachSequence

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                list
            } else {
                columns
            }
        }
        .learnCard()
    }

    // MARK: Columns

    private var columns: some View {
        VStack(spacing: Spacing.sm) {
            HStack(spacing: 0) {
                ForEach(sequence.actors.indices, id: \.self) { index in
                    actor(sequence.actors[index])
                        .padding(.horizontal, Spacing.xxs)
                        .frame(maxWidth: .infinity)
                }
            }
            // All boxes are as tall as the tallest, so they line up when one name wraps.
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            ForEach(sequence.messages.indices, id: \.self) { index in
                message(index)
            }
        }
        .background {
            SequenceLifelines(count: sequence.actors.count)
                .stroke(LearnColor.border, lineWidth: OptionCardMetrics.emphasisBorderWidth)
        }
    }

    private func actor(_ name: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.small, style: .continuous)
        return Text(verbatim: name)
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(LearnColor.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(Spacing.xs)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LearnColor.surfaceElevated, in: shape)
            .overlay(shape.strokeBorder(LearnColor.border, lineWidth: Size.borderWidth))
    }

    private func message(_ index: Int) -> some View {
        let message = sequence.messages[index]
        let isActive = index == sequence.active
        return VStack(spacing: Spacing.xxs) {
            SequenceSpanLayout(from: message.from, to: message.to, count: sequence.actors.count) {
                Text(verbatim: SoftBreaks.adding(to: message.text))
                    .font(LearnFont.footnote.weight(isActive ? .semibold : .regular))
                    .foregroundStyle(textColor(isActive))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xxs)
                    // Hides the line of an actor the message passes.
                    .background(LearnColor.surface)
            }
            SequenceArrow(
                from: message.from, to: message.to, count: sequence.actors.count,
                dashed: message.dashed == true, lost: message.lost == true
            )
                .stroke(
                    isActive ? LearnColor.accent : LearnColor.textTertiary,
                    style: StrokeStyle(lineWidth: OptionCardMetrics.emphasisBorderWidth, lineCap: .round, lineJoin: .round)
                )
                .frame(height: Spacing.sm)
        }
        .frame(minHeight: Size.minTouchTarget, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(index))
    }

    private func textColor(_ isActive: Bool) -> Color {
        isActive || sequence.active == nil ? LearnColor.textPrimary : LearnColor.textSecondary
    }

    // MARK: List

    private var list: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            ForEach(sequence.messages.indices, id: \.self) { index in
                let isActive = index == sequence.active
                VStack(alignment: .leading, spacing: Spacing.xxs) {
                    route(sequence.messages[index])
                        .font(LearnFont.footnote.weight(.semibold))
                        .foregroundStyle(isActive ? LearnColor.accent : LearnColor.textSecondary)
                    Text(verbatim: SoftBreaks.adding(to: sequence.messages[index].text))
                        .font(LearnFont.body.weight(isActive ? .semibold : .regular))
                        .foregroundStyle(LearnColor.textPrimary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(index))
            }
        }
    }

    private func route(_ message: TeachSequence.Message) -> Text {
        Text("\(sequence.actors[message.from]) to \(sequence.actors[message.to])", comment: "Who a message in a teach card's picture goes from and to, such as Browser to Server.")
    }

    private func spoken(_ index: Int) -> Text {
        let message = sequence.messages[index]
        let line = String(
            localized: "\(sequence.actors[message.from]) to \(sequence.actors[message.to]): \(message.text)",
            comment: "VoiceOver: a message in a teach card's picture, with who sends it to whom."
        )
        return index == sequence.active ? Text("Highlighted: \(line)") : Text(verbatim: line)
    }
}

/// Where the actors' columns are: `count` equal columns, each actor in the middle of its own.
nonisolated enum SequenceColumns {
    static func center(_ index: Int, of count: Int, in rect: CGRect) -> CGFloat {
        rect.minX + rect.width * (CGFloat(index) + 0.5) / CGFloat(count)
    }

    /// How far a lost message gets: to the middle between two actors, about halfway.
    static func lostShare(span: Int) -> CGFloat {
        (CGFloat(span / 2) + 0.5) / CGFloat(max(span, 1))
    }
}

/// Gives its content the space between two actors.
private nonisolated struct SequenceSpanLayout: Layout {
    let from: Int
    let to: Int
    let count: Int

    private func width(in total: CGFloat) -> CGFloat {
        total * CGFloat(abs(to - from)) / CGFloat(count)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let total = proposal.replacingUnspecifiedDimensions().width
        let heights = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width(in: total), height: nil)).height }
        return CGSize(width: total, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let middle = (SequenceColumns.center(from, of: count, in: bounds) + SequenceColumns.center(to, of: count, in: bounds)) / 2
        for subview in subviews {
            subview.place(
                at: CGPoint(x: middle, y: bounds.maxY), anchor: .bottom,
                proposal: ProposedViewSize(width: width(in: bounds.width), height: nil)
            )
        }
    }
}

/// The line under each actor's name.
private nonisolated struct SequenceLifelines: Shape {
    let count: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<count {
            let x = SequenceColumns.center(index, of: count, in: rect)
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        return path
    }
}

/// An arrow from one actor to another. Only the line is dashed: dashes break up the arrowhead.
/// A lost message stops at a cross between two actors, never on the line of one it passes.
private nonisolated struct SequenceArrow: Shape {
    let from: Int
    let to: Int
    let count: Int
    let dashed: Bool
    let lost: Bool

    func path(in rect: CGRect) -> Path {
        let direction: CGFloat = to > from ? 1 : -1
        let start = CGPoint(x: SequenceColumns.center(from, of: count, in: rect) + direction * Spacing.xxs, y: rect.midY)
        let end = CGPoint(x: SequenceColumns.center(to, of: count, in: rect) - direction * Spacing.xxs, y: rect.midY)
        var path = Path()
        let length = abs(end.x - start.x) * (lost ? SequenceColumns.lostShare(span: abs(to - from)) : 1)
        let dash = dashed ? Spacing.xxs : length
        for offset in stride(from: 0, to: length, by: dash + Spacing.xs) {
            path.move(to: CGPoint(x: start.x + direction * offset, y: start.y))
            path.addLine(to: CGPoint(x: start.x + direction * min(offset + dash, length), y: start.y))
        }
        if lost {
            let arm = Spacing.xxs
            let center = CGPoint(x: start.x + direction * (length + arm * 2), y: start.y)
            for side in [CGFloat(-1), 1] {
                path.move(to: CGPoint(x: center.x - arm, y: center.y - side * arm))
                path.addLine(to: CGPoint(x: center.x + arm, y: center.y + side * arm))
            }
            return path
        }
        for side in [CGFloat(-1), 1] {
            path.move(to: end)
            path.addLine(to: CGPoint(x: end.x - direction * Spacing.xs, y: end.y + side * Spacing.xs * 0.6))
        }
        return path
    }
}

#Preview("Two actors") {
    TeachSequenceView(sequence: TeachPicturePreviewData.request)
        .padding()
}

#Preview("Three actors, dark") {
    TeachSequenceView(sequence: TeachPicturePreviewData.login)
        .padding()
        .preferredColorScheme(.dark)
}

#Preview("Lost answer") {
    TeachSequenceView(sequence: TeachPicturePreviewData.lostAnswer)
        .padding()
}

#Preview("Largest type") {
    TeachSequenceView(sequence: TeachPicturePreviewData.login)
        .padding()
        .dynamicTypeSize(.accessibility5)
}
