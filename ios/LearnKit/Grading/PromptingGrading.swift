/// Pure grading for the prompting exercise types (docs/05-exercise-types.md). Every type here
/// is tier A: the answer is compared to a stored key that the pipeline verified. Keys that point
/// nowhere make the answer wrong, never a crash.
import Models

private func optionText(_ options: [String], _ index: Int) -> String {
    options.indices.contains(index) ? options[index] : ""
}

/// Multiple Choice: the chosen option is the stored answer.
public func grade(_ item: MultipleChoice, answerIndex: Int) -> AnswerResult {
    let p = item.payload
    return AnswerResult(
        item,
        isCorrect: p.options.indices.contains(answerIndex) && answerIndex == p.answerIndex,
        correctAnswer: .option(index: p.answerIndex, text: optionText(p.options, p.answerIndex))
    )
}

/// Pick the Better Prompt (both modes): the chosen prompt or follow-up is the stored answer.
public func grade(_ item: PickBetterPrompt, answerIndex: Int) -> AnswerResult {
    let p = item.payload
    return AnswerResult(
        item,
        isCorrect: p.options.indices.contains(answerIndex) && answerIndex == p.answerIndex,
        correctAnswer: .option(index: p.answerIndex, text: optionText(p.options, p.answerIndex))
    )
}

/// Predict What the AI Will Say: the chosen behavior is the one recorded runs showed most.
public func grade(_ item: PredictAISays, answerIndex: Int) -> AnswerResult {
    let p = item.payload
    return AnswerResult(
        item,
        isCorrect: p.options.indices.contains(answerIndex) && answerIndex == p.answerIndex,
        correctAnswer: .option(index: p.answerIndex, text: optionText(p.options, p.answerIndex))
    )
}

/// Sort It: correct only when every item is in its group. No partial credit at launch.
/// - Parameter assignments: item id to group id. Unassigned items are wrong.
public func grade(_ item: SortIt, assignments: [String: String]) -> AnswerResult {
    let p = item.payload
    let isCorrect = !p.items.isEmpty && p.items.allSatisfy { assignments[$0.id] == $0.group }
    let readable = p.groups.compactMap { group -> String? in
        let members = p.items.filter { $0.group == group.id }.map(\.text)
        return members.isEmpty ? nil : "\(group.label): \(members.joined(separator: ", "))"
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(readable.joined(separator: ". ")))
}

/// Tap the Part: correct only when the selection is exactly the answer spans.
public func grade(_ item: TapThePart, selectedSpanIds: Set<String>) -> AnswerResult {
    let p = item.payload
    let answer = Set(p.answerSpanIds)
    let texts = p.spans.filter { answer.contains($0.id) }.map { "\u{201C}\($0.text.trimmed)\u{201D}" }
    return AnswerResult(
        item,
        isCorrect: !selectedSpanIds.isEmpty && selectedSpanIds == answer,
        correctAnswer: .text(texts.joined(separator: ", "))
    )
}

/// Spot the Hallucination, Find mode: tap the unsupported claims, or "All supported" when
/// there are none.
/// - Parameters:
///   - selectedSpanIds: answer spans the learner marked as made up.
///   - allSupported: the learner chose "All supported".
public func grade(_ item: SpotHallucination, selectedSpanIds: Set<String>, allSupported: Bool) -> AnswerResult {
    let p = item.payload
    let answer = Set(p.hallucinationSpanIds)
    let isCorrect: Bool
    if answer.isEmpty {
        isCorrect = allSupported && selectedSpanIds.isEmpty
    } else {
        isCorrect = !allSupported && selectedSpanIds == answer
    }
    let reveal: AnswerResult.CorrectAnswer
    if answer.isEmpty {
        reveal = .allSupported
    } else {
        reveal = .text(p.answer.filter { answer.contains($0.id) }.map { "\u{201C}\($0.text.trimmed)\u{201D}" }.joined(separator: ", "))
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: reveal)
}

/// The steps of one Spot the Hallucination item, in order (docs/05-exercise-types.md, answer
/// modes). Find always comes first. Diagnose and Fix follow only when the item has a made-up
/// claim and stores options for them, so difficulty ramps by content, not by code.
public enum SpotHallucinationStage: Hashable, Sendable {
    case find
    case diagnose
    case fix
}

public func stages(of item: SpotHallucination) -> [SpotHallucinationStage] {
    let p = item.payload
    guard p.hasHallucination, !p.hallucinationSpanIds.isEmpty else { return [.find] }
    var result: [SpotHallucinationStage] = [.find]
    if let options = p.diagnosisOptions, !options.isEmpty, p.diagnosisAnswerIndex != nil { result.append(.diagnose) }
    if let options = p.fixOptions, !options.isEmpty, p.fixAnswerIndex != nil { result.append(.fix) }
    return result
}

/// Spot the Hallucination, Diagnose mode: the chosen problem is the stored one.
public func grade(_ item: SpotHallucination, diagnosisIndex: Int) -> AnswerResult {
    let p = item.payload
    let options = p.diagnosisOptions ?? []
    let key = p.diagnosisAnswerIndex ?? -1
    return AnswerResult(
        item,
        isCorrect: options.indices.contains(diagnosisIndex) && diagnosisIndex == key,
        correctAnswer: .option(index: key, text: optionText(options, key))
    )
}

/// Spot the Hallucination, Fix mode: the chosen follow-up is the stored one.
public func grade(_ item: SpotHallucination, fixIndex: Int) -> AnswerResult {
    let p = item.payload
    let options = p.fixOptions ?? []
    let key = p.fixAnswerIndex ?? -1
    return AnswerResult(
        item,
        isCorrect: options.indices.contains(fixIndex) && fixIndex == key,
        correctAnswer: .option(index: key, text: optionText(options, key))
    )
}

/// Build the Prompt: every required slot holds an accepted chip, every placed chip is accepted
/// for its slot, and no "never" chip is used.
/// - Parameter placements: slot id to chip id. Empty optional slots are fine.
public func grade(_ item: BuildThePrompt, placements: [String: String]) -> AnswerResult {
    let p = item.payload
    let slotsById = Dictionary(p.slots.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    let usesNever = placements.values.contains { p.chip(id: $0)?.isNever ?? false }
    let placedAreAccepted = placements.allSatisfy { slotId, chipId in
        slotsById[slotId]?.accepted.contains(chipId) ?? false
    }
    let requiredFilled = p.slots.filter(\.required).allSatisfy { slot in
        placements[slot.id].map(slot.accepted.contains) ?? false
    }
    let isCorrect = !usesNever && placedAreAccepted && requiredFilled
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(exampleAnswer(p)))
}

/// A correct prompt built from the first accepted chip of each required slot, for the reveal.
public func exampleAnswer(_ p: BuildThePromptPayload) -> String {
    p.slots
        .filter(\.required)
        .compactMap { $0.accepted.first.flatMap(p.chip(id:))?.text }
        .joined(separator: " ")
}

private extension String {
    var trimmed: String {
        var s = Substring(self)
        while let c = s.first, c.isWhitespace { s.removeFirst() }
        while let c = s.last, c.isWhitespace { s.removeLast() }
        return String(s)
    }
}
