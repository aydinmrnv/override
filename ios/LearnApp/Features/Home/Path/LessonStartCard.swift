import DesignSystem
import SwiftUI

/// The popover from a lesson node (docs/19-screens.md, S9): title, "Lesson 2 of 6", the time,
/// and Start or Replay (half XP). Start with 0 hearts is handled by the caller (out of hearts).
struct LessonStartCard: View {
    let node: PathModel.Node
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: node.title)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if case .lesson(let number) = node.kind {
                    Text("Lesson \(number) of \(node.lessonsInUnit)")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                if let minutes = node.estimatedMinutes {
                    Text("About \(minutes) min")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            if node.state == .complete {
                PrimaryButton("Replay (half XP)", action: onStart)
            } else {
                PrimaryButton("Start", action: onStart)
            }
        }
        .padding(Spacing.card)
        .frame(minWidth: Size.popoverMinWidth)
    }
}

/// The popover from a node that can't be opened yet: one short line.
struct PathNodeNote: View {
    let node: PathModel.Node

    var body: some View {
        Group {
            switch (node.kind, node.state) {
            case (.boss, .locked): Text("Pass this unit's checkpoint to unlock.")
            case (_, .locked): Text("Finish the lesson before this one.")
            default: Text("Coming soon.")
            }
        }
        .font(LearnFont.callout)
        .foregroundStyle(LearnColor.textPrimary)
        .padding(Spacing.card)
    }
}
