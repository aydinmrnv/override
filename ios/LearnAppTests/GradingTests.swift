import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func predictOutput(options: [String], answerIndex: Int, altExplanation: String? = nil) -> PredictOutput {
    PredictOutput(
        id: "po_test_0001",
        unitId: "u01",
        concepts: ["types"],
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        altExplanation: altExplanation,
        payload: PredictOutputPayload(code: ["console.log(\"2\" + 2);"], options: options, answerIndex: answerIndex)
    )
}

private func tapTheLine(lines: Int = 4, answerLines: [Int]) -> TapTheLine {
    TapTheLine(
        id: "ttl_test_0001",
        unitId: "u01",
        concepts: ["variables"],
        difficulty: 1,
        language: .javascript,
        explanation: "That line sets it.",
        payload: TapTheLinePayload(
            prompt: "Tap it.",
            code: (0..<lines).map { "let v\($0) = \($0);" },
            answerLines: answerLines
        )
    )
}

struct PredictOutputGradingTests {
    private let item = predictOutput(options: ["4", "22", "\"2\"2", "Error"], answerIndex: 1, altExplanation: "Text joins.")

    @Test func correctOptionIsCorrect() {
        let result = grade(item, answerIndex: 1)
        #expect(result.isCorrect)
        #expect(result.exerciseId == "po_test_0001")
        #expect(result.correctAnswer == .option(index: 1, text: "22"))
        #expect(result.explanation == "Because.")
        #expect(result.altExplanation == "Text joins.")
    }

    @Test(arguments: [0, 2, 3])
    func otherOptionsAreIncorrectAndRevealTheAnswer(answerIndex: Int) {
        let result = grade(item, answerIndex: answerIndex)
        #expect(!result.isCorrect)
        #expect(result.correctAnswer == .option(index: 1, text: "22"))
        #expect(result.explanation == "Because.")
    }

    @Test(arguments: [-1, 4, Int.max, Int.min])
    func indicesOutsideTheOptionsAreIncorrect(answerIndex: Int) {
        #expect(!grade(item, answerIndex: answerIndex).isCorrect)
    }

    @Test func multiLineAnswerKeepsItsLineBreaks() {
        let multiLine = predictOutput(options: ["5\n1", "5\n5", "1\n1", "1\n5"], answerIndex: 0)
        #expect(grade(multiLine, answerIndex: 0).isCorrect)
        #expect(grade(multiLine, answerIndex: 0).correctAnswer == .option(index: 0, text: "5\n1"))
        // Same first line, different second line: still wrong.
        #expect(!grade(multiLine, answerIndex: 1).isCorrect)
    }

    @Test func errorAnswerIsGradedLikeAnyOption() {
        let throwing = predictOutput(options: ["Sam", "Alex", "Error", "undefined"], answerIndex: 2)
        #expect(grade(throwing, answerIndex: 2).isCorrect)
        #expect(!grade(throwing, answerIndex: 3).isCorrect)
    }

    @Test func missingAltExplanationStaysNil() {
        let plain = predictOutput(options: ["1", "2", "3"], answerIndex: 2)
        #expect(grade(plain, answerIndex: 2).altExplanation == nil)
    }
}

struct TapTheLineGradingTests {
    @Test func correctLineIsCorrect() {
        let result = grade(tapTheLine(answerLines: [0]), selectedLines: [0])
        #expect(result.isCorrect)
        #expect(result.correctAnswer == .lines([0]))
        #expect(result.explanation == "That line sets it.")
    }

    @Test(arguments: [1, 2, 3])
    func wrongLineIsIncorrect(line: Int) {
        let result = grade(tapTheLine(answerLines: [0]), selectedLines: [line])
        #expect(!result.isCorrect)
        #expect(result.correctAnswer == .lines([0]))
    }

    @Test func emptySelectionIsIncorrect() {
        #expect(!grade(tapTheLine(answerLines: [0]), selectedLines: []).isCorrect)
        #expect(!grade(tapTheLine(answerLines: [1, 2]), selectedLines: []).isCorrect)
    }

    @Test func extraLinesAreIncorrect() {
        #expect(!grade(tapTheLine(answerLines: [0]), selectedLines: [0, 1]).isCorrect)
    }

    @Test func multiLineAnswerNeedsEveryLine() {
        let item = tapTheLine(answerLines: [3, 1])
        #expect(grade(item, selectedLines: [1, 3]).isCorrect)
        #expect(!grade(item, selectedLines: [1]).isCorrect)
        #expect(!grade(item, selectedLines: [3]).isCorrect)
        #expect(!grade(item, selectedLines: [1, 2, 3]).isCorrect)
        // Revealed lines are ascending, whatever order the content lists them in.
        #expect(grade(item, selectedLines: [1]).correctAnswer == .lines([1, 3]))
    }

    @Test(arguments: [-1, 4, 99])
    func linesOutsideTheCodeAreIncorrect(line: Int) {
        #expect(!grade(tapTheLine(answerLines: [0]), selectedLines: [line]).isCorrect)
    }

    @Test func multipleSelectionOnlyWhenSeveralLinesAreCorrect() {
        #expect(!tapTheLine(answerLines: [0]).payload.allowsMultipleSelection)
        #expect(tapTheLine(answerLines: [0, 2]).payload.allowsMultipleSelection)
    }
}

/// Every authored item grades its own stored answer as correct and everything else as wrong.
struct BundledContentGradingTests {
    @Test func storedAnswersGradeCorrect() throws {
        let library = ContentLibrary.bundled()
        #expect(!library.exercises.isEmpty)
        for exercise in library.exercises.values {
            switch exercise {
            case .predictOutput(let item):
                for index in item.payload.options.indices {
                    let result = grade(item, answerIndex: index)
                    #expect(result.isCorrect == (index == item.payload.answerIndex), "\(item.id) option \(index)")
                }
            case .tapTheLine(let item):
                #expect(grade(item, selectedLines: Set(item.payload.answerLines)).isCorrect, "\(item.id)")
                for line in item.payload.code.indices where !item.payload.answerLines.contains(line) {
                    #expect(!grade(item, selectedLines: [line]).isCorrect, "\(item.id) line \(line)")
                }
            case .sortIt(let item):
                let answer = Dictionary(uniqueKeysWithValues: item.payload.items.enumerated().map { ($0.offset, $0.element.group) })
                #expect(grade(item, placements: answer).isCorrect, "\(item.id)")
                for index in answer.keys {
                    var moved = answer
                    moved[index] = (answer[index]! + 1) % item.payload.groups.count
                    #expect(!grade(item, placements: moved).isCorrect, "\(item.id) item \(index)")
                }
            case .pickTheFile(let item):
                let answer = Set(item.payload.answerFiles)
                #expect(grade(item, selectedFiles: answer).isCorrect, "\(item.id)")
                for file in item.payload.files.indices where !answer.contains(file) {
                    #expect(!grade(item, selectedFiles: [file]).isCorrect, "\(item.id) file \(file)")
                }
            }
        }
    }
}

struct OptionMarkerTests {
    @Test func lettersStartAtA() {
        #expect((0..<4).map(OptionMarker.letter(for:)) == ["A", "B", "C", "D"])
    }

    @Test func fallsBackToNumbersPastZ() {
        #expect(OptionMarker.letter(for: 26) == "27")
    }
}
