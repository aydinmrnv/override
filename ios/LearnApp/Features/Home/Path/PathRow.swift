import DesignSystem
import SwiftUI

/// One row of the path: a unit's header, a node, or the note at the end.
nonisolated struct PathRow: Identifiable, Hashable, Sendable {
    nonisolated enum Kind: Hashable, Sendable {
        case unit(PathModel.UnitSection)
        /// `index` is the node's place in its unit.
        case node(PathModel.Node, index: Int)
        case allDone
    }

    /// The unit's or node's id, so the path can scroll to it.
    let id: String
    let kind: Kind

    /// Every row in path order.
    static func rows(for model: PathModel) -> [PathRow] {
        var rows = model.units.flatMap { unit in
            [PathRow(id: unit.id, kind: .unit(unit))]
                + unit.nodes.enumerated().map { PathRow(id: $1.id, kind: .node($1, index: $0)) }
        }
        if model.isEverythingComplete { rows.append(PathRow(id: "all-done", kind: .allDone)) }
        return rows
    }
}

/// What the rows need from `PathView`.
final class PathActions: Observable {
    let popoverNodeId: Binding<String?>
    let onSelect: (PathModel.Node) -> Void
    let onOpen: (PathModel.Node) -> Void

    init(popoverNodeId: Binding<String?>, onSelect: @escaping (PathModel.Node) -> Void, onOpen: @escaping (PathModel.Node) -> Void) {
        self.popoverNodeId = popoverNodeId
        self.onSelect = onSelect
        self.onOpen = onOpen
    }
}

/// Draws one `PathRow`.
///
/// SwiftUI can measure a lazy stack on a background thread and build its rows there. Code that is
/// main actor only then stops the app (issue #361), so `init` is `nonisolated` and takes only the
/// row. Everything else comes from the environment, which `body` reads on the main thread.
struct PathRowView: View {
    nonisolated let row: PathRow

    nonisolated init(row: PathRow) {
        self.row = row
    }

    var body: some View {
        switch row.kind {
        case .unit(let unit):
            PathUnitHeader(unit: unit)
        case .node(let node, let index):
            PathNodeRow(node: node, index: index)
        case .allDone:
            PlaceholderContent(
                systemImage: "checkmark.seal",
                title: Text("All done"),
                message: Text("You've finished every unit. New ones land soon.")
            )
        }
    }
}

/// A node with its popover, moved sideways by the zigzag.
private struct PathNodeRow: View {
    let node: PathModel.Node
    let index: Int

    @Environment(PathActions.self) private var actions
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        PathNodeView(node: node) { actions.onSelect(node) }
            // Below a unit's first node, so the card never covers half of the unit's header.
            .popover(isPresented: isSelected, arrowEdge: index == 0 ? .top : .bottom) {
                PathNodeCard(node: node, onStart: {
                    actions.popoverNodeId.wrappedValue = nil
                    actions.onOpen(node)
                })
                .padding(Spacing.card)
                // A set width, so the popover knows how tall wrapped text is.
                .frame(width: Size.popoverWidth, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
            .offset(x: zigzagOffset)
    }

    private var isSelected: Binding<Bool> {
        let selected = actions.popoverNodeId
        return Binding(
            get: { selected.wrappedValue == node.id },
            set: { if !$0, selected.wrappedValue == node.id { selected.wrappedValue = nil } }
        )
    }

    /// The zigzag is visual only (reading order stays top to bottom), and straightens out at
    /// accessibility text sizes so long titles have room.
    private var zigzagOffset: CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize else { return 0 }
        let pattern: [CGFloat] = [0, 1, 0, -1]
        return pattern[index % pattern.count] * Spacing.xl
    }
}
