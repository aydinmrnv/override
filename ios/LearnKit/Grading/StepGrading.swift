/// Pure grading for Fill the Blank and Order the Steps (docs/05-exercise-types.md). Both are
/// tier A: the answer is compared with a stored key that the pipeline verified.
import Models

/// Fill the Blank: correct only when every blank holds one of its accepted tokens.
/// - Parameter fills: blank index to the token placed there. Empty blanks are wrong.
public func grade(_ item: FillBlank, fills: [Int: String]) -> AnswerResult {
    let p = item.payload
    let isCorrect = !p.blanks.isEmpty && p.blanks.enumerated().allSatisfy { index, blank in
        fills[index].map(blank.accepted.contains) ?? false
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(filledAnswer(p)))
}

/// The text or code with the first accepted token in each blank, for the reveal.
public func filledAnswer(_ p: FillBlankPayload) -> String {
    let source = p.text ?? (p.code ?? []).joined(separator: "\n")
    return FillBlankSegment.parse(source).map { segment in
        switch segment {
        case .text(let text): text
        case .blank(let index): p.blanks.indices.contains(index) ? (p.blanks[index].accepted.first ?? "") : ""
        }
    }.joined()
}

/// Order the Steps: correct when the learner's sequence is the stored order or one of the
/// accepted alternatives.
/// - Parameter order: item indices in the order the learner placed them.
public func grade(_ item: OrderSteps, order: [Int]) -> AnswerResult {
    let p = item.payload
    let accepted = [p.correctOrder] + (p.acceptedOrders ?? [])
    let isCorrect = order.count == p.items.count && accepted.contains(order)
    let readable = p.correctOrder.enumerated().compactMap { position, index in
        p.items.indices.contains(index) ? "\(position + 1). \(p.items[index])" : nil
    }
    return AnswerResult(item, isCorrect: isCorrect, correctAnswer: .text(readable.joined(separator: "\n")))
}
