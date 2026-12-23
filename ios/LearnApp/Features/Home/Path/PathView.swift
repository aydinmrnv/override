import DesignSystem
import SwiftUI

/// The scrolling path (docs/19-screens.md, S8 item 5): each unit's header, then its nodes in
/// a gentle zigzag. Tapping a node opens its `PathNodeCard`, in a popover or a sheet. `onOpen`
/// starts (or replays) the lesson.
struct PathView: View {
    let model: PathModel
    /// Moves a node up when its card has no room below it.
    var scroll: ScrollViewProxy?
    let onOpen: (PathModel.Node) -> Void
    /// A free learner tapped a node in an early access unit: open the paywall.
    var onEarlyAccess: () -> Void = {}
    /// Opens the current node's card on its own, once: the end of onboarding (S7).
    var opensCurrentCard = false
    var onOpenedCurrentCard: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popoverNodeId: String?
    @State private var sheetNode: PathModel.Node?
    /// Opened once the sheet is gone, so a cover never opens over a sheet.
    @State private var nodeToOpen: PathModel.Node?
    /// Units under "More to learn" whose lessons show.
    @State private var expandedUnitIds: Set<String> = []
    /// First nodes too low on the screen for the card below them.
    @State private var crampedNodeIds: Set<String> = []

    var body: some View {
        // Lazy, so changing the text size only lays out the rows near the screen. The rows must be
        // built by `PathRowView.init` itself, not by a closure here (see its comment, issue #361).
        LazyVStack(spacing: Spacing.md) {
            ForEach(PathRow.rows(for: model, expandedUnitIds: expandedUnitIds), content: PathRowView.init(row:))
        }
        .environment(PathActions(popoverNodeId: $popoverNodeId, onSelect: select, onOpen: onOpen, onToggleUnit: toggle, onRoomChange: noteRoom))
        .task { await openCurrentCard() }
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
        } else if crampedNodeIds.contains(node.id), let scroll {
            Task { await makeRoom(for: node, scroll: scroll) }
        } else {
            popoverNodeId = node.id
        }
    }

    /// Scrolls the node up, then opens its card where the node ends up.
    private func makeRoom(for node: PathModel.Node, scroll: ScrollViewProxy) async {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: Motion.quick)) {
            scroll.scrollTo(node.id, anchor: .center)
        }
        try? await Task.sleep(for: .seconds(Motion.quick * 2))
        guard popoverNodeId == nil, sheetNode == nil else { return }
        popoverNodeId = node.id
    }

    private func noteRoom(_ nodeId: String, hasRoom: Bool) {
        if hasRoom { crampedNodeIds.remove(nodeId) } else { crampedNodeIds.insert(nodeId) }
    }

    private func toggle(_ unitId: String) {
        if expandedUnitIds.remove(unitId) == nil { expandedUnitIds.insert(unitId) }
    }

    /// Waits for the switch from onboarding and the scroll to the current node to finish, so the
    /// card points at the node where it ends up.
    private func openCurrentCard() async {
        guard opensCurrentCard else { return }
        try? await Task.sleep(for: .seconds(Motion.settle))
        guard !Task.isCancelled else { return }
        onOpenedCurrentCard()
        guard popoverNodeId == nil, sheetNode == nil,
              let current = model.units.flatMap(\.nodes).first(where: { $0.id == model.currentLessonId })
        else { return }
        select(current)
    }

    private func openPendingNode() {
        guard let node = nodeToOpen else { return }
        nodeToOpen = nil
        onOpen(node)
    }
}
