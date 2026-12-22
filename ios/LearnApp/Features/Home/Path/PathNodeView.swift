import DesignSystem
import SwiftUI

/// One lesson, checkpoint or boss level on the path (docs/19-screens.md, S8, node states): its
/// mark, its title and a short line, with a line down to the next one. The parent decides what a
/// tap does; this view only draws the state and reads it to VoiceOver.
struct PathNodeView: View {
    let node: PathModel.Node
    /// The last of its unit: no line below it.
    var isLast = false
    let onTap: () -> Void

    /// The mark grows with the text size, up to `Size.pathNodeMax`.
    @ScaledMetric(relativeTo: .body) private var scaledDiameter = Size.pathNode

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: Spacing.sm) {
                PathNodeMark(node: node, diameter: diameter)
                VStack(alignment: .leading, spacing: Spacing.xxs / 2) {
                    title
                        .font(LearnFont.rowTitle)
                        .foregroundStyle(LearnColor.textPrimary)
                    if let detail {
                        detail
                            .font(LearnFont.footnote)
                            .foregroundStyle(node.state == .current ? LearnColor.accent : LearnColor.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: diameter, alignment: .leading)
            }
            .padding(.vertical, Self.verticalPadding)
            .background(alignment: .topLeading) { if !isLast { line } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }

    private static let verticalPadding = Spacing.sm

    private var diameter: CGFloat { min(max(scaledDiameter, Size.pathNode), Size.pathNodeMax) }

    /// From below this mark to just above the next one.
    private var line: some View {
        Capsule()
            .fill(node.state == .complete ? LearnColor.accent : LearnColor.textTertiary.opacity(Opacity.track))
            .frame(width: Size.pathLine)
            .padding(.top, Self.verticalPadding + diameter + Spacing.xxs)
            .padding(.bottom, Spacing.xxs - Self.verticalPadding)
            .padding(.leading, (diameter - Size.pathLine) / 2)
    }

    private var title: Text {
        switch node.kind {
        case .lesson: Text(verbatim: node.title)
        case .checkpoint: Text("Checkpoint")
        case .boss: Text("Boss level")
        }
    }

    private var detail: Text? {
        if node.isEarlyAccessLocked { return minutes }
        switch node.state {
        case .complete: return Text("Done")
        case .current: return Text("You are here")
        case .comingSoon: return Text("Coming soon.")
        case .available, .locked:
            if node.kind == .checkpoint { return Text("Already know this? Test out") }
            if node.isOptional || node.kind == .boss { return Text("Optional") }
            return minutes
        }
    }

    private var minutes: Text? { node.estimatedMinutes.map { Text("\($0) min") } }

    private var accessibilityLabel: Text {
        let state: Text = switch node.state {
        case .current: Text("current")
        case .available: Text("available")
        case .complete: Text("complete")
        case .locked: Text("locked")
        case .comingSoon: Text("coming soon")
        }
        switch node.kind {
        case .lesson(let number):
            let label = Text("Lesson \(number), \(node.title), \(state)")
            return node.isOptional ? Text("\(label), optional") : label
        case .checkpoint:
            return Text("Checkpoint, \(state)")
        case .boss:
            return Text("Boss level, \(state)")
        }
    }

    private var accessibilityHint: Text {
        if node.kind == .checkpoint, node.state == .locked { return Text("Test out") }
        return switch node.state {
        case .current, .available: Text("Start")
        case .complete: Text("Replay")
        case .locked, .comingSoon: Text("")
        }
    }
}

/// A path whose current lesson can be finished with a tap, to look at the change (previews and
/// `-UITestScreen path-advance`).
struct PathAdvancePreview: View {
    @State private var done = 1

    var body: some View {
        VStack(spacing: 0) {
            ForEach(1..<5) { number in
                PathNodeView(node: PathModel.Node(
                    id: "n\(number)", kind: .lesson(number: number), title: "Lesson \(number)",
                    state: number <= done ? .complete : number == done + 1 ? .current : .locked,
                    lessonsInUnit: 4, estimatedMinutes: 5
                )) {
                    withAnimation(.spring(duration: Motion.advance, bounce: Motion.advanceBounce)) { done += 1 }
                }
            }
        }
        .padding(.horizontal, Spacing.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LearnColor.background)
    }
}

#Preview("Finish a lesson") { PathAdvancePreview() }

private struct PathNodePreviewColumn: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                PathNodeView(node: node(.lesson(number: 1), .complete)) {}
                PathNodeView(node: node(.lesson(number: 2), .current)) {}
                PathNodeView(node: node(.lesson(number: 3), .locked)) {}
                PathNodeView(node: node(.checkpoint, .locked)) {}
                PathNodeView(node: node(.boss, .locked), isLast: true) {}
            }
            .frame(maxWidth: .infinity)
            .padding(Spacing.screen)
        }
        .background(LearnColor.background)
    }

    private func node(_ kind: PathModel.Node.Kind, _ state: PathModel.Node.State) -> PathModel.Node {
        PathModel.Node(id: "n", kind: kind, title: "Your first session", state: state, lessonsInUnit: 5, estimatedMinutes: 5)
    }
}

#Preview("Light") { PathNodePreviewColumn() }

#Preview("Dark") { PathNodePreviewColumn().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { PathNodePreviewColumn().dynamicTypeSize(.accessibility5) }
