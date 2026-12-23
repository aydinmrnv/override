import DesignSystem
import Models
import SwiftUI

/// The picture of a teach card step (docs/05-exercise-types.md, "Pictures").
struct TeachVisualView: View {
    let visual: TeachStep.Visual
    var language: CodeLanguage = .plainText

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        switch visual {
        case .code(let lines, let highlighted):
            CodeBlock(lines, language: language, mode: highlighted.isEmpty ? .readOnly : .highlight(highlighted.map { .emphasis($0) }), wrapsLines: true)
        case .table(let table, let highlighted):
            // A table without a name compares things in words, so it isn't set in code type.
            DataTableView(table: table, highlighted: Set(highlighted), isCode: table.name != nil)
        case .flow(let flow):
            // In a list at accessibility text sizes, where a ring has no room for the words.
            if flow.loop == true, !dynamicTypeSize.isAccessibilitySize {
                TeachRingView(items: flow.items, active: flow.active)
                    .stageCard()
            } else {
                TeachFlowView(flow: flow)
            }
        case .note(let note):
            TextPanel(kind: .prompt, text: note.text, title: Text(verbatim: note.label))
        case .diagram(let diagram):
            TeachDiagramView(diagram: diagram)
        case .sequence(let sequence):
            TeachSequenceView(sequence: sequence)
        case .chart(let chart, let highlighted):
            TeachChartView(chart: chart, highlighted: Set(highlighted))
        case .scene(let scene):
            TeachSceneView(scene: scene)
                .stageCard()
        case .map(let map):
            TeachMapView(map: map)
                .stageCard()
        }
    }
}

/// Boxes joined by arrows, drawn like a System Design question that can't be tapped.
private struct TeachDiagramView: View {
    let diagram: TeachDiagram

    var body: some View {
        SystemDiagram(
            payload: SystemDesignPayload(mode: .find, prompt: "", nodes: diagram.nodes, rows: diagram.rows, links: diagram.links),
            box: { node in
                DiagramBox(
                    kind: node.kind, title: node.label, detail: node.detail,
                    status: diagram.active?.contains(node.id) == true ? .selected : .idle
                )
            }
        )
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
            if flow.loop == true, let first = flow.items.first {
                Label {
                    Text("Then back to: \(first)", comment: "Under the last step of a loop on a teach card. The value is the first step.")
                } icon: {
                    Image(systemName: "arrow.uturn.up")
                }
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.accent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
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
            .padding(.vertical, Spacing.xs)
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
