/// Pure grading for the hands-on types (docs/05-exercise-types.md, "Hands-on types"). All tier
/// A: the learner's choices are compared to the stored key. The simulated run after a System
/// Design answer only plays back what the key already decided.
import Models

/// System Design, build mode: every slot holds one of its accepted components.
/// - Parameter placements: slot (node) id to component id.
public func grade(_ item: SystemDesign, placements: [String: String]) -> AnswerResult {
    let p = item.payload
    let isCorrect = p.mode == .build && !p.slots.isEmpty && p.slots.allSatisfy { slot in
        placements[slot.id].map { slot.accepted?.contains($0) ?? false } ?? false
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(systemDesignAnswer(p)))
}

/// System Design, trace mode: the first pick at every stop is where the request really goes.
/// - Parameter trace: the given first stop, then the first pick at each later one.
public func grade(_ item: SystemDesign, trace: [String]) -> AnswerResult {
    let p = item.payload
    let answer = (p.path ?? []).map(\.node)
    return AnswerResult(
        item,
        isCorrect: p.mode == .trace && !answer.isEmpty && trace == answer,
        correctAnswer: .text(systemDesignAnswer(p))
    )
}

/// Whether every stop the learner put on this box is where the request really goes at that point.
/// `nil` when they never tapped it.
public func traceMark(_ p: SystemDesignPayload, trace: [String], nodeId: String) -> Bool? {
    let stops = trace.indices.filter { trace[$0] == nodeId }
    guard !stops.isEmpty else { return nil }
    let path = p.path ?? []
    return stops.allSatisfy { path.indices.contains($0) && path[$0].node == nodeId }
}

/// System Design, find mode: exactly the answer boxes are picked.
public func grade(_ item: SystemDesign, foundNodeIds: Set<String>) -> AnswerResult {
    let p = item.payload
    let answer = Set(p.answerNodeIds ?? [])
    return AnswerResult(
        item,
        isCorrect: p.mode == .find && !answer.isEmpty && foundNodeIds == answer,
        correctAnswer: .text(systemDesignAnswer(p))
    )
}

/// The right answer in words, for the reveal.
public func systemDesignAnswer(_ p: SystemDesignPayload) -> String {
    switch p.mode {
    case .build:
        return p.slots.compactMap { slot in
            slot.accepted?.first.flatMap(p.component(id:)).map { "\(slot.label): \($0.label)" }
        }.joined(separator: ", ")
    case .trace:
        return (p.path ?? []).compactMap { p.node(id: $0.node)?.label }.joined(separator: ", then ")
    case .find:
        return (p.answerNodeIds ?? []).compactMap { p.node(id: $0)?.label }.joined(separator: ", ")
    }
}

/// One stop of the simulated run after a build answer.
public struct SystemRunStop: Hashable, Sendable {
    public let nodeId: String
    public let note: String
    /// The request breaks here. Always the last stop.
    public let failed: Bool

    public init(nodeId: String, note: String, failed: Bool) {
        self.nodeId = nodeId
        self.note = note
        self.failed = failed
    }
}

/// The run for a build answer: the stored path, ending early at the first slot that holds a
/// wrong component, with what goes wrong there.
public func simulatedRun(_ p: SystemDesignPayload, placements: [String: String]) -> [SystemRunStop] {
    var run: [SystemRunStop] = []
    for stop in p.path ?? [] {
        if let slot = p.node(id: stop.node), let accepted = slot.accepted {
            let component = placements[slot.id]
            if !(component.map(accepted.contains) ?? false) {
                run.append(SystemRunStop(nodeId: stop.node, note: slot.consequence(of: component) ?? stop.note, failed: true))
                return run
            }
        }
        run.append(SystemRunStop(nodeId: stop.node, note: stop.note, failed: false))
    }
    return run
}

/// Pack the Context: everything needed is in, nothing harmful is in, and it fits the budget.
public func grade(_ item: PackContext, includedIds: Set<String>) -> AnswerResult {
    let p = item.payload
    let must = p.items.filter { $0.keep == .must }
    let isCorrect = !must.isEmpty
        && must.allSatisfy { includedIds.contains($0.id) }
        && !p.items.contains { $0.keep == .cut && includedIds.contains($0.id) }
        && p.cost(of: includedIds) <= p.budget
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(must.map(\.title).joined(separator: ", ")))
}

/// How one Pack the Context item turned out, for the reveal.
public enum PackOutcome: Hashable, Sendable {
    /// In, and that was fine.
    case included
    /// Out, and that was fine.
    case leftOut
    /// Out, but it was needed.
    case missing
    /// In, but it should be out.
    case unwanted

    public init(_ keep: PackContextPayload.Keep, isIncluded: Bool) {
        switch (keep, isIncluded) {
        case (.must, false): self = .missing
        case (.cut, true): self = .unwanted
        case (_, true): self = .included
        case (_, false): self = .leftOut
        }
    }

    public var isRight: Bool { self == .included || self == .leftOut }
}

/// Drive the Agent: the best move at every step, first try.
/// - Parameter firstPicks: the first choice made at each step, in order.
public func grade(_ item: DriveAgent, firstPicks: [Int]) -> AnswerResult {
    let steps = item.payload.steps
    let isCorrect = !steps.isEmpty && firstPicks == steps.map(\.answerIndex)
    let missed = zip(steps, firstPicks).enumerated().first { $1.0.answerIndex != $1.1 }?.offset
    let shown = missed ?? 0
    let best = steps.indices.contains(shown) && steps[shown].choices.indices.contains(steps[shown].answerIndex)
        ? steps[shown].choices[steps[shown].answerIndex].text : ""
    // With several moves the reveal says which one it belongs to.
    if let missed, steps.count > 1 {
        return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .move(number: missed + 1, text: best))
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(best))
}

/// Run the Query: the right option in every slot. The pipeline makes sure no other combination
/// returns the same rows.
/// - Parameter picks: one option index per slot, in order.
public func grade(_ item: RunQuery, picks: [Int]) -> AnswerResult {
    let p = item.payload
    let isCorrect = !p.answer.isEmpty && picks == p.answer
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(p.sql(picks: p.answer).joined(separator: " ")))
}
