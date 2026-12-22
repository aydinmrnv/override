import DesignSystem
import Models
import SwiftUI

/// One part of a scene: a white browser window with a page in it, or a dark box with a name.
struct TeachScenePartView: View {
    enum Emphasis {
        case normal
        /// The text talks about it.
        case active
        /// Nothing happens here in this step.
        case quiet
    }

    let part: TeachScene.Part
    let emphasis: Emphasis

    var body: some View {
        Group {
            if let address = part.address {
                window(address)
            } else {
                box
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    private var outline: some View {
        shape.strokeBorder(
            emphasis == .active ? LearnColor.stageMark : LearnColor.stageLine,
            lineWidth: emphasis == .active ? OptionCardMetrics.emphasisBorderWidth : Size.borderWidth
        )
    }

    // MARK: Browser window

    /// What the visitor sees, so it is a light page in dark mode too.
    private func window(_ address: String) -> some View {
        VStack(spacing: 0) {
            Text(verbatim: SoftBreaks.adding(to: address))
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.xxs)
                .background(LearnColor.surface, in: Capsule())
                .padding(Spacing.xs)
                .background(LearnColor.border)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                content
                if let button = part.button {
                    Text(verbatim: button)
                        .font(LearnFont.footnote.weight(.semibold))
                        .foregroundStyle(LearnColor.textOnAccent)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.xs)
                        .padding(.vertical, Spacing.xxs)
                        .background(LearnColor.accent, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
                }
            }
            .padding(Spacing.xs)
            .frame(maxWidth: .infinity, minHeight: Size.pathNode, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(LearnColor.surface)
        .environment(\.colorScheme, .light)
        .clipShape(shape)
        .overlay { outline }
    }

    // MARK: Box

    private var box: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xxs) {
                Image(systemName: Optional(part.kind).systemImage)
                    .foregroundStyle(LearnColor.textSecondary)
                Text(verbatim: SoftBreaks.adding(to: part.label))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(LearnFont.footnote.weight(.semibold))
            .foregroundStyle(emphasis == .quiet ? LearnColor.textSecondary : LearnColor.textPrimary)
            content
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: Size.pathNode, maxHeight: .infinity, alignment: .topLeading)
        .background(emphasis == .quiet ? LearnColor.stage : LearnColor.stagePanel, in: shape)
        .overlay { outline }
    }

    // MARK: Inside

    @ViewBuilder private var content: some View {
        if let text = part.text {
            Text(verbatim: text)
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        if let items = part.items {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(items.indices, id: \.self) { item(items[$0], isMarked: $0 == part.marked) }
            }
        }
        if let detail = part.detail {
            Text(verbatim: SoftBreaks.adding(to: detail))
                .font(LearnFont.caption)
                .fontDesign(.monospaced)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The name and its value on one line where they fit, below each other where they don't.
    private func item(_ item: TeachScene.Item, isMarked: Bool) -> some View {
        SceneItemLayout {
            Text(verbatim: SoftBreaks.adding(to: item.label))
                .fixedSize(horizontal: false, vertical: true)
            if let value = item.value {
                Text(verbatim: SoftBreaks.adding(to: value))
                    .font(LearnFont.caption)
                    .fontDesign(.monospaced)
                    .foregroundStyle(isMarked ? LearnColor.stage : LearnColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(LearnFont.footnote)
        .foregroundStyle(isMarked ? LearnColor.stage : emphasis == .quiet ? LearnColor.textSecondary : LearnColor.textPrimary)
        .padding(.horizontal, Spacing.xxs)
        .padding(.vertical, Spacing.xxs / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isMarked ? LearnColor.stageMark : .clear, in: RoundedRectangle(cornerRadius: Radius.small / 2, style: .continuous))
    }

    // MARK: VoiceOver

    /// "Web server, 203.0.113.7". A marked item is read as highlighted, and so is a part the
    /// text talks about when none of its items is.
    private var spoken: Text {
        let items: [String?] = (part.items ?? []).enumerated().map { index, item in
            let line = [item.label, item.value].compactMap(\.self).joined(separator: " ")
            return index == part.marked ? String(localized: "Highlighted: \(line)") : line
        }
        let line = ([part.label, part.address, part.text] + items + [part.button, part.detail])
            .compactMap(\.self)
            .joined(separator: ", ")
        return emphasis == .active && part.marked == nil ? Text("Highlighted: \(line)") : Text(verbatim: line)
    }
}

/// A name with its value at the other end of the line, or below it when they don't both fit.
/// One layout instead of two in a `ViewThatFits`, so the texts stay the same views while the
/// text size changes.
private nonisolated struct SceneItemLayout: Layout {
    private func fits(_ sizes: [CGSize], in width: CGFloat) -> Bool {
        sizes.map(\.width).reduce(0, +) + Spacing.xs * CGFloat(sizes.count - 1) <= width
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width ?? ideal.map(\.width).reduce(0, +) + Spacing.xs * CGFloat(max(ideal.count - 1, 0))
        if fits(ideal, in: width) { return CGSize(width: width, height: ideal.map(\.height).max() ?? 0) }
        let wrapped = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
        return CGSize(width: width, height: wrapped.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified) }
        if fits(ideal, in: bounds.width) {
            for (index, subview) in subviews.enumerated() {
                let x = index == 0 ? bounds.minX : bounds.maxX - ideal[index].width
                subview.place(at: CGPoint(x: x, y: bounds.midY), anchor: .leading, proposal: .unspecified)
            }
            return
        }
        var y = bounds.minY
        for subview in subviews {
            let offer = ProposedViewSize(width: bounds.width, height: nil)
            subview.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: offer)
            y += subview.sizeThatFits(offer).height
        }
    }
}
