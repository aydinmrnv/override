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
            checkTitle: buttonTitle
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
        } else {
            RunLog(stops: Array(run.prefix(shownStops)), payload: payload)
        }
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
                    }
                }
            }
        case .trace:
            HStack {
                Text("Stop \(trace.count) of \(payload.path?.count ?? 0)")
                    .font(LearnFont.callout)
                    .foregroundStyle(LearnColor.textSecondary)
                    .monospacedDigit()
                Spacer()
                Button("Undo") { trace.removeLast() }
                    .font(LearnFont.callout.weight(.semibold))
                    .foregroundStyle(LearnColor.accent)
                    .frame(minWidth: Size.minTouchTarget, minHeight: Size.minTouchTarget)
                    .disabled(trace.isEmpty)
            }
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
            placements[id] = nil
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
        guard let slot = nextSlot else { return }
        _ = place(id, in: slot)
    }

    private func place(_ componentId: String, in slotId: String) -> Bool {
        guard graded == nil, payload.component(id: componentId) != nil else { return false }
        // Each part exists once, so dragging a placed one moves it.
        for (slot, component) in placements where component == componentId { placements[slot] = nil }
        placements[slotId] = componentId
        selectedSlot = nil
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
            AccessibilityNotification.Announcement(run[shownStops - 1].note).post()
            try? await Task.sleep(for: .seconds(voiceOverEnabled ? RunPace.voiceOver : RunPace.normal))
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
        if payload.mode == .trace, graded == nil {
            let stops = trace.indices.filter { trace[$0] == node.id }.map { String($0 + 1) }
            if !stops.isEmpty {
                state.badge = stops.joined(separator: ", ")
                state.status = .selected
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
        return state
    }
}

/// Seconds the request rests at each stop.
private enum RunPace {
    static let normal = 1.1
    static let voiceOver = 3.0
}

/// The requirements a design has to meet.
private struct FactList: View {
    let facts: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            ForEach(facts, id: \.self) { fact in
                Label {
                    Text(verbatim: fact)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "smallcircle.filled.circle")
                        .foregroundStyle(LearnColor.accent)
                        .accessibilityHidden(true)
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
            }
        }
    }
}

/// What happened at each stop, so there is time to read it after the request moved on.
private struct RunLog: View {
    let stops: [SystemRunStop]
    let payload: SystemDesignPayload

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            ForEach(Array(stops.enumerated()), id: \.offset) { _, stop in
                Label {
                    Text(verbatim: "\(payload.node(id: stop.nodeId)?.label ?? ""): \(stop.note)")
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: stop.failed ? "xmark.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(stop.failed ? LearnColor.error : LearnColor.success)
                        .accessibilityLabel(stop.failed ? Text("Failed") : Text("Passed"))
                }
                .font(LearnFont.callout)
                .foregroundStyle(LearnColor.textPrimary)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
