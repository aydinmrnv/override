import Brand
import DesignSystem
import SwiftUI

/// The popover from a boss level node (docs/19-screens.md, S32): the task, the step count,
/// and Start. Free learners try the first step, then see the paywall (S33).
struct BossStartCard: View {
    let node: PathModel.Node
    let onStart: () -> Void

    @Environment(PurchaseService.self) private var purchases: PurchaseService?

    private var isPaid: Bool { purchases?.isPaid ?? false }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(verbatim: node.title)
                    .font(LearnFont.headline)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("Boss level")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                if node.questionCount > 0 {
                    Text("\(node.questionCount) steps in one real task")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                if let minutes = node.estimatedMinutes {
                    Text("About \(minutes) min")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
            }
            button
            if !isPaid {
                Text("The full boss level is part of \(Brand.appName) \(Brand.paidPlanName).")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.card)
        .frame(minWidth: Size.popoverMinWidth)
    }

    @ViewBuilder
    private var button: some View {
        if node.state == .complete {
            PrimaryButton("Play again (half XP)", action: onStart)
        } else if isPaid {
            PrimaryButton("Start", action: onStart)
        } else {
            PrimaryButton("Try the first step free", action: onStart)
        }
    }
}

#Preview("Free") {
    BossStartCard(
        node: PathModel.Node(id: "u06-boss", kind: .boss, title: "Fact-check the news summary", state: .available,
                             lessonsInUnit: 6, estimatedMinutes: 6, questionCount: 4),
        onStart: {}
    )
}

#Preview("Beaten, dark") {
    BossStartCard(
        node: PathModel.Node(id: "u06-boss", kind: .boss, title: "Fact-check the news summary", state: .complete,
                             lessonsInUnit: 6, estimatedMinutes: 6, questionCount: 4),
        onStart: {}
    )
    .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    BossStartCard(
        node: PathModel.Node(id: "u06-boss", kind: .boss, title: "Fact-check the news summary", state: .available,
                             lessonsInUnit: 6, estimatedMinutes: 6, questionCount: 4),
        onStart: {}
    )
    .dynamicTypeSize(.accessibility5)
}
