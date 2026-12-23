import DesignSystem
import Models
import SwiftUI

/// One row of the path: a heading, a unit's header, or a node.
nonisolated struct PathRow: Identifiable, Hashable, Sendable {
    nonisolated enum Kind: Hashable, Sendable {
        /// `isExpanded` is nil when the unit's nodes always show.
        case unit(PathModel.UnitSection, isExpanded: Bool?)
        /// "Earlier units", before the units the learner has passed.
        case earlier
        /// "More to learn", before the units outside the plan.
        case more
        case topic(PlanTopic?)
        /// First and last in its unit: the line between the nodes starts and ends there.
        case node(PathModel.Node, isFirst: Bool, isLast: Bool)
    }

    /// The unit's or node's id, so the path can scroll to it.
    let id: String
    let kind: Kind

    /// The rows under the header (`PathHero`), which stands for the unit with the current node: that
    /// unit's nodes, the units after it, the plan's units before it under "Earlier units", and the
    /// units outside the plan under "More to learn". The last two show only their unit headers until
    /// the learner opens them (`expandedUnitIds`).
    static func rows(for model: PathModel, expandedUnitIds: Set<String> = []) -> [PathRow] {
        let current = model.currentUnit
        var rows = current.map(nodes(of:)) ?? []
        for unit in model.units where unit.isInPlan && unit.number > (current?.number ?? 0) {
            rows.append(PathRow(id: unit.id, kind: .unit(unit, isExpanded: nil)))
            rows += nodes(of: unit)
        }
        func folded(_ unit: PathModel.UnitSection) -> [PathRow] {
            let isExpanded = expandedUnitIds.contains(unit.id)
            return [PathRow(id: unit.id, kind: .unit(unit, isExpanded: isExpanded))] + (isExpanded ? nodes(of: unit) : [])
        }
        let earlier = model.units.filter { $0.isInPlan && $0.number < (current?.number ?? 0) }
        if !earlier.isEmpty { rows.append(PathRow(id: "earlier", kind: .earlier)) }
        rows += earlier.flatMap(folded)

        let more = model.units.filter { !$0.isInPlan && $0.id != current?.id }
        if !more.isEmpty { rows.append(PathRow(id: "more", kind: .more)) }
        for (index, unit) in more.enumerated() {
            if index == 0 || more[index - 1].topic != unit.topic {
                rows.append(PathRow(id: "topic-\(unit.topic?.rawValue ?? "other")", kind: .topic(unit.topic)))
            }
            rows += folded(unit)
        }
        return rows
    }

    private static func nodes(of unit: PathModel.UnitSection) -> [PathRow] {
        unit.nodes.enumerated().map { index, node in
            PathRow(id: node.id, kind: .node(node, isFirst: index == 0, isLast: index == unit.nodes.count - 1))
        }
    }
}

/// What the rows need from `PathView`.
final class PathActions: Observable {
    let popoverNodeId: Binding<String?>
    let onSelect: (PathModel.Node) -> Void
    let onOpen: (PathModel.Node) -> Void
    /// Shows or hides the lessons of a unit under "More to learn", by unit id.
    let onToggleUnit: (String) -> Void
    /// Whether a unit's first node has room for its card below it, by node id.
    let onRoomChange: (String, Bool) -> Void

    init(
        popoverNodeId: Binding<String?>,
        onSelect: @escaping (PathModel.Node) -> Void,
        onOpen: @escaping (PathModel.Node) -> Void,
        onToggleUnit: @escaping (String) -> Void = { _ in },
        onRoomChange: @escaping (String, Bool) -> Void = { _, _ in }
    ) {
        self.popoverNodeId = popoverNodeId
        self.onSelect = onSelect
        self.onOpen = onOpen
        self.onToggleUnit = onToggleUnit
        self.onRoomChange = onRoomChange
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
        case .unit(let unit, let isExpanded):
            PathUnitHeader(unit: unit, isExpanded: isExpanded)
        case .earlier:
            PathEarlierHeader()
        case .more:
            PathMoreHeader()
        case .topic(let topic):
            PathTopicHeader(topic: topic)
        case .node(let node, let isFirst, let isLast):
            PathNodeRow(node: node, isFirst: isFirst, isLast: isLast)
        }
    }
}

/// A node with its popover.
private struct PathNodeRow: View {
    let node: PathModel.Node
    let isFirst: Bool
    let isLast: Bool

    @Environment(PathActions.self) private var actions
    /// The height of a lesson card and its arrow.
    @ScaledMetric private var cardHeight = Size.popoverRoom

    var body: some View {
        PathNodeView(node: node, isLast: isLast) { actions.onSelect(node) }
            // Below a unit's first node, so the card never covers half of the unit's header.
            .popover(isPresented: isSelected, arrowEdge: isFirst ? .top : .bottom) {
                PathNodeCard(node: node, onStart: {
                    actions.popoverNodeId.wrappedValue = nil
                    actions.onOpen(node)
                })
                .padding(Spacing.card)
                // A set width, so the popover knows how tall wrapped text is.
                .frame(width: Size.popoverWidth, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
            .onGeometryChange(for: Bool.self) { [isFirst, cardHeight] geometry in
                guard isFirst, let visible = geometry.bounds(of: .scrollView) else { return true }
                return visible.maxY - geometry.size.height >= cardHeight
            } action: { actions.onRoomChange(node.id, $0) }
    }

    private var isSelected: Binding<Bool> {
        let selected = actions.popoverNodeId
        return Binding(
            get: { selected.wrappedValue == node.id },
            set: { if !$0, selected.wrappedValue == node.id { selected.wrappedValue = nil } }
        )
    }
}
