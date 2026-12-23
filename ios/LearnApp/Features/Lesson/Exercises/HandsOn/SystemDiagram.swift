import DesignSystem
import Models
import SwiftUI

/// How one box of a system diagram looks right now. Built by the exercise view, so the diagram
/// itself never knows what is right.
struct DiagramBox: Hashable {
    enum Status: Hashable {
        case idle
        /// An empty slot, waiting for a component.
        case empty
        /// The slot the next component goes into, or a picked box.
        case selected
        /// The request passed through here.
        case visited
        case correct
        case incorrect
    }

    var kind: NodeKind?
    var title: String
    var detail: String?
    /// Stop numbers in trace mode, such as "2" or "1, 5".
    var badge: String?
    var status: Status
    /// A slot with nothing in it, whether or not the next part goes there.
    var isEmptySlot = false
    /// A slot whose part a tap takes back.
    var isRemovable = false
    /// Counts up with every wrong tap on this box. Each one shakes it.
    var shakes = 0
}

/// An architecture diagram: rows of boxes joined by arrows, with an optional request traveling
/// between them (docs/05-exercise-types.md, System Design).
///
/// An arrow that skips a row runs down the side, so it never passes behind a box and looks like
/// it starts there. Boxes stack in one column at accessibility text sizes, and boxes of the same
/// row then share an outline. VoiceOver reads each box with what it connects to.
struct SystemDiagram: View {
    let payload: SystemDesignPayload
    let box: (SystemDesignPayload.Node) -> DiagramBox
    /// The box the request is at during a run.
    var requestAt: String?
    var requestFailed = false
    /// Counts up to make the request bounce where it is.
    var requestNudges = 0
    /// `nil` when boxes can't be tapped.
    var onTap: ((String) -> Void)?
    /// Drops a dragged component id on a slot. Returns whether it was taken.
    var onDrop: ((_ componentId: String, _ slotId: String) -> Bool)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ForEach(payload.rows, id: \.self) { row in
                rowView(row)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.trailing, DiagramRoutes.gutterWidth(lanes: routes.laneCount))
        .backgroundPreferenceValue(BoxBounds.self) { bounds in
            GeometryReader { proxy in
                ForEach(payload.links, id: \.self) { link in
                    if let from = bounds[link.from], let to = bounds[link.to] {
                        path(for: link, from: proxy[from], to: proxy[to], width: proxy.size.width)
                            .stroke(
                                LearnColor.textTertiary,
                                style: StrokeStyle(
                                    lineWidth: OptionCardMetrics.emphasisBorderWidth,
                                    lineCap: .round,
                                    dash: link.dashed == true ? [Spacing.xs, Spacing.xs] : []
                                )
                            )
                    }
                }
            }
            .accessibilityHidden(true)
        }
        .overlayPreferenceValue(BoxBounds.self) { bounds in
            GeometryReader { proxy in
                if let requestAt, let anchor = bounds[requestAt] {
                    let rect = proxy[anchor]
                    requestDot
                        // On the lower corner, so it never covers the box's icon, name or stop number.
                        .position(x: rect.minX + Spacing.xs, y: rect.maxY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick * 2), value: requestAt)
    }

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }
    private var routes: DiagramRoutes { DiagramRoutes(payload, isStacked: isStacked) }

    @ViewBuilder
    private func rowView(_ row: [String]) -> some View {
        if isStacked, row.count > 1 {
            VStack(spacing: Spacing.sm) { boxes(row) }
                .fixedSize(horizontal: false, vertical: true)
                .padding(Spacing.xs)
                .overlay {
                    RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
                        .strokeBorder(LearnColor.stageLine, lineWidth: OptionCardMetrics.emphasisBorderWidth)
                }
        } else {
            HStack(spacing: Spacing.md) { boxes(row) }
                // All boxes are as tall as the tallest, so arrows between them are level.
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func boxes(_ row: [String]) -> some View {
        ForEach(row, id: \.self) { id in
            if let node = payload.node(id: id) {
                boxView(node)
                    .anchorPreference(key: BoxBounds.self, value: .bounds) { [id: $0] }
            }
        }
    }

    private func path(for link: SystemDesignPayload.Link, from: CGRect, to: CGRect, width: CGFloat) -> Path {
        let routes = self.routes
        return if let lane = routes.lane(of: link) {
            DiagramArrow.aroundTheSide(
                from: from, fromSide: routes.isAtTheSide(link.from),
                to: to, toSide: routes.isAtTheSide(link.to),
                laneX: width - CGFloat(routes.laneCount - 1 - lane) * Spacing.xs, lane: lane
            )
        } else if routes.runsBelowRow(link) {
            DiagramArrow.belowRow(from: from, to: to)
        } else {
            DiagramArrow.direct(from: from, to: to)
        }
    }

    // MARK: Boxes

    @ViewBuilder
    private func boxView(_ node: SystemDesignPayload.Node) -> some View {
        let state = box(node)
        let label = DiagramBoxLabel(state: state)
            .shake(times: state.shakes)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spoken(node, state)))
            .accessibilityAddTraits(state.status == .selected ? .isSelected : [])
        if let onTap {
            let button = Button { onTap(node.id) } label: { label }
                .buttonStyle(.plain)
                .accessibilityHint(state.isRemovable ? Text("Takes this part out") : Text(verbatim: ""))
            if node.isSlot, let onDrop {
                button.dropDestination(for: String.self) { items, _ in
                    items.first.map { onDrop($0, node.id) } ?? false
                }
            } else {
                button
            }
        } else {
            label
        }
    }

    /// "Cache, 98% CPU, stop 2, connects to Database".
    private func spoken(_ node: SystemDesignPayload.Node, _ state: DiagramBox) -> String {
        var parts = [state.title]
        if let detail = state.detail { parts.append(detail) }
        if let badge = state.badge { parts.append(String(localized: "stop \(badge)", comment: "VoiceOver: the order of a box in a request's path.")) }
        switch state.status {
        case .correct: parts.append(String(localized: "correct", comment: "VoiceOver: a diagram box that is right."))
        case .incorrect: parts.append(String(localized: "incorrect", comment: "VoiceOver: a diagram box that is wrong."))
        case .idle, .empty, .selected, .visited: break
        }
        if state.isEmptySlot {
            parts.append(String(localized: "empty slot", comment: "VoiceOver: a diagram box with nothing in it yet."))
        }
        let next = payload.links.filter { $0.from == node.id }.compactMap { payload.node(id: $0.to)?.label }
        if !next.isEmpty {
            let list = next.formatted(.list(type: .and))
            parts.append(String(localized: "connects to \(list)", comment: "VoiceOver: what a diagram box points at."))
        }
        return parts.joined(separator: ", ")
    }

    private var requestDot: some View {
        Image(systemName: requestFailed ? "xmark.circle.fill" : "envelope.circle.fill")
            .font(LearnFont.title)
            .symbolRenderingMode(.palette)
            .symbolEffect(.bounce, options: .speed(1.5), value: reduceMotion ? 0 : requestNudges)
            .foregroundStyle(LearnColor.background, requestFailed ? LearnColor.error : LearnColor.accent)
    }
}

/// The bounds of every box, by node id, so arrows and the request can find them.
private nonisolated struct BoxBounds: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}
