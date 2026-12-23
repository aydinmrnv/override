import DesignSystem
import Grading
import Models
import SwiftUI

/// System Design, trace mode (docs/05-exercise-types.md): the request stands at the first box, and
/// the learner taps where it goes next, one stop at a time. A right tap moves it there and says
/// what happens. A wrong one shakes and says why, and they try again. The first pick at every stop
/// is what gets graded.
struct TraceRequestView: View {
    let item: SystemDesign
    let onAnswer: (AnswerResult) -> Void

    /// How many stops the request has reached.
    @State private var reached = 1
    /// The first pick at every stop. The first stop is given.
    @State private var picks: [String]
    @State private var miss: Miss?
    @State private var result: AnswerResult?

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private struct Miss: Hashable {
        let nodeId: String
        let reason: String
        /// Counts up, so the same wrong box is felt again.
        let attempt: Int
    }

    init(item: SystemDesign, onAnswer: @escaping (AnswerResult) -> Void) {
        self.item = item
        self.onAnswer = onAnswer
        _picks = State(initialValue: (item.payload.path?.first?.node).map { [$0] } ?? [])
    }

    private var payload: SystemDesignPayload { item.payload }
    private var stops: [SystemRunStop] { simulatedRun(payload, placements: [:]) }
    private var current: SystemRunStop? { stops.indices.contains(reached - 1) ? stops[reached - 1] : nil }
    private var isDone: Bool { reached >= stops.count }

    var body: some View {
        ExerciseScaffold(
            prompt: Text(verbatim: payload.prompt),
            canCheck: false,
            isAnswered: result != nil,
            onCheck: {},
            showsCheck: false,
            scrollTarget: isPinned && !isDone && reached > 1 ? current.map { AnyHashable($0.nodeId) } : nil,
            caption: isPinned ? AnyView(status) : nil
        ) {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                if let facts = payload.facts { FactList(facts: facts) }
                SystemDiagram(
                    payload: payload,
                    box: { box($0) },
                    requestAt: current?.nodeId,
                    onTap: isDone ? nil : { tapped($0) }
                )
            }
        } answer: {
            if result != nil {
                RunLog(stops: stops, payload: payload)
            } else if !isPinned {
                status
            }
        }
        .task(id: isDone) { await report() }
        .haptic(.selection, trigger: reached)
        .haptic(.error, trigger: miss) { _, new in new != nil }
        .haptic(.success, trigger: result?.isCorrect == true)
    }

    /// In the bottom bar, so it shows wherever the diagram is scrolled. At accessibility text sizes
    /// it would leave no room for the diagram, so it goes under it.
    private var isPinned: Bool { !dynamicTypeSize.isAccessibilitySize }

    /// What happens where the request is now, or why the last tap was wrong, and the question.
    private var status: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            if let miss {
                Label {
                    Text(verbatim: miss.reason)
                } icon: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(LearnColor.error)
                        .accessibilityHidden(true)
                }
                .font(LearnFont.body)
            } else if let current {
                RunStopRow(stop: current, payload: payload)
            }
            if !isDone {
                Text("Where does it go next?")
                    .font(LearnFont.headline)
            }
        }
        .foregroundStyle(LearnColor.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Moves

    private func tapped(_ id: String) {
        guard !isDone, let current, id != current.nodeId else { return }
        if picks.count == reached { picks.append(id) }
        if id == stops[reached].nodeId {
            miss = nil
            reached += 1
            Placement.announce(RunStopRow.spoken(stops[reached - 1], in: payload))
        } else {
            let reason = reason(from: current.nodeId, to: id)
            miss = Miss(nodeId: id, reason: reason, attempt: (miss?.attempt ?? 0) + 1)
            Placement.announce(reason)
        }
    }

    private func reason(from: String, to: String) -> String {
        let isLinked = payload.links.contains { ($0.from == from && $0.to == to) || ($0.from == to && $0.to == from) }
        guard !isLinked, let start = payload.node(id: from)?.label, let end = payload.node(id: to)?.label else {
            return String(localized: "Not yet. Something else comes first.")
        }
        return String(localized: "There is no arrow between \(start) and \(end).")
    }

    /// The last stop stays for a moment, or until VoiceOver has read it, before the result covers it.
    private func report() async {
        guard isDone, result == nil, let last = stops.last else { return }
        let spoken = RunStopRow.spoken(last, in: payload)
        try? await Task.sleep(for: .seconds(voiceOverEnabled ? RunPace.voiceOver(for: spoken) : RunPace.normal))
        guard !Task.isCancelled else { return }
        let graded = grade(item, trace: picks)
        result = graded
        onAnswer(graded)
    }

    // MARK: Boxes

    private func box(_ node: SystemDesignPayload.Node) -> DiagramBox {
        var state = DiagramBox(kind: node.kind, title: node.label, detail: node.detail, status: .idle)
        let visits = stops.indices.prefix(reached).filter { stops[$0].nodeId == node.id }.map { String($0 + 1) }
        if !visits.isEmpty {
            state.badge = visits.joined(separator: ", ")
            state.status = .visited
        }
        if result != nil {
            if let isRight = traceMark(payload, trace: picks, nodeId: node.id) { state.status = isRight ? .correct : .incorrect }
        } else if let miss, miss.nodeId == node.id {
            state.status = .incorrect
        } else if current?.nodeId == node.id {
            state.status = .selected
        }
        return state
    }
}

#Preview("Light") { TraceRequestView(item: HandsOnPreviewData.trace) { _ in } }

#Preview("Dark") {
    TraceRequestView(item: HandsOnPreviewData.trace) { _ in }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    TraceRequestView(item: HandsOnPreviewData.trace) { _ in }
        .dynamicTypeSize(.accessibility5)
}
