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
    /// How much of the log has played out. The rest already has its place, so nothing jumps.
    @State private var played: Int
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
        let start = item.payload.steps.first?.agent.map(Entry.event) ?? []
        _log = State(initialValue: start)
        _played = State(initialValue: min(1, start.count))
    }

    private var payload: DriveAgentPayload { item.payload }
    private var step: DriveAgentPayload.Step? {
        payload.steps.indices.contains(stepIndex) ? payload.steps[stepIndex] : nil
    }

    /// Reduce Motion and VoiceOver get everything the agent did at once.
    private var playsOut: Bool { !reduceMotion && !voiceOverEnabled }
    /// The agent is still working: its next events and the choices are not visible yet.
    private var isPlaying: Bool { playsOut && played < log.count }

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
                HStack(spacing: Spacing.xs) {
                    AIBadge()
                    Text("Practice session, move \(min(stepIndex + 1, payload.steps.count)) of \(payload.steps.count)")
                        .font(LearnFont.footnote)
                        .foregroundStyle(LearnColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
                ForEach(Array(log.enumerated()), id: \.offset) { index, entry in
                    view(for: entry)
                        .modifier(PlayedOut(isShown: !isPlaying || index < played, isNext: isPlaying && index == played))
                        .accessibilityFocused($focusedEntry, equals: index)
                        .id(entryId(index))
                        .transition(.opacity)
                }
            }
            .contentShape(Rectangle())
            // Impatient learners tap to see the rest at once.
            .simultaneousGesture(TapGesture().onEnded { showAll() }, isEnabled: isPlaying)
        } answer: {
            if result == nil, let step {
                choices(step)
                    .modifier(PlayedOut(isShown: !isPlaying, isNext: false))
            }
        }
        .task(id: log.count) { await playOut() }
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
        guard result == nil, !isPlaying, let step, let pick = selection, step.choices.indices.contains(pick) else { return }
        if tried.isEmpty { firstPicks.append(pick) }
        let isBest = pick == step.answerIndex
        log.append(.you(step.choices[pick].text))
        log.append(.outcome(step.choices[pick].reply, isBest: isBest))
        latestOutcome = log.count - 1
        // The learner's own move and what it led to show right away.
        played = log.count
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

    /// Shows what the agent did one thing at a time, like watching it work.
    private func playOut() async {
        while isPlaying {
            try? await Task.sleep(for: .seconds(RunPace.agentStep))
            guard !Task.isCancelled, isPlaying else { return }
            withAnimation(.spring(duration: Motion.quick * 2)) { played += 1 }
        }
    }

    private func showAll() {
        withAnimation(.easeOut(duration: Motion.quick)) { played = log.count }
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
                .foregroundStyle(LearnColor.textOnHero)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.card)
                .padding(.vertical, Spacing.xs)
                .background(LearnColor.hero, in: UnevenRoundedRectangle(
                    topLeadingRadius: Radius.large, bottomLeadingRadius: Radius.large,
                    bottomTrailingRadius: Radius.small / 2, topTrailingRadius: Radius.large, style: .continuous
                ))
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

#Preview("Light") {
    DriveAgentExerciseView(item: HandsOnPreviewData.drive) { _ in }
}

#Preview("Dark, largest type") {
    DriveAgentExerciseView(item: HandsOnPreviewData.drive) { _ in }
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
