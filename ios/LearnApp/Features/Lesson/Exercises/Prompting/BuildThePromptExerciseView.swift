import DesignSystem
import Grading
import Models
import SwiftUI

/// Build the Prompt (docs/05-exercise-types.md): fill each labeled slot (Goal, Audience, and so
/// on) from a chip bank that includes vague and unsafe distractors. Tap-first, no typing.
struct BuildThePromptExerciseView: ExerciseView {
    private let item: BuildThePrompt
    private let onAnswer: (AnswerResult) -> Void

    @State private var placements: [String: String] = [:]
    @State private var result: AnswerResult?

    init(item: BuildThePrompt, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: BuildThePromptPayload { item.payload }

    var body: some View {
        ExerciseScaffold(
            prompt: Text("Build a prompt for this goal."),
            canCheck: payload.isReady(placements),
            isAnswered: result != nil,
            onCheck: check
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                TextPanel(kind: .prompt, text: payload.goal, title: Text("Goal"))
                if !assembled.isEmpty {
                    TextPanel(kind: .prompt, text: assembled, title: Text("Your prompt"))
                }
            }
        } answer: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ForEach(payload.slots) { slot in
                    PickerRow(
                        text: slot.label,
                        choiceLabel: placements[slot.id].flatMap(payload.chip(id:))?.text,
                        isRequired: slot.required,
                        isGraded: result != nil,
                        outcome: outcome(of: slot)
                    ) {
                        ForEach(payload.chips) { chip in
                            Button(chip.text) { placements[slot.id] = chip.id }
                        }
                        if placements[slot.id] != nil {
                            Button(role: .destructive) {
                                placements[slot.id] = nil
                            } label: {
                                Text("Leave empty")
                            }
                        }
                    }
                }
                if result != nil, let output = recordedOutput {
                    TextPanel(kind: .ai, text: output, title: Text("What this prompt got"))
                }
            }
        }
        .haptic(.selection, trigger: placements)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    /// The prompt as the learner built it, in slot order.
    private var assembled: String {
        payload.slots.compactMap { placements[$0.id].flatMap(payload.chip(id:))?.text }.joined(separator: " ")
    }

    /// The recorded output for exactly this combination of chips, when the pipeline has one.
    private var recordedOutput: String? {
        let chosen = Set(placements.values)
        return payload.recordedOutputs?.first { Set($0.chipIds) == chosen }?.text
    }

    private func outcome(of slot: BuildThePromptPayload.Slot) -> PickOutcome? {
        guard result != nil else { return nil }
        guard let chipId = placements[slot.id] else { return slot.required ? .incorrect : nil }
        let chip = payload.chip(id: chipId)
        return slot.accepted.contains(chipId) && chip?.isNever != true ? .correct : .incorrect
    }

    private func check() {
        guard result == nil, payload.isReady(placements) else { return }
        let graded = grade(item, placements: placements)
        result = graded
        onAnswer(graded)
    }
}

#Preview("Light") {
    BuildThePromptExerciseView(item: PromptingPreviewData.buildThePrompt) { _ in }
}

#Preview("Dark, largest type") {
    BuildThePromptExerciseView(item: PromptingPreviewData.buildThePrompt) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
