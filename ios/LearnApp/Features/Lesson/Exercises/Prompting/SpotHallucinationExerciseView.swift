import DesignSystem
import Grading
import Models
import SwiftUI

/// Spot the Hallucination (docs/05-exercise-types.md): the AI answered from a source shown in
/// the exercise. Find: tap every claim the source doesn't support, or "All supported". Then,
/// when the item stores them, Diagnose (what went wrong) and Fix (the follow-up that gets a
/// correct answer). The first wrong step ends the item; it reports one result either way.
struct SpotHallucinationExerciseView: ExerciseView {
    private let item: SpotHallucination
    private let onAnswer: (AnswerResult) -> Void
    private let steps: [SpotHallucinationStage]

    @State private var stepIndex = 0
    @State private var selection: Set<String> = []
    @State private var allSupported = false
    @State private var findResult: AnswerResult?
    @State private var diagnosis: Int?
    @State private var diagnosisResult: AnswerResult?
    @State private var fix: Int?
    @State private var fixResult: AnswerResult?
    @State private var result: AnswerResult?

    init(item: SpotHallucination, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        self.steps = stages(of: item)
    }

    private var payload: SpotHallucinationPayload { item.payload }
    private var step: SpotHallucinationStage { steps[min(stepIndex, steps.count - 1)] }

    var body: some View {
        ExerciseScaffold(
            prompt: prompt,
            canCheck: canCheck,
            isAnswered: result != nil,
            onCheck: check
        ) {
            switch step {
            case .find: findContent
            case .diagnose, .fix: caughtContent
            }
        } answer: {
            switch step {
            case .find: findAnswer
            case .diagnose:
                ChoiceList(options: payload.diagnosisOptions ?? [], selection: $diagnosis, result: diagnosisResult)
            case .fix:
                ChoiceList(options: payload.fixOptions ?? [], selection: $fix, result: fixResult)
            }
        }
        // A new step starts at the top, with VoiceOver on its question.
        .id(stepIndex)
        .haptic(.selection, trigger: selection)
        .haptic(.selection, trigger: diagnosis)
        .haptic(.selection, trigger: fix)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var prompt: Text {
        switch step {
        case .find: Text("Tap what the AI made up.")
        case .diagnose: Text("What went wrong?")
        case .fix: Text("Which follow-up gets a correct answer?")
        }
    }

    private var canCheck: Bool {
        switch step {
        case .find: allSupported || !selection.isEmpty
        case .diagnose: diagnosis != nil
        case .fix: fix != nil
        }
    }

    // MARK: Find

    private var findContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            TextPanel(kind: .prompt, text: payload.task, title: Text("You asked"))
            TextPanel(kind: .source, text: payload.source.joinedText)
        }
    }

    private var findAnswer: some View {
        VStack(spacing: Spacing.md) {
            // Everything in here came from the AI, so it shares one badge and dashed outline.
            AIOutputCard(.text) {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    if let claim = payload.ai?.claim { Text(verbatim: claim) }
                    SpanCards(
                        spans: payload.answer.map { ($0.id, $0.text) },
                        selection: claimSelection,
                        allowsMultiple: true,
                        answer: findResult == nil ? nil : Set(payload.hallucinationSpanIds)
                    )
                    if findResult != nil, let caught = payload.ai?.caughtLine { Text(verbatim: caught) }
                }
            }
            AllSupportedChoice(status: allSupportedStatus) {
                guard findResult == nil else { return }
                allSupported.toggle()
                if allSupported { selection = [] }
            }
        }
    }

    /// Tapping a claim clears "All supported".
    private var claimSelection: Binding<Set<String>> {
        Binding(
            get: { selection },
            set: { newValue in
                selection = newValue
                if !newValue.isEmpty { allSupported = false }
            }
        )
    }

    private var allSupportedStatus: OptionCard.Status {
        guard findResult != nil else { return allSupported ? .selected : .idle }
        if payload.hallucinationSpanIds.isEmpty { return .correct }
        return allSupported ? .incorrect : .idle
    }

    // MARK: Diagnose and Fix

    /// What the learner caught in Find, with the source to compare it against.
    private var caughtContent: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            TextPanel(kind: .ai, text: caughtClaims, title: Text("You caught"))
            if let caught = payload.ai?.caughtLine {
                TextPanel(kind: .ai, text: caught)
            }
            TextPanel(kind: .source, text: payload.source.joinedText)
        }
    }

    private var caughtClaims: String {
        let ids = Set(payload.hallucinationSpanIds)
        return payload.answer.filter { ids.contains($0.id) }.map(\.text).joined(separator: "\n")
    }

    // MARK: Checking

    private func check() {
        guard canCheck, result == nil else { return }
        let graded: AnswerResult
        switch step {
        case .find:
            graded = grade(item, selectedSpanIds: selection, allSupported: allSupported)
            findResult = graded
        case .diagnose:
            guard let diagnosis else { return }
            graded = grade(item, diagnosisIndex: diagnosis)
            diagnosisResult = graded
        case .fix:
            guard let fix else { return }
            graded = grade(item, fixIndex: fix)
            fixResult = graded
        }
        if graded.isCorrect, stepIndex < steps.count - 1 {
            stepIndex += 1
        } else {
            result = graded
            onAnswer(graded)
        }
    }
}

#Preview("Light") {
    SpotHallucinationExerciseView(item: PromptingPreviewData.spotHallucination) { _ in }
}

#Preview("Dark, largest type") {
    SpotHallucinationExerciseView(item: PromptingPreviewData.spotHallucination) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
