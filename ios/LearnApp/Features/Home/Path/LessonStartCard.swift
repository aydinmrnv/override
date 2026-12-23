import DesignSystem
import SwiftUI

/// The card from a lesson node (docs/19-screens.md, S9): title, "Lesson 2 of 6", the time,
/// and Start or Replay (half XP). Start with 0 hearts is handled by the caller (out of hearts).
struct LessonStartCard: View {
    let node: PathModel.Node
    let onStart: () -> Void
    /// Set when the card is in a sheet: adds "Not now".
    var onNotNow: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: node.title)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                if case .lesson(let number) = node.kind {
                    Text("Lesson \(number) of \(node.lessonsInUnit)")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if node.isOptional, node.state != .complete {
                    Text("Optional. Your plan works without it.")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let minutes = node.estimatedMinutes {
                    Text("About \(minutes) min")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if node.state == .complete {
                PrimaryButton("Replay (half XP)", action: onStart)
            } else {
                PrimaryButton("Start", action: onStart)
            }
            if let onNotNow { SecondaryButton("Not now", action: onNotNow) }
        }
    }
}

/// The note from a node that can't be opened yet: one short line.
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
        .fixedSize(horizontal: false, vertical: true)
    }
}

#Preview("Start") {
    LessonStartCard(
        node: PathModel.Node(id: "u01-l01", kind: .lesson(number: 1), title: "Your first session", state: .current,
                             lessonsInUnit: 5, estimatedMinutes: 5),
        onStart: {}
    )
    .padding(Spacing.card)
}

#Preview("Replay, dark") {
    LessonStartCard(
        node: PathModel.Node(id: "u01-l01", kind: .lesson(number: 1), title: "Your first session", state: .complete,
                             lessonsInUnit: 5, estimatedMinutes: 5),
        onStart: {}
    )
    .padding(Spacing.card)
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ScrollingSheetContent {
        LessonStartCard(
            node: PathModel.Node(id: "u01-l01", kind: .lesson(number: 1), title: "Your first session", state: .complete,
                                 lessonsInUnit: 5, estimatedMinutes: 5),
            onStart: {},
            onNotNow: {}
        )
    }
    .dynamicTypeSize(.accessibility5)
}
