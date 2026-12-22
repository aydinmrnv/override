import DesignSystem
import Grading
import Models
import SwiftUI

/// A live AI step in a lesson (docs/19-screens.md, "Live AI rules"). Decides the mode when the
/// step appears: live, the out of Sparks sheet first, or the saved version with a
/// `FallbackNote`. A failed call swaps in the saved version in place, and the learner's text is
/// discarded. Live results show their own result card and Continue; the saved version is a
/// normal fixed-key exercise with the runner's result banner.
struct LiveStepView: View {
    enum Mode: Hashable {
        case deciding
        case live
        case fallback(LiveFallbackReason)
    }

    let step: LiveStep
    /// A graded answer and its XP at full value.
    let onAnswer: (AnswerResult, Int) -> Void
    /// Continue on a live result card.
    let onContinue: () -> Void

    /// Optional so previews can run without the services; then the step plays live with a stub
    /// only if `previewAPI` is set.
    @Environment(LiveAIService.self) private var liveAI: LiveAIService?
    @Environment(SparksStore.self) private var sparks: SparksStore?
    @State private var mode: Mode
    @State private var showsOutOfSparks = false
    @State private var showsSparkStore = false

    init(
        step: LiveStep,
        initialMode: Mode = .deciding,
        onAnswer: @escaping (AnswerResult, Int) -> Void,
        onContinue: @escaping () -> Void
    ) {
        self.step = step
        self.onAnswer = onAnswer
        self.onContinue = onContinue
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        Group {
            switch mode {
            case .deciding:
                Color.clear
            case .live:
                liveContent
            case .fallback(let reason):
                fallbackContent(reason)
            }
        }
        .onAppear(perform: decide)
        .sheet(isPresented: $showsOutOfSparks) {
            OutOfSparksSheet(
                context: .live,
                cost: step.sparkCost,
                onContinueWithout: {
                    showsOutOfSparks = false
                    mode = .fallback(.noSparks)
                },
                onKeepGoing: {
                    showsOutOfSparks = false
                    mode = .live
                },
                // A pack credits the balance through the webhook; "Keep going" then appears.
                onGetSparks: { showsSparkStore = true }
            )
            .sheet(isPresented: $showsSparkStore) {
                SparkStoreView()
            }
        }
    }

    // MARK: Live

    @ViewBuilder
    private var liveContent: some View {
        switch step.kind {
        case .teachItBack(let item):
            TeachItBackView(
                item: item,
                stepId: step.id,
                cost: step.sparkCost,
                grade: { (answer: String) async throws(LiveAIFailure) -> RubricResponse in
                    guard let liveAI else { throw LiveAIFailure.server(code: "UNAUTHORIZED") }
                    return try await liveAI.teachBack(exerciseId: item.id, answer: answer)
                },
                onResult: { response, result, xp in
                    sparks?.update(remaining: response.sparksRemaining)
                    onAnswer(result, xp)
                },
                onFailure: handle,
                onContinue: onContinue
            )
        case .promptDuel(let goal):
            PromptDuelView(
                goal: goal,
                stepId: step.id,
                cost: step.sparkCost,
                send: { (prompt: String) async throws(LiveAIFailure) -> PromptDuelResponse in
                    guard let liveAI else { throw LiveAIFailure.server(code: "UNAUTHORIZED") }
                    return try await liveAI.promptDuel(goalId: goal.id, prompt: prompt)
                },
                onResponse: { sparks?.update(remaining: $0.sparksRemaining) },
                onFailure: handle,
                onFinish: { result, xp in
                    onAnswer(result, xp)
                    onContinue()
                }
            )
        case .explain(let item):
            ExplainStepView(
                item: item,
                stepId: step.id,
                cost: step.sparkCost,
                grade: { (answer: String) async throws(LiveAIFailure) -> RubricResponse in
                    guard let liveAI else { throw LiveAIFailure.server(code: "UNAUTHORIZED") }
                    return try await liveAI.explain(itemId: item.id, answer: answer)
                },
                onResult: { response, result, xp in
                    sparks?.update(remaining: response.sparksRemaining)
                    onAnswer(result, xp)
                },
                onFailure: handle,
                onContinue: onContinue
            )
        }
    }

    // MARK: Saved version

    @ViewBuilder
    private func fallbackContent(_ reason: LiveFallbackReason) -> some View {
        if let fallback = step.fallback {
            VStack(spacing: 0) {
                FallbackNote(reason: reason)
                    .padding(.horizontal, Spacing.screen)
                    .padding(.top, Spacing.xs)
                StaticExerciseView(exercise: fallback) { result in
                    if step.isExplain {
                        // Explain never costs a heart and adds no XP, saved version included (S22).
                        onAnswer(result.withTier(.rubric), 0)
                    } else {
                        // A saved version earns static XP and follows its fixed key.
                        onAnswer(result, XPRules.exercise(fallback.type, isCorrect: result.isCorrect))
                    }
                }
            }
        }
    }

    // MARK: Mode

    private func decide() {
        guard mode == .deciding else { return }
        let start = LiveRules.start(
            isConfigured: liveAI?.isConfigured ?? false,
            isOnline: liveAI?.isOnline ?? false,
            balance: sparks?.balance,
            cost: step.sparkCost
        )
        switch start {
        case .live: mode = .live
        case .outOfSparks:
            mode = .live
            showsOutOfSparks = true
        case .fallback(let reason): mode = .fallback(reason)
        }
    }

    private func handle(_ failure: LiveAIFailure) {
        switch failure.outcome {
        case .outOfSparks:
            sparks?.markEmpty()
            showsOutOfSparks = true
        case .fallback(let reason):
            mode = .fallback(reason)
            // High priority: VoiceOver moves to the saved version's prompt, past the note.
            var announcement = AttributedString(FallbackNote.message(for: reason))
            announcement.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(announcement).post()
        }
    }
}

#Preview("Saved version, offline") {
    LiveStepView(step: LivePreviewData.teachItBackStep, initialMode: .fallback(.offline), onAnswer: { _, _ in }, onContinue: {})
}

#Preview("Explain, saved version") {
    LiveStepView(step: LivePreviewData.explainStep, initialMode: .fallback(.resting), onAnswer: { _, _ in }, onContinue: {})
}

#Preview("Explain, live, largest type") {
    LiveStepView(step: LivePreviewData.explainStep, onAnswer: { _, _ in }, onContinue: {})
        .environment(LiveAIService(api: StubLiveAIAPI()))
        .dynamicTypeSize(.accessibility5)
}

#Preview("Prompt Duel, live") {
    LiveStepView(step: LivePreviewData.promptDuelStep, onAnswer: { _, _ in }, onContinue: {})
        .environment(LiveAIService(api: StubLiveAIAPI()))
}

#Preview("Live, dark") {
    LiveStepView(step: LivePreviewData.teachItBackStep, onAnswer: { _, _ in }, onContinue: {})
        .environment(LiveAIService(api: StubLiveAIAPI()))
        .preferredColorScheme(.dark)
}
