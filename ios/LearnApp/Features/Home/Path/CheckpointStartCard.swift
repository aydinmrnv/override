import DesignSystem
import SwiftUI

/// The sheet from a checkpoint node (docs/19-screens.md, S30): what the checkpoint is, the
/// 80% mark, and Start. A locked checkpoint is a test out: passing skips ahead.
struct CheckpointStartCard: View {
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
                Group {
                    if node.state == .locked, node.testsOutOneUnit {
                        Text("Already know this? Pass and this unit will be marked complete.")
                    } else if node.state == .locked {
                        Text("Already know this? Pass to skip ahead. Every unit up to here will be marked complete.")
                    } else {
                        Text("\(node.questionCount) questions from the whole unit. Get 80% right to pass.")
                    }
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                facts
            }
            if node.state == .complete {
                PrimaryButton("Retake (half XP)", action: onStart)
            } else {
                PrimaryButton("Start checkpoint", action: onStart)
            }
            if let onNotNow { SecondaryButton("Not now", action: onNotNow) }
        }
    }

    private var facts: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            if let minutes = node.estimatedMinutes {
                Text("About \(minutes) min")
            }
            Text("No hearts needed")
            Text("Retry any time")
        }
        .font(LearnFont.footnote)
        .foregroundStyle(LearnColor.textSecondary)
    }
}

#Preview("Test out") {
    ScrollingSheetContent {
        CheckpointStartCard(
            node: PathModel.Node(id: "u06-cp", kind: .checkpoint, title: "Unit 6 checkpoint", state: .locked,
                                 lessonsInUnit: 6, estimatedMinutes: 8, questionCount: 13),
            onStart: {},
            onNotNow: {}
        )
    }
}

#Preview("Current, dark") {
    ScrollingSheetContent {
        CheckpointStartCard(
            node: PathModel.Node(id: "u06-cp", kind: .checkpoint, title: "Unit 6 checkpoint", state: .current,
                                 lessonsInUnit: 6, estimatedMinutes: 8, questionCount: 13),
            onStart: {},
            onNotNow: {}
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    ScrollingSheetContent {
        CheckpointStartCard(
            node: PathModel.Node(id: "u06-cp", kind: .checkpoint, title: "Unit 6 checkpoint", state: .complete,
                                 lessonsInUnit: 6, estimatedMinutes: 8, questionCount: 13),
            onStart: {},
            onNotNow: {}
        )
    }
    .dynamicTypeSize(.accessibility5)
}
