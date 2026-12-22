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
            Label {
                Text(verbatim: SoftBreaks.adding(to: part.label))
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: Optional(part.kind).systemImage)
                    .foregroundStyle(LearnColor.textSecondary)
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
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) {
                Text(verbatim: item.label)
                Spacer(minLength: 0)
                value(item, isMarked: isMarked)
            }
            .lineLimit(1)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: SoftBreaks.adding(to: item.label))
                value(item, isMarked: isMarked)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(LearnFont.footnote)
        .foregroundStyle(isMarked ? LearnColor.stage : emphasis == .quiet ? LearnColor.textSecondary : LearnColor.textPrimary)
        .padding(.horizontal, Spacing.xxs)
        .padding(.vertical, Spacing.xxs / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isMarked ? LearnColor.stageMark : .clear, in: RoundedRectangle(cornerRadius: Radius.small / 2, style: .continuous))
    }

    @ViewBuilder private func value(_ item: TeachScene.Item, isMarked: Bool) -> some View {
        if let value = item.value {
            Text(verbatim: SoftBreaks.adding(to: value))
                .font(LearnFont.caption)
                .fontDesign(.monospaced)
                .foregroundStyle(isMarked ? LearnColor.stage : LearnColor.textSecondary)
        }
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
