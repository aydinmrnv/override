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
}

/// An architecture diagram: rows of boxes joined by arrows, with an optional request traveling
/// between them (docs/05-exercise-types.md, System Design).
///
/// Rows stack vertically at accessibility text sizes; the arrows follow the boxes. VoiceOver
/// reads each box with what it connects to.
struct SystemDiagram: View {
    let payload: SystemDesignPayload
    let box: (SystemDesignPayload.Node) -> DiagramBox
    /// The box the request is at during a run.
    var requestAt: String?
    var requestFailed = false
    /// `nil` when boxes can't be tapped.
    var onTap: ((String) -> Void)?
    /// Drops a dragged component id on a slot. Returns whether it was taken.
    var onDrop: ((_ componentId: String, _ slotId: String) -> Bool)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: Spacing.lg) {
            ForEach(payload.rows, id: \.self) { row in
                rowLayout {
                    ForEach(row, id: \.self) { id in
                        if let node = payload.node(id: id) {
                            boxView(node)
                                .anchorPreference(key: BoxBounds.self, value: .bounds) { [id: $0] }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .backgroundPreferenceValue(BoxBounds.self) { bounds in
            GeometryReader { proxy in
                ForEach(payload.links, id: \.self) { link in
                    if let from = bounds[link.from], let to = bounds[link.to] {
                        arrow(from: proxy[from], to: proxy[to])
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
                        .position(x: rect.midX, y: rect.minY)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick * 2), value: requestAt)
        .padding(Spacing.sm)
        .background(LearnColor.surface, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
    }

    private var rowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.lg))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.md))
    }

    // MARK: Boxes

    @ViewBuilder
    private func boxView(_ node: SystemDesignPayload.Node) -> some View {
        let state = box(node)
        let label = DiagramBoxLabel(state: state)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spoken(node, state)))
            .accessibilityAddTraits(state.status == .selected ? .isSelected : [])
        if let onTap {
            let button = Button { onTap(node.id) } label: { label }
                .buttonStyle(.plain)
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
        case .empty: parts.append(String(localized: "empty slot", comment: "VoiceOver: a diagram box with nothing in it yet."))
        case .idle, .selected, .visited: break
        }
        let next = payload.links.filter { $0.from == node.id }.compactMap { payload.node(id: $0.to)?.label }
        if !next.isEmpty {
            let list = next.formatted(.list(type: .and))
            parts.append(String(localized: "connects to \(list)", comment: "VoiceOver: what a diagram box points at."))
        }
        return parts.joined(separator: ", ")
    }

    // MARK: Arrows

    private func arrow(from a: CGRect, to b: CGRect) -> Path {
        let start: CGPoint
        let end: CGPoint
        if b.minY >= a.maxY {
            start = CGPoint(x: a.midX, y: a.maxY)
            end = CGPoint(x: b.midX, y: b.minY)
        } else if a.minY >= b.maxY {
            start = CGPoint(x: a.midX, y: a.minY)
            end = CGPoint(x: b.midX, y: b.maxY)
        } else if b.minX >= a.maxX {
            start = CGPoint(x: a.maxX, y: a.midY)
            end = CGPoint(x: b.minX, y: b.midY)
        } else {
            start = CGPoint(x: a.minX, y: a.midY)
            end = CGPoint(x: b.maxX, y: b.midY)
        }
        let angle = atan2(end.y - start.y, end.x - start.x)
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        for side in [-1.0, 1.0] {
            let turned = angle + .pi + side * .pi / 6
            path.move(to: end)
            path.addLine(to: CGPoint(x: end.x + Spacing.xs * cos(turned), y: end.y + Spacing.xs * sin(turned)))
        }
        return path
    }

    private var requestDot: some View {
        Image(systemName: requestFailed ? "xmark.circle.fill" : "envelope.circle.fill")
            .font(LearnFont.title)
            .symbolRenderingMode(.palette)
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

/// What a box looks like: icon, name, detail, and a stop number or result icon.
private struct DiagramBoxLabel: View {
    let state: DiagramBox

    var body: some View {
        VStack(spacing: Spacing.xxs) {
            Image(systemName: state.status == .empty ? "plus" : state.kind.systemImage)
                .font(LearnFont.title)
                .foregroundStyle(iconColor)
            Text(verbatim: state.title)
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = state.detail {
                Text(verbatim: detail)
                    .font(LearnFont.caption)
                    .foregroundStyle(LearnColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, minHeight: Size.pathNode)
        .background(fill, in: shape)
        .background(LearnColor.surfaceElevated, in: shape)
        .overlay {
            shape.strokeBorder(border, style: StrokeStyle(
                lineWidth: state.status == .idle ? Size.borderWidth : OptionCardMetrics.emphasisBorderWidth,
                dash: state.status == .empty ? [Spacing.xs, Spacing.xxs] : []
            ))
        }
        .overlay(alignment: .topTrailing) { corner }
        .contentShape(shape)
    }

    @ViewBuilder private var corner: some View {
        if state.status == .correct || state.status == .incorrect {
            Image(systemName: state.status == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(LearnFont.callout)
                .foregroundStyle(border)
                .padding(Spacing.xxs)
        } else if let badge = state.badge {
            Text(verbatim: badge)
                .font(LearnFont.caption.weight(.bold))
                .foregroundStyle(LearnColor.textOnAccent)
                .padding(.horizontal, Spacing.xs)
                .padding(.vertical, Spacing.xxs / 2)
                .background(LearnColor.accent, in: Capsule())
                .padding(Spacing.xxs)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Radius.medium, style: .continuous)
    }

    private var border: Color {
        switch state.status {
        case .idle: LearnColor.border
        case .empty: LearnColor.textTertiary
        case .selected, .visited: LearnColor.accent
        case .correct: LearnColor.success
        case .incorrect: LearnColor.error
        }
    }

    private var fill: Color {
        switch state.status {
        case .idle, .empty: .clear
        case .selected, .visited, .correct, .incorrect: border.opacity(OptionCardMetrics.tintOpacity)
        }
    }

    private var iconColor: Color {
        switch state.status {
        case .idle, .empty: LearnColor.textSecondary
        case .selected, .visited, .correct, .incorrect: border
        }
    }
}

extension Optional where Wrapped == NodeKind {
    /// The SF Symbol for a box. A kind this build doesn't know gets a plain box.
    var systemImage: String {
        switch self?.rawValue {
        case "client": "iphone"
        case "dns": "signpost.right"
        case "cdn": "globe"
        case "loadBalancer": "arrow.triangle.branch"
        case "gateway": "lock.shield"
        case "server": "server.rack"
        case "worker": "gearshape.2"
        case "cache": "bolt"
        case "database": "cylinder.split.1x2"
        case "replica": "cylinder"
        case "queue": "tray.full"
        case "storage": "externaldrive"
        case "service": "shippingbox"
        case "agent": "sparkles"
        case "tool": "wrench.and.screwdriver"
        case "file": "doc.text"
        default: "square"
        }
    }
}
