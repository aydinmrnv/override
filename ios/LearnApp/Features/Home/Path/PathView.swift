import DesignSystem
import SwiftUI

/// The scrolling path (docs/19-screens.md, S8 item 5): each unit's header, then its nodes in
/// a gentle zigzag. Tapping a node opens its popover: the start card for current and complete
/// lessons, the checkpoint card (S30) for checkpoints, the boss card (S32) for boss levels, a
/// short note otherwise. `onOpen` starts (or replays) the lesson.
struct PathView: View {
    let model: PathModel
    let onOpen: (PathModel.Node) -> Void
    /// A free learner tapped a node in an early access unit: open the paywall.
    var onEarlyAccess: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedNodeId: String?

    var body: some View {
        LazyVStack(spacing: Spacing.md) {
            ForEach(model.units) { unit in
                PathUnitHeader(unit: unit)
                ForEach(Array(unit.nodes.enumerated()), id: \.element.id) { index, node in
                    nodeView(node)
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
    }

    private func nodeView(_ node: PathModel.Node) -> some View {
        PathNodeView(node: node) {
            if node.isEarlyAccessLocked {
                onEarlyAccess()
            } else {
                selectedNodeId = node.id
            }
        }
            .popover(isPresented: isSelected(node)) {
                Group {
                    if node.kind == .checkpoint, node.isPlayable {
                        CheckpointStartCard(node: node) {
                            selectedNodeId = nil
                            onOpen(node)
                        }
                    } else if node.kind == .boss, node.isPlayable {
                        BossStartCard(node: node) {
                            selectedNodeId = nil
                            onOpen(node)
                        }
                    } else if node.isPlayable {
                        LessonStartCard(node: node) {
                            selectedNodeId = nil
                            onOpen(node)
                        }
                    } else {
                        PathNodeNote(node: node)
                    }
                }
                .presentationCompactAdaptation(.popover)
            }
    }

    private func isSelected(_ node: PathModel.Node) -> Binding<Bool> {
        Binding(
            get: { selectedNodeId == node.id },
            set: { if !$0, selectedNodeId == node.id { selectedNodeId = nil } }
        )
    }

    /// The zigzag is visual only (reading order stays top to bottom), and straightens out at
    /// accessibility text sizes so long titles have room.
    private func zigzagOffset(_ index: Int) -> CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize else { return 0 }
        let pattern: [CGFloat] = [0, 1, 0, -1]
        return pattern[index % pattern.count] * Spacing.xl
    }
}
