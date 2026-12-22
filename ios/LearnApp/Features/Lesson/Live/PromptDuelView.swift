import DesignSystem
import Grading
import Models
import SwiftUI

/// Prompt Duel (docs/19-screens.md, S26): write a prompt, a real model answers it, and the goal's
/// stored checks score the answer (tier B). The prompt score is advice (tier C). Never costs a
/// heart; XP = 10 + 2 per check passed (max 20). Try again costs another Spark.
struct PromptDuelView: View {
    let goal: PromptDuelGoal
    let stepId: String
    let cost: Int
    /// Sends the prompt to `/ai/prompt-duel`.
    let send: (String) async throws(LiveAIFailure) -> PromptDuelResponse
    /// Each answer from the AI, for the Spark balance.
    let onResponse: (PromptDuelResponse) -> Void
    let onFailure: (LiveAIFailure) -> Void
    /// Continue: the last attempt's result and XP.
    let onFinish: (AnswerResult, Int) -> Void

    @State private var prompt = ""
    @State private var sentPrompt = ""
    @State private var isSending = false
    @State private var response: PromptDuelResponse?
    /// "Did you get what you wanted?" (not graded).
    @State private var gotWhatWanted: Bool?
    /// The finished attempt behind a retry. It comes back if the retry fails, so an earned
    /// result and its XP are never lost.
    @State private var previous: PromptDuelAttempt?
    @State private var retryNote: String?

    private var results: [RequirementResult] {
        guard let response else { return [] }
        return Self.results(for: goal, response: response)
    }

    private var passedCount: Int { results.count(where: \.passed) }
    private var xp: Int { XPRules.promptDuel(requirementsPassed: passedCount) }

