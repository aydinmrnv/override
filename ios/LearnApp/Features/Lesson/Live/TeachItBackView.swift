import DesignSystem
import Grading
import Models
import SwiftUI

/// Teach It Back (docs/19-screens.md, S28): the learner explains an idea in one sentence and
/// the backend grades it against the stored reference and rubric (tier C). Never costs a heart.
/// XP: pass 15, partial 5, fail 0.
struct TeachItBackView: View {
    let item: RubricItem
    /// The live step's id, for the recorded result.
    let stepId: String
    let cost: Int
    /// Sends the answer to `/ai/teach-back`.
    let grade: (String) async throws(LiveAIFailure) -> RubricResponse
    /// A graded answer and its XP.
    let onResult: (RubricResponse, AnswerResult, Int) -> Void
    /// The call failed: the step swaps in its saved version or asks for Sparks.
    let onFailure: (LiveAIFailure) -> Void
    let onContinue: () -> Void
    var sendTitle: LocalizedStringKey = "Check with the AI"
    /// XP for each outcome. Teach It Back: pass 15, partial 5, fail 0.
    var xp: (XPRules.ExplainOutcome) -> Int = XPRules.explain

    @State private var answer = ""
    @State private var isSending = false
    @State private var response: RubricResponse?

    var body: some View {
        RubricAnswerScaffold(
            question: Text(verbatim: item.question),
            context: item.context,
            answer: $answer,
            isSending: isSending,
            response: response,
            modelAnswer: response?.referenceExplanation ?? item.referenceExplanation,
            cost: cost,
            sendTitle: sendTitle,
            xp: xp,
            onSend: send,
            onContinue: onContinue
        )
    }

    private func send() {
        let text = answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending, response == nil else { return }
        isSending = true
        Task {
            defer { isSending = false }
            do throws(LiveAIFailure) {
                let graded = try await grade(text)
                let result = rubricResult(
                    stepId: stepId,
                    outcome: graded.result,
                    correction: graded.correction,
                    reference: graded.referenceExplanation ?? item.referenceExplanation
                )
                response = graded
                onResult(graded, result, xp(graded.result))
            } catch {
                onFailure(error)
            }
        }
    }
}

/// Shared layout for a one-sentence answer graded by a rubric (Teach It Back, Explain):
/// question, optional context, text editor, send button with cost, then the result card.
struct RubricAnswerScaffold: View {
    let question: Text
    let context: String?
    @Binding var answer: String
    let isSending: Bool
    let response: RubricResponse?
    let modelAnswer: String
    let cost: Int
    let sendTitle: LocalizedStringKey
    let xp: (XPRules.ExplainOutcome) -> Int
    let onSend: () -> Void
    let onContinue: () -> Void

    @AccessibilityFocusState private var questionFocused: Bool

    private var canSend: Bool {
        !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && answer.count <= RubricItem.maxAnswerChars
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.md) {
                question
                    .font(LearnFont.prompt)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($questionFocused)
                if let context {
                    TextPanel(kind: .source, text: context, title: Text("Context"))
                }
                CappedTextEditor(
                    text: $answer,
                    placeholder: "In your own words...",
                    maxCharacters: RubricItem.maxAnswerChars,
                    counterFrom: 250,
                    accessibilityLabel: question,
                    isDisabled: isSending || response != nil
                )
                if let response {
                    RubricResultCard(
                        outcome: response.result,
                        missingIdea: response.missingIdea,
                        correction: response.correction,
                        modelAnswer: modelAnswer,
                        xp: xp(response.result)
                    )
                } else if isSending {
                    LiveSkeletonCard()
                }
            }
            .padding(.horizontal, Spacing.screen)
            .padding(.vertical, Spacing.sm)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(LearnColor.background)
        .onAppear { questionFocused = true }
        .safeAreaInset(edge: .bottom) {
            if response != nil {
                PrimaryButton("Continue", action: onContinue)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.xs)
                    .background(LearnColor.background)
            } else {
                LiveSendButton(title: sendTitle, cost: cost, isSending: isSending, isEnabled: canSend, action: onSend)
            }
        }
        .haptic(.success, trigger: response?.result == .pass)
    }
}

#Preview("Light") {
    TeachItBackView(
        item: LivePreviewData.teachItBack,
        stepId: "live.teachItBack.preview",
        cost: 1,
        grade: LivePreviewData.grade(.partial),
        onResult: { _, _, _ in },
        onFailure: { _ in },
        onContinue: {}
    )
}

#Preview("Dark, largest type") {
    TeachItBackView(
        item: LivePreviewData.teachItBack,
        stepId: "live.teachItBack.preview",
        cost: 1,
        grade: LivePreviewData.grade(.pass),
        onResult: { _, _, _ in },
        onFailure: { _ in },
        onContinue: {}
    )
    .preferredColorScheme(.dark)
    .dynamicTypeSize(.accessibility5)
}
