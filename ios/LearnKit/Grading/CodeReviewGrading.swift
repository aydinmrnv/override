import Models

/// Code Review (docs/19-screens.md, S23): the verdict must match, and for every verdict but
/// Approve the selected lines must be exactly the stored problem lines. A genuinely fine PR is
/// right only with Approve. One result, so at most one heart per exercise.
public func grade(_ item: CodeReview, verdict: CodeReviewPayload.Verdict, selectedLines: Set<Int>) -> AnswerResult {
    let payload = item.payload
    let answerLines = Set(payload.problemLines)
    let linesMatch = payload.verdict.needsLine ? (!selectedLines.isEmpty && selectedLines == answerLines) : true
    return AnswerResult(
        item,
        isCorrect: verdict == payload.verdict && linesMatch,
        correctAnswer: .text(codeReviewAnswerText(payload))
    )
}

/// The readable answer for the reveal: "Security issue, line 2".
func codeReviewAnswerText(_ payload: CodeReviewPayload) -> String {
    let verdict = switch payload.verdict {
    case .approve: "Approve"
    case .bug: "Bug"
    case .security: "Security issue"
    case .overcomplicated: "Overcomplicated"
    }
    let lines = payload.problemLines.sorted().map { String($0 + 1) }
    switch lines.count {
    case 0: return verdict
    case 1: return "\(verdict), line \(lines[0])"
    default: return "\(verdict), lines \(lines.joined(separator: ", "))"
    }
}
