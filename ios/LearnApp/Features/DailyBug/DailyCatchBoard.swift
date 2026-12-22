import DesignSystem
import Models
import SwiftUI

/// The puzzle content of a Daily Catch run (docs/19-screens.md, S35): the claims to tap
/// (Spot the Hallucination, Find mode) or the three prompts (Pick the Better Prompt). Tapping
/// submits; there is no Check button.
struct DailyCatchBoard: View {
    let puzzle: DailyCatchPuzzle
    let round: DailyCatchRound
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            switch puzzle {
            case .hallucination(let item): hallucination(item.payload)
            case .prompt(let item): prompt(item.payload)
            }
        }
    }

    private static let markers = ["A", "B", "C", "D", "E"]

    private var isOver: Bool { round.outcome != .playing }

    @ViewBuilder
    private func hallucination(_ payload: SpotHallucinationPayload) -> some View {
        Text("Tap what the AI made up.")
            .font(LearnFont.prompt)
            .foregroundStyle(LearnColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        TextPanel(kind: .prompt, text: payload.task, title: Text("You asked"))
        TextPanel(kind: .source, text: payload.source.joinedText)
        triesLeft
        // The same badge and dashed outline as in lessons: all the claims came from the AI.
        AIOutputCard(.text) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                ForEach(payload.answer) { claim in
                    OptionCard(claim.text, status: status(of: claim.id)) { onTap(claim.id) }
                        .disabled(isOver || round.wrongTaps.contains(claim.id))
                        .modifier(WrongTapShake(isWrong: round.wrongTaps.contains(claim.id)))
                }
            }
        }
    }

    @ViewBuilder
    private func prompt(_ payload: PickBetterPromptPayload) -> some View {
        Text("Pick the prompt that wins.")
            .font(LearnFont.prompt)
            .foregroundStyle(LearnColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            Text("Goal")
                .font(LearnFont.footnote.weight(.semibold))
                .foregroundStyle(LearnColor.textSecondary)
            Text(verbatim: payload.goal)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        triesLeft
        ForEach(Array(payload.options.enumerated()), id: \.offset) { index, option in
            OptionCard(option, marker: Self.markers.indices.contains(index) ? Self.markers[index] : nil, status: status(of: String(index))) {
                onTap(String(index))
            }
            .disabled(isOver)
        }
    }

    /// Says when the run ends, so the last wrong tap is no surprise.
    private var triesLeft: some View {
        Text("\(round.triesLeft) tries left")
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
            .monospacedDigit()
    }

    /// Wrong taps stay marked; when the run ends the answer shows.
    private func status(of id: String) -> OptionCard.Status {
        if round.wrongTaps.contains(id) { return .incorrect }
        if isOver, round.answers.contains(id) { return .correct }
        return .idle
    }
}

#Preview("Light") {
    ScrollView {
        DailyCatchBoard(
            puzzle: .hallucination(PromptingPreviewData.spotHallucination),
            round: DailyCatchRound(kind: .hallucination, answers: Set(PromptingPreviewData.spotHallucination.payload.hallucinationSpanIds))
        ) { _ in }
        .padding(Spacing.screen)
    }
    .background(LearnColor.background)
}

#Preview("Dark, largest type") {
    ScrollView {
        DailyCatchBoard(
            puzzle: .prompt(PromptingPreviewData.pickBetterPrompt),
            round: DailyCatchRound(kind: .prompt, answers: ["0"])
        ) { _ in }
        .padding(Spacing.screen)
    }
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
