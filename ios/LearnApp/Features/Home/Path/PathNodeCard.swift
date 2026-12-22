import DesignSystem
import SwiftUI

/// What a tap on a path node opens: the start card for lessons (S9), the checkpoint card
/// (S30), the boss card (S32), or a short note for a node that can't be opened yet.
struct PathNodeCard: View {
    let node: PathModel.Node
    let onStart: () -> Void
    /// Set when the card is in a sheet: adds the button that closes it.
    var onClose: (() -> Void)?

    var body: some View {
        if !node.isPlayable {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                PathNodeNote(node: node)
                if let onClose { SecondaryButton("Close", action: onClose) }
            }
        } else {
            switch node.kind {
            case .checkpoint: CheckpointStartCard(node: node, onStart: onStart, onNotNow: onClose)
            case .boss: BossStartCard(node: node, onStart: onStart, onNotNow: onClose)
            case .lesson: LessonStartCard(node: node, onStart: onStart, onNotNow: onClose)
            }
        }
    }

    /// Checkpoint and boss cards are sheets (S30, S32). Lesson cards and notes are popovers
    /// (S9), except at accessibility text sizes, where a popover is too small to hold them.
    static func opensAsSheet(_ node: PathModel.Node, isAccessibilitySize: Bool) -> Bool {
        if isAccessibilitySize { return true }
        guard node.isPlayable else { return false }
        return node.kind == .checkpoint || node.kind == .boss
    }
}
