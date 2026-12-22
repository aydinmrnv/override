import Brand
import DesignSystem
import Grading
import Models
import SwiftUI

/// A finished Prompt Duel attempt, kept while the learner tries again.
struct PromptDuelAttempt {
    let prompt: String
    let response: PromptDuelResponse
    let gotWhatWanted: Bool

    /// Why the earlier result is back.
    static func retryNote(for failure: LiveAIFailure) -> String {
        switch failure.outcome {
        case .outOfSparks:
            String(localized: "Not enough \(Brand.currencyName) for another try, so here's your last result.")
        case .fallback(.offline):
            String(localized: "You're offline, so here's your last result.")
        case .fallback:
            String(localized: "That try didn't go through, so here's your last result.")
        }
    }
}

/// Goal card (S26), the same one as in the other prompting exercises, then the source if any
/// (collapsed) and the checks the answer must pass.
struct PromptDuelGoalCard: View {
    let goal: PromptDuelGoal
    @State private var showsSource = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            TextPanel(kind: .prompt, text: goal.goal, title: Text("Goal"))
            details
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let source = goal.source, !source.isEmpty {
                DisclosureGroup(isExpanded: $showsSource) {
                    Text(verbatim: source.joinedText)
                        .font(LearnFont.body)
                        .foregroundStyle(LearnColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Spacing.xxs)
                } label: {
                    Text("Source")
                        .font(LearnFont.callout.weight(.semibold))
                        .foregroundStyle(LearnColor.accent)
                        .frame(minHeight: Size.minTouchTarget)
                }
                .tint(LearnColor.accent)
            }
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("The answer is checked for:")
                    .font(LearnFont.footnote.weight(.semibold))
                    .foregroundStyle(LearnColor.textSecondary)
                ForEach(goal.requirements) { requirement in
                    Label {
                        Text(verbatim: requirement.label)
                    } icon: {
                        Image(systemName: "checklist")
                            .accessibilityHidden(true)
                    }
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textPrimary)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .learnCard()
    }
}

/// Chips for easier goals: tapping one adds its text to the prompt.
struct PromptChipBank: View {
    let chips: [String]
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text("Tap to add")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(chips, id: \.self) { chip in
                    Button { onTap(chip) } label: {
                        Text(verbatim: chip)
                            .font(LearnFont.callout)
                            .foregroundStyle(LearnColor.textPrimary)
                            .padding(.horizontal, Spacing.sm)
                            .frame(minHeight: Size.minTouchTarget)
                            .background(LearnColor.surfaceElevated, in: Capsule())
                            .overlay(Capsule().strokeBorder(LearnColor.border, lineWidth: Size.borderWidth))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Add \(chip)"))
                }
            }
        }
    }
}

/// One requirement row: icon and text, never color only. "Under 50 words, failed".
struct RequirementRow: View {
    let result: RequirementResult

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(result.passed ? LearnColor.success : LearnColor.error)
                .accessibilityHidden(true)
            Text(result.passed ? "\(result.label): passed" : "\(result.label): failed")
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// "Prompt score: 3 of 5 (advice, not graded)" with 5 dots.
struct PromptScoreView: View {
    let score: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Beside the dots, large text would get only two letters per line.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xxs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        layout {
            HStack(spacing: Spacing.xxs) {
                ForEach(1...5, id: \.self) { index in
                    Image(systemName: index <= score ? "circle.fill" : "circle")
                        .font(LearnFont.caption)
                        .foregroundStyle(index <= score ? LearnColor.accent : LearnColor.textTertiary)
                }
            }
            .accessibilityHidden(true)
            Text("Prompt score: \(score) of 5 (advice, not graded)")
                .font(LearnFont.footnote)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Prompt score \(score) out of 5, advice"))
    }
}

#Preview("Parts") {
    ScrollView {
        VStack(spacing: Spacing.md) {
            PromptDuelGoalCard(goal: LivePreviewData.promptDuel)
            PromptChipBank(chips: ["for my boss", "in 3 bullets", "under 50 words", "keep the deadline"]) { _ in }
            RequirementRow(result: RequirementResult(id: "r1", label: "3 bullet points", passed: true))
            RequirementRow(result: RequirementResult(id: "r2", label: "Under 50 words", passed: false))
            PromptScoreView(score: 3)
        }
        .padding()
    }
}

#Preview("Prompt score, largest type") {
    PromptScoreView(score: 3)
        .padding()
        .dynamicTypeSize(.accessibility5)
}
