import DesignSystem
import Grading
import Models
import SwiftUI

/// Drive the Agent (docs/05-exercise-types.md): a scripted coding session. The agent works, the
/// learner decides what to say next, and every choice plays out. A bad move shows what it
/// costs, then rewinds so the learner can try another.
struct DriveAgentExerciseView: ExerciseView {
    private enum Entry: Hashable {
        case event(DriveAgentPayload.Event)
        case you(String)
        case outcome(String, isBest: Bool)
    }

    private let item: DriveAgent
    private let onAnswer: (AnswerResult) -> Void

    @State private var stepIndex = 0
    @State private var log: [Entry]
    @State private var selection: Int?
    /// Moves already tried at this step.
    @State private var tried: Set<Int> = []
    @State private var firstPicks: [Int] = []
    @State private var result: AnswerResult?
    /// Position in the log of what the latest move led to.
    @State private var latestOutcome: Int?
    @AccessibilityFocusState private var focusedEntry: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    init(item: DriveAgent, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _log = State(initialValue: item.payload.steps.first?.agent.map(Entry.event) ?? [])
    }

    private var payload: DriveAgentPayload { item.payload }
    private var step: DriveAgentPayload.Step? {
        payload.steps.indices.contains(stepIndex) ? payload.steps[stepIndex] : nil
    }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.task),
            canCheck: selection != nil,
            isAnswered: result != nil,
            onCheck: send,
            checkTitle: "Send",
            // The outcome goes to the top, so the new events and choices follow below it.
            scrollTarget: latestOutcome.map { AnyHashable(entryId($0)) },
            scrollAnchor: .top
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                Text("Practice session, move \(min(stepIndex + 1, payload.steps.count)) of \(payload.steps.count)")
                    .font(LearnFont.footnote)
                    .foregroundStyle(LearnColor.textSecondary)
                ForEach(Array(log.enumerated()), id: \.offset) { index, entry in
                    view(for: entry)
                        .accessibilityFocused($focusedEntry, equals: index)
                        .id(entryId(index))
                        .transition(.opacity)
                }
            }
        } answer: {
            if result == nil, let step { choices(step) }
        }
        .task(id: latestOutcome) { await moveVoiceOverToOutcome() }
        .task(id: result) { await report() }
        .animation(reduceMotion ? nil : .spring(duration: Motion.quick), value: log)
        .haptic(.selection, trigger: selection)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    // MARK: Choices

    private func choices(_ step: DriveAgentPayload.Step) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Group {
                if !tried.isEmpty {
                    Text("Rewind. Try another move.")
                } else if let question = step.question {
                    Text(verbatim: question)
                } else {
                    Text("What do you do?")
                }
            }
            .font(LearnFont.headline)
            .foregroundStyle(LearnColor.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
            ForEach(step.choices.indices, id: \.self) { index in
                OptionCard(step.choices[index].text, status: status(of: index)) {
                    selection = index
                }
                .disabled(tried.contains(index))
            }
        }
    }

    private func status(of index: Int) -> OptionCard.Status {
        if tried.contains(index) { return .incorrect }
        return selection == index ? .selected : .idle
    }

    private func send() {
        guard result == nil, let step, let pick = selection, step.choices.indices.contains(pick) else { return }
        if tried.isEmpty { firstPicks.append(pick) }
        let isBest = pick == step.answerIndex
        log.append(.you(step.choices[pick].text))
        log.append(.outcome(step.choices[pick].reply, isBest: isBest))
        latestOutcome = log.count - 1
        selection = nil
        guard isBest else {
            tried.insert(pick)
            return
        }
        tried = []
        stepIndex += 1
        if let next = self.step {
            log += next.agent.map(Entry.event)
        } else {
            result = grade(item, firstPicks: firstPicks)
        }
    }

    /// VoiceOver reads the outcome, and the next swipe reaches the new events in order.
    private func moveVoiceOverToOutcome() async {
        guard let latestOutcome else { return }
        // The new row has to be on screen before it can take focus.
        try? await Task.sleep(for: .seconds(Motion.quick))
        if !Task.isCancelled { focusedEntry = latestOutcome }
    }

    /// Reports the graded answer. With VoiceOver the last outcome is read out first, because the
    /// result banner takes the focus.
    private func report() async {
        guard let result else { return }
        if voiceOverEnabled, case .outcome(let text, _) = log.last {
            try? await Task.sleep(for: .seconds(RunPace.voiceOver(for: text)))
            if Task.isCancelled { return }
        }
        onAnswer(result)
    }

    // MARK: Transcript

    private func entryId(_ index: Int) -> String { "log-\(index)" }

    @ViewBuilder
    private func view(for entry: Entry) -> some View {
        switch entry {
        case .event(let event): SessionEventView(event: event)
        case .you(let text):
            Text(verbatim: text)
                .font(LearnFont.body)
                .foregroundStyle(LearnColor.textOnAccent)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.card)
                .padding(.vertical, Spacing.xs)
                .background(LearnColor.accent, in: RoundedRectangle(cornerRadius: Radius.large, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, Spacing.lg)
                .accessibilityLabel(Text("You: \(text)"))
        case .outcome(let text, let isBest):
            Label {
                Text(verbatim: text)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: isBest ? "checkmark.circle.fill" : "arrow.uturn.backward.circle.fill")
                    .foregroundStyle(isBest ? LearnColor.success : LearnColor.error)
                    .accessibilityLabel(isBest ? Text("Good move") : Text("Costly move"))
            }
            .font(LearnFont.callout)
            .foregroundStyle(LearnColor.textPrimary)
            .accessibilityElement(children: .combine)
        }
    }
}

/// One thing the agent did: a message, a command, an edit, or output.
private struct SessionEventView: View {
    let event: DriveAgentPayload.Event

    var body: some View {
        switch event.kind {
        case .says:
            HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
                AIBadge()
                Text(verbatim: event.text)
                    .font(LearnFont.body)
                    .foregroundStyle(LearnColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        case .runs: terminal(systemImage: "terminal", label: Text("Command"))
        case .edits: terminal(systemImage: "pencil", label: Text("Edit"))
        case .output: terminal(systemImage: nil, label: Text("Output"))
        }
    }

    private func terminal(systemImage: String?, label: Text) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .foregroundStyle(LearnColor.textSecondary)
            }
            Text(verbatim: event.text)
                .foregroundStyle(systemImage == nil ? LearnColor.textSecondary : LearnColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(LearnFont.codeLineNumber)
        .padding(Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LearnColor.codeBackground, in: RoundedRectangle(cornerRadius: Radius.small, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(label): \(event.text)"))
    }
}

#Preview("Light") {
    DriveAgentExerciseView(item: HandsOnPreviewData.drive) { _ in }
}

#Preview("Dark, largest type") {
    DriveAgentExerciseView(item: HandsOnPreviewData.drive) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
