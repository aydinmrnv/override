/// Pure grading functions (docs/05-exercise-types.md, docs/10-ios-app.md).
/// Views never decide correctness themselves: they call `grade` and show the result.
import Models

/// The outcome of one answer, with everything the result banner needs.
public struct AnswerResult: Hashable, Sendable {
    /// The correct answer, for the reveal.
    public enum CorrectAnswer: Hashable, Sendable {
        /// The correct option of a choice exercise, with its text.
        case option(index: Int, text: String)
        /// The correct zero-based code lines, ascending.
        case lines([Int])
        /// Sort It: the correct group label of every item, in the payload's item order.
        case groups([String])
        /// Pick the File: the correct file paths, in the payload's file order.
        case files([String])
    }

    public let exerciseId: String
    public let isCorrect: Bool
    public let correctAnswer: CorrectAnswer
    public let explanation: String
    public let altExplanation: String?

    public init(exerciseId: String, isCorrect: Bool, correctAnswer: CorrectAnswer, explanation: String, altExplanation: String?) {
        self.exerciseId = exerciseId
        self.isCorrect = isCorrect
        self.correctAnswer = correctAnswer
        self.explanation = explanation
        self.altExplanation = altExplanation
    }

    init(_ item: some ExerciseItem, isCorrect: Bool, correctAnswer: CorrectAnswer) {
        self.init(
            exerciseId: item.id,
            isCorrect: isCorrect,
            correctAnswer: correctAnswer,
            explanation: item.explanation,
            altExplanation: item.altExplanation
        )
    }
}

/// Predict the Output: correct only when the chosen option is the stored (machine-verified)
/// answer. An index outside the options is wrong, never a crash.
public func grade(_ item: PredictOutput, answerIndex: Int) -> AnswerResult {
    let payload = item.payload
    let text = payload.options.indices.contains(payload.answerIndex) ? payload.options[payload.answerIndex] : ""
    return AnswerResult(
        item,
        isCorrect: answerIndex == payload.answerIndex,
        correctAnswer: .option(index: payload.answerIndex, text: text)
    )
}

/// Tap the Line: correct only when the selection is exactly the answer lines (no missing
/// lines, no extra lines). An empty selection is wrong.
public func grade(_ item: TapTheLine, selectedLines: Set<Int>) -> AnswerResult {
    let answer = Set(item.payload.answerLines)
    return AnswerResult(
        item,
        isCorrect: !selectedLines.isEmpty && selectedLines == answer,
        correctAnswer: .lines(answer.sorted())
    )
}

/// Sort It: the items (zero-based, payload order) that are not in their correct group.
/// `placements` maps an item index to the group index it was placed in. An unplaced item,
/// or one placed in a group that does not exist, counts as misplaced.
public func misplacedItems(_ item: SortIt, placements: [Int: Int]) -> Set<Int> {
    Set(item.payload.items.indices.filter { placements[$0] != item.payload.items[$0].group })
}

/// Sort It: correct only when every item is in its correct group. No partial credit: one
/// misplaced or unplaced item makes the answer wrong (docs/05-exercise-types.md, Sort It).
public func grade(_ item: SortIt, placements: [Int: Int]) -> AnswerResult {
    let payload = item.payload
    let labels = payload.items.map { payload.groups.indices.contains($0.group) ? payload.groups[$0.group] : "" }
    return AnswerResult(
        item,
        isCorrect: misplacedItems(item, placements: placements).isEmpty,
        correctAnswer: .groups(labels)
    )
}

/// Pick the File: correct only when the selected files are exactly the correct files (no
/// missing file, no extra file). An empty selection is wrong (docs/05-exercise-types.md).
public func grade(_ item: PickTheFile, selectedFiles: Set<Int>) -> AnswerResult {
    let payload = item.payload
    let answer = Set(payload.answerFiles)
    let paths = payload.files.indices.filter(answer.contains).map { payload.files[$0] }
    return AnswerResult(
        item,
        isCorrect: !selectedFiles.isEmpty && selectedFiles == answer,
        correctAnswer: .files(paths)
    )
}

/// Pick the File: the selected files that are not correct files, for the error marks.
public func wrongPicks(_ item: PickTheFile, selectedFiles: Set<Int>) -> Set<Int> {
    selectedFiles.subtracting(item.payload.answerFiles)
}
