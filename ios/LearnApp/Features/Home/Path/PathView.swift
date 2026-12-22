import DesignSystem
import SwiftUI

/// The scrolling path (docs/19-screens.md, S8 item 5): each unit's header, then its nodes in
/// a gentle zigzag. Tapping a node opens its `PathNodeCard`, in a popover or a sheet. `onOpen`
/// starts (or replays) the lesson.
struct PathView: View {
    let model: PathModel
    let onOpen: (PathModel.Node) -> Void
    /// A free learner tapped a node in an early access unit: open the paywall.
    var onEarlyAccess: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var popoverNodeId: String?
    @State private var sheetNode: PathModel.Node?
    /// Opened once the sheet is gone, so a cover never opens over a sheet.
    @State private var nodeToOpen: PathModel.Node?

    var body: some View {
        // Not lazy: SwiftUI measures a lazy stack on a background thread and calls the inner
        // `ForEach` closure there, but it is main actor only, so Swift stops the app (issue #361).
        VStack(spacing: Spacing.md) {
            ForEach(model.units) { unit in
                PathUnitHeader(unit: unit)
                ForEach(Array(unit.nodes.enumerated()), id: \.element.id) { index, node in
                    nodeView(node, isFirst: index == 0)
                        .offset(x: zigzagOffset(index))
                        .id(node.id)
                }
            }
            if model.isEverythingComplete {
                PlaceholderContent(
                    systemImage: "checkmark.seal",
                    title: Text("All done"),
                    message: Text("You've finished every unit. New ones land soon.")
                )
            }
        }
        .sheet(item: $sheetNode, onDismiss: openPendingNode) { node in
            ScrollingSheetContent {
                PathNodeCard(
                    node: node,
                    onStart: {
                        nodeToOpen = node
                        sheetNode = nil
                    },
                    onClose: { sheetNode = nil }
                )
            }
        }
    }

    private func nodeView(_ node: PathModel.Node, isFirst: Bool) -> some View {
        PathNodeView(node: node) { select(node) }
            // Below a unit's first node, so the card never covers half of the unit's header.
            .popover(isPresented: isSelected(node), arrowEdge: isFirst ? .top : .bottom) {
                PathNodeCard(node: node, onStart: {
                    popoverNodeId = nil
                    onOpen(node)
                })
                .padding(Spacing.card)
                // A set width, so the popover knows how tall wrapped text is.
                .frame(width: Size.popoverWidth, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
    }

    private func select(_ node: PathModel.Node) {
        if node.isEarlyAccessLocked {
            onEarlyAccess()
        } else if PathNodeCard.opensAsSheet(node, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) {
            sheetNode = node
        } else {
            popoverNodeId = node.id
        }
    }

    private func isSelected(_ node: PathModel.Node) -> Binding<Bool> {
        Binding(
            get: { popoverNodeId == node.id },
            set: { if !$0, popoverNodeId == node.id { popoverNodeId = nil } }
        )
    }

    private func openPendingNode() {
        guard let node = nodeToOpen else { return }
        nodeToOpen = nil
        onOpen(node)
    }

    /// The zigzag is visual only (reading order stays top to bottom), and straightens out at
    /// accessibility text sizes so long titles have room.
    private func zigzagOffset(_ index: Int) -> CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize else { return 0 }
        let pattern: [CGFloat] = [0, 1, 0, -1]
        return pattern[index % pattern.count] * Spacing.xl
    }
}
