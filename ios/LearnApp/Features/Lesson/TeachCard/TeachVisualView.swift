import DesignSystem
import Models
import SwiftUI

/// The picture of a teach card step: code, a table, a path with one part marked, or a note.
struct TeachVisualView: View {
    let visual: TeachStep.Visual
    var language: CodeLanguage = .plainText

    var body: some View {
        switch visual {
        case .code(let lines, let highlighted):
            CodeBlock(lines, language: language, mode: highlighted.isEmpty ? .readOnly : .highlight(highlighted.map { .emphasis($0) }))
        case .table(let table, let highlighted):
            DataTableView(table: table, highlighted: Set(highlighted))
        case .flow(let flow):
            TeachFlowView(flow: flow)
        case .note(let note):
            TextPanel(kind: .prompt, text: note.text, title: Text(verbatim: note.label))
        }
    }
}

/// A path from top to bottom, with the part the text talks about marked.
private struct TeachFlowView: View {
    let flow: TeachStep.Flow

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(flow.items.indices, id: \.self) { index in
                if index > 0 {
                    Image(systemName: "arrow.down")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .accessibilityHidden(true)
                }
                item(index)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func item(_ index: Int) -> some View {
        let isActive = index == flow.active
        let shape = RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
        return Text(verbatim: flow.items[index])
            .font(LearnFont.callout)
            .foregroundStyle(LearnColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            .padding(.horizontal, Spacing.sm)
            .background(LearnColor.surface, in: shape)
            .overlay(shape.strokeBorder(
                isActive ? LearnColor.accent : LearnColor.border,
                lineWidth: isActive ? OptionCardMetrics.emphasisBorderWidth : Size.borderWidth
            ))
            .accessibilityLabel(isActive ? Text("Highlighted: \(flow.items[index])") : Text(verbatim: flow.items[index]))
    }
}
