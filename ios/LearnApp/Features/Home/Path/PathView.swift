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
        // Lazy, so changing the text size only lays out the rows near the screen. The rows must be
        // built by `PathRowView.init` itself, not by a closure here (see its comment, issue #361).
        LazyVStack(spacing: Spacing.md) {
            ForEach(PathRow.rows(for: model), content: PathRowView.init(row:))
        }
        .environment(PathActions(popoverNodeId: $popoverNodeId, onSelect: select, onOpen: onOpen))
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

    private func select(_ node: PathModel.Node) {
        if node.isEarlyAccessLocked {
            onEarlyAccess()
        } else if PathNodeCard.opensAsSheet(node, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) {
            sheetNode = node
        } else {
            popoverNodeId = node.id
        }
    }

    private func openPendingNode() {
        guard let node = nodeToOpen else { return }
        nodeToOpen = nil
        onOpen(node)
    }
}
