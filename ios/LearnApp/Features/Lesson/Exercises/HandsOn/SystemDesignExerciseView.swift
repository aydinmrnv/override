import DesignSystem
import Grading
import Models
import SwiftUI

/// System Design (docs/05-exercise-types.md): build an architecture and watch a request run
/// through it, trace a request, or find the box that breaks. Tap a slot, then a component, or
/// drag the component in. A wrong build shows where the request fails and why.
struct SystemDesignExerciseView: ExerciseView {
    private let item: SystemDesign
    private let onAnswer: (AnswerResult) -> Void

    /// Build: slot id to component id.
    @State private var placements: [String: String] = [:]
    @State private var selectedSlot: String?
    /// Trace: boxes in the order tapped.
    @State private var trace: [String] = []
    /// Find: the picked boxes.
    @State private var found: Set<String> = []

    /// The run playing back after the learner commits. The answer is already graded.
    @State private var run: [SystemRunStop] = []
    @State private var shownStops = 0
    @State private var graded: AnswerResult?
    @State private var result: AnswerResult?

    @AccessibilityFocusState private var focusedComponent: String?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    init(item: SystemDesign, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
    }

    private var payload: SystemDesignPayload { item.payload }
    private var isRunning: Bool { graded != nil && result == nil }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: isRunning || canCommit,
            isAnswered: result != nil,
            onCheck: check,
            checkTitle: buttonTitle,
            scrollTarget: scrollTarget,
            caption: caption
        ) {
            stage
        } answer: {
            footer
        }
        .task(id: run) { await play() }
        .haptic(.selection, trigger: placements)
        .haptic(.selection, trigger: trace)
        .haptic(.selection, trigger: found)
        .haptic(.selection, trigger: shownStops)
        .haptic(.success, trigger: result?.isCorrect == true)
        .haptic(.error, trigger: result?.isCorrect == false)
    }

    private var stage: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if let facts = payload.facts { FactList(facts: facts) }
            SystemDiagram(
                payload: payload,
                box: { box($0) },
                requestAt: currentStop?.nodeId,
                requestFailed: currentStop?.failed ?? false,
                onTap: tapHandler,
                onDrop: dropHandler
            )
        }
    }

    @ViewBuilder private var footer: some View {
        if graded == nil {
            controls
        } else if result != nil {
            RunLog(stops: run, payload: payload, placements: placements)
        }
    }

    /// During the run the diagram follows the request. After it, the last stop comes on screen.
    private var scrollTarget: AnyHashable? {
        if isRunning { return currentStop.map { AnyHashable($0.nodeId) } }
        return result != nil && !run.isEmpty ? AnyHashable(RunLog.lastStopId) : nil
    }

    /// The current stop, right above Skip, so it is readable wherever the diagram is scrolled.
    /// Capped in size to leave room for the diagram; the log after the run scales fully.
    private var caption: AnyView? {
        guard isRunning, let currentStop else { return nil }
        return AnyView(
            RunStopRow(stop: currentStop, payload: payload, placements: placements)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        )
    }

    /// Where the request is right now.
    private var currentStop: SystemRunStop? {
        shownStops > 0 && shownStops <= run.count ? run[shownStops - 1] : nil
    }

    private var tapHandler: ((String) -> Void)? {
        guard graded == nil else { return nil }
        return { tapped($0) }
    }

    private var dropHandler: ((String, String) -> Bool)? {
        guard graded == nil, payload.mode == .build else { return nil }
        return { place($0, in: $1) }
    }

    /// The bottom button: commits the answer, or skips to the end of the run.
    private func check() {
        if isRunning { finish() } else { commit() }
    }

    // MARK: Before the run

    @ViewBuilder private var controls: some View {
        switch payload.mode {
        case .build:
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Group {
                    if placements.isEmpty {
                        Text("Tap a part to place it, or drag it in.")
                    } else {
                        Text("Tap a placed part to take it out.")
                    }
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                FlowLayout {
                    ForEach(payload.components ?? []) { component in
                        TokenChip(component.label, isUsed: placements.values.contains(component.id)) {
                            tappedComponent(component.id)
                        }
                        .draggable(component.id)
                        .accessibilityFocused($focusedComponent, equals: component.id)
                    }
                }
            }
        case .trace:
            TraceBar(count: trace.count, total: payload.path?.count ?? 0) { trace.removeLast() }
        case .find:
            if (payload.answerNodeIds?.count ?? 0) > 1 {
                Text("Tap every part that applies.")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
            }
        }
    }

    private var buttonTitle: LocalizedStringKey {
        if isRunning { return "Skip" }
        return payload.mode == .build ? "Run it" : "Check"
    }

    private var canCommit: Bool {
        switch payload.mode {
        case .build: payload.slots.allSatisfy { placements[$0.id] != nil }
        case .trace: trace.count == payload.path?.count
        case .find: !found.isEmpty
        }
    }

    private func tapped(_ id: String) {
        switch payload.mode {
        case .build:
            guard payload.node(id: id)?.isSlot == true else { return }
            // Tapping a filled slot takes its component back.
            if let removed = placements.removeValue(forKey: id).flatMap(payload.component(id:)) {
                Placement.announce(Placement.removedMessage(removed.label))
            }
            selectedSlot = id
        case .trace:
            if trace.last != id, trace.count < payload.path?.count ?? 0 { trace.append(id) }
        case .find:
            if found.contains(id) {
                found.remove(id)
            } else if (payload.answerNodeIds?.count ?? 0) > 1 {
                found.insert(id)
            } else {
                found = [id]
            }
        }
    }

    private var nextSlot: String? {
        if let selectedSlot, placements[selectedSlot] == nil { return selectedSlot }
        return payload.slots.first { placements[$0.id] == nil }?.id
    }

    private func tappedComponent(_ id: String) {
        guard let slot = nextSlot, place(id, in: slot) else { return }
        let bank = (payload.components ?? []).map(\.id)
        guard let index = bank.firstIndex(of: id) else { return }
        focusedComponent = Placement.nextUnplaced(after: index, count: bank.count) { placements.values.contains(bank[$0]) }
            .map { bank[$0] }
    }

    private func place(_ componentId: String, in slotId: String) -> Bool {
        guard graded == nil, let component = payload.component(id: componentId) else { return false }
        // Each part exists once, so dragging a placed one moves it.
        for (slot, placed) in placements where placed == componentId { placements[slot] = nil }
        placements[slotId] = componentId
        selectedSlot = nil
        if let place = payload.node(id: slotId)?.label {
            Placement.announce(Placement.placedMessage(component.label, in: place))
        }
        return true
    }

    // MARK: The run

    private func commit() {
        guard graded == nil, canCommit else { return }
        switch payload.mode {
        case .build:
            graded = grade(item, placements: placements)
            run = simulatedRun(payload, placements: placements)
        case .trace:
            graded = grade(item, trace: trace)
            // The real path plays either way, so a wrong guess still shows how it works.
            run = simulatedRun(payload, placements: [:])
        case .find:
            graded = grade(item, foundNodeIds: found)
        }
        if run.isEmpty { finish() }
    }

    private func play() async {
        guard !run.isEmpty else { return }
        while shownStops < run.count, result == nil {
            shownStops += 1
            let spoken = RunStopRow.spoken(run[shownStops - 1], in: payload, placements: placements)
            // High priority, so the result banner's announcement can't cut off the last stop.
            var announcement = AttributedString(spoken)
            announcement.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(announcement).post()
            try? await Task.sleep(for: .seconds(voiceOverEnabled ? RunPace.voiceOver(for: spoken) : RunPace.normal))
            if Task.isCancelled { return }
        }
        finish()
    }

    private func finish() {
        guard result == nil, let graded else { return }
        shownStops = run.count
        result = graded
        onAnswer(graded)
    }

    // MARK: Box states

    private func box(_ node: SystemDesignPayload.Node) -> DiagramBox {
        var state = DiagramBox(kind: node.kind, title: node.label, detail: node.detail, status: .idle)
        let seen = run.prefix(shownStops).filter { $0.nodeId == node.id }
        if node.isSlot {
            if let component = placements[node.id].flatMap(payload.component(id:)) {
                state.kind = component.kind
                state.title = component.label
                state.detail = node.label
                state.isRemovable = graded == nil
            } else {
                state.status = node.id == nextSlot ? .selected : .empty
                state.isEmptySlot = true
            }
        }
        if payload.mode == .trace {
            // The learner's order stays on the boxes, to compare with the real run.
            let stops = trace.indices.filter { trace[$0] == node.id }.map { String($0 + 1) }
            if !stops.isEmpty {
                state.badge = stops.joined(separator: ", ")
                if graded == nil { state.status = .selected }
            }
        }
        if payload.mode == .find {
            if result != nil {
                if payload.answerNodeIds?.contains(node.id) == true {
                    state.status = .correct
                } else if found.contains(node.id) {
                    state.status = .incorrect
                }
            } else if found.contains(node.id) {
                state.status = .selected
            }
        }
        if let last = seen.last {
            state.status = last.failed ? .incorrect : (node.isSlot ? .correct : .visited)
        }
        if payload.mode == .trace, result != nil, let isRight = traceMark(payload, trace: trace, nodeId: node.id) {
            state.status = isRight ? .correct : .incorrect
        }
        return state
    }
}

#Preview("Build") {
    SystemDesignExerciseView(item: HandsOnPreviewData.build) { _ in }
}

#Preview("Trace, dark") {
    SystemDesignExerciseView(item: HandsOnPreviewData.trace) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Find, largest type") {
    SystemDesignExerciseView(item: HandsOnPreviewData.find) { _ in }
        .dynamicTypeSize(.accessibility5)
}
