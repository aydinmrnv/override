import DesignSystem
import Models
import SwiftUI

/// The puzzle content of a Daily Catch run (docs/19-screens.md, S35): the claims to tap
/// (Spot the Hallucination, Find mode) or the three prompts (Pick the Better Prompt). What they
/// are judged by is on the dark stage above them. Tapping submits; there is no Check button.
struct DailyCatchBoard: View {
    let puzzle: DailyCatchPuzzle
    let round: DailyCatchRound
    let onTap: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                switch puzzle {
                case .hallucination(let item): hallucinationStage(item.payload)
                case .prompt(let item): promptStage(item.payload)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.screen)
            .padding(.top, Spacing.xs)
            .padding(.bottom, Spacing.md)
            .stageArea()
            VStack(alignment: .leading, spacing: Spacing.sm) {
                triesLeft
                switch puzzle {
                case .hallucination(let item): claims(item.payload)
                case .prompt(let item): prompts(item.payload)
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
    }

    private static let markers = ["A", "B", "C", "D", "E"]

    private var isOver: Bool { round.outcome != .playing }

    @ViewBuilder
    private func hallucinationStage(_ payload: SpotHallucinationPayload) -> some View {
        Text("Tap what the AI made up.")
            .font(LearnFont.prompt)
            .foregroundStyle(LearnColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        TextPanel(kind: .prompt, text: payload.task, title: Text("You asked"))
        TextPanel(kind: .source, text: DailyCatchPuzzle.sourceText(payload.source))
    }

    /// The same badge and dashed outline as in lessons: all the claims came from the AI.
    private func claims(_ payload: SpotHallucinationPayload) -> some View {
        AIOutputCard(.text) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(payload.answer) { claim in
                    OptionCard(claim.text, status: status(of: claim.id)) { onTap(claim.id) }
                        .disabled(isOver || round.wrongTaps.contains(claim.id))
                }
            }
        }
    }

    @ViewBuilder
    private func promptStage(_ payload: PickBetterPromptPayload) -> some View {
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
    }

    private func prompts(_ payload: PickBetterPromptPayload) -> some View {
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
    }
    .background(LearnColor.background)
}

#Preview("Dark, largest type") {
    ScrollView {
        DailyCatchBoard(
            puzzle: .prompt(PromptingPreviewData.pickBetterPrompt),
            round: DailyCatchRound(kind: .prompt, answers: ["0"])
        ) { _ in }
    }
    .background(LearnColor.background)
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