    private var canSend: Bool {
        !prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && prompt.count <= goal.maxPromptChars
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text("Write a prompt that gets this done.")
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                PromptDuelGoalCard(goal: goal)
                if response == nil && !isSending {
                    inputPhase
                } else {
                    TextPanel(kind: .prompt, text: sentPrompt, title: Text("You asked"))
                    if let response {
                        responsePhase(response)
                    } else {
                        LiveSkeletonCard()
                    }
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(LearnColor.background)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .haptic(.success, trigger: response != nil && passedCount == results.count)
        .haptic(.selection, trigger: gotWhatWanted)
    }

    // MARK: Phases

    @ViewBuilder
    private var inputPhase: some View {
        if let chips = goal.chips, !chips.isEmpty {
            PromptChipBank(chips: chips) { chip in
                let joined = prompt.isEmpty ? chip : "\(prompt) \(chip)"
                prompt = String(joined.prefix(goal.maxPromptChars))
            }
        }
        CappedTextEditor(
            text: $prompt,
            placeholder: "Tell the AI what you want.",
            maxCharacters: goal.maxPromptChars,
            counterFrom: max(0, goal.maxPromptChars - 50),
            accessibilityLabel: Text("Your prompt")
        )
    }

    @ViewBuilder
    private func responsePhase(_ response: PromptDuelResponse) -> some View {
        AIOutputCard(.text) {
            Text(verbatim: response.answer)
        }
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(results) { RequirementRow(result: $0) }
        }
        if let retryNote {
            Label {
                Text(verbatim: retryNote)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "info.circle")
                    .accessibilityHidden(true)
            }
            .font(LearnFont.footnote)
            .foregroundStyle(LearnColor.textSecondary)
        }
        if let gotWhatWanted {
            reveal(response, gotWhatWanted: gotWhatWanted)
        } else {
            Text("Did you get what you wanted?")
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
            OptionCard(String(localized: "Yes")) { gotWhatWanted = true }
            OptionCard(String(localized: "Not quite")) { gotWhatWanted = false }
        }
    }

    @ViewBuilder
    private func reveal(_ response: PromptDuelResponse, gotWhatWanted: Bool) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(alignment: .firstTextBaseline) {
                Group {
                    if passedCount == results.count {
                        Text("Everything you asked for. Nice prompt.")
                    } else {
                        Text("\(passedCount) of \(results.count) checks passed")
                    }
                }
                .font(LearnFont.headline)
                .foregroundStyle(LearnColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
                Spacer(minLength: Spacing.xs)
                XPChip(xp: xp)
            }
            if let score = response.promptScore {
                PromptScoreView(score: score)
            }
            if !response.missingIdeas.isEmpty {
                Text("Your prompt could also: \(response.missingIdeas.joined(separator: "; "))")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let better = response.betterPrompt {
                TextPanel(kind: .prompt, text: better, title: Text("A clearer prompt:"))
            }
        }
        .padding(Spacing.card)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.surfaceElevated, in: RoundedRectangle(cornerRadius: Radius.medium, style: .continuous))
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: "\(passedCount) of \(results.count) checks passed")).post()
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        if response == nil {
            LiveSendButton(
                title: "Send to the AI",
                cost: cost,
                isSending: isSending,
                isEnabled: canSend,
                progressText: "The AI is answering...",
                action: sendPrompt
            )
        } else if gotWhatWanted != nil {
            VStack(spacing: Spacing.xs) {
                PrimaryButton("Continue", action: finish)
                SecondaryButton("Try again", action: tryAgain)
                SparkCost(cost: cost)
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.xs)
            .background(LearnColor.background)
        }
    }

    // MARK: Actions

    private func sendPrompt() {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canSend, !isSending else { return }
        sentPrompt = text
        isSending = true
        Task {
            defer { isSending = false }
            do throws(LiveAIFailure) {
                let answer = try await send(text)
                response = answer
                previous = nil
                onResponse(answer)
                AccessibilityNotification.Announcement(String(localized: "The AI's answer is ready")).post()
            } catch {
                if let previous { restore(previous, after: error) } else { onFailure(error) }
            }
        }
    }

    private func restore(_ attempt: PromptDuelAttempt, after failure: LiveAIFailure) {
        sentPrompt = attempt.prompt
        response = attempt.response
        gotWhatWanted = attempt.gotWhatWanted
        previous = nil
        let note = PromptDuelAttempt.retryNote(for: failure)
        retryNote = note
        AccessibilityNotification.Announcement(note).post()
    }

    private func tryAgain() {
        if let response, let gotWhatWanted {
            previous = PromptDuelAttempt(prompt: sentPrompt, response: response, gotWhatWanted: gotWhatWanted)
        }
        retryNote = nil
        response = nil
        gotWhatWanted = nil
    }

    private func finish() {
        guard let response else { return }
        onFinish(promptDuelResult(stepId: stepId, results: results, betterPrompt: response.betterPrompt), xp)
    }

    /// The backend's result for each of the goal's requirements, in the goal's order. A
    /// requirement the response leaves out is checked on device with the same definition.
    static func results(for goal: PromptDuelGoal, response: PromptDuelResponse) -> [RequirementResult] {
        let server = Dictionary(response.requirementResults.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return goal.requirements.map { check in
            server[check.id] ?? RequirementResult(id: check.id, label: check.label, passed: FixedChecks.passes(check, response.answer))
        }
    }
}

#Preview("Light") {
    PromptDuelView(
        goal: LivePreviewData.promptDuel,
        stepId: "live.promptDuel.preview",
        cost: 1,
        send: { _ in LivePreviewData.duelResponse },
        onResponse: { _ in },
        onFailure: { _ in },
        onFinish: { _, _ in }
    )
}

#Preview("Dark, largest type") {
    PromptDuelView(
        goal: LivePreviewData.promptDuel,
        stepId: "live.promptDuel.preview",
        cost: 1,
        send: { _ in LivePreviewData.duelResponse },
        onResponse: { _ in },
        onFailure: { _ in },
        onFinish: { _, _ in }
    )
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
