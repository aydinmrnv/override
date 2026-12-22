import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

@MainActor
struct FillBlankGradingTests {
    @Test func allBlanksAcceptedIsCorrect() {
        let item = StepPreviewData.fillBlankText
        #expect(grade(item, fills: [0: "in 3 bullets", 1: "under 60 words"]).isCorrect)
    }

    @Test func wrongEmptyOrSwappedBlanksAreWrong() {
        let item = StepPreviewData.fillBlankText
        #expect(!grade(item, fills: [0: "make it good", 1: "under 60 words"]).isCorrect)
        #expect(!grade(item, fills: [0: "in 3 bullets"]).isCorrect)
        #expect(!grade(item, fills: [:]).isCorrect)
        #expect(!grade(item, fills: [0: "under 60 words", 1: "in 3 bullets"]).isCorrect)
    }

    @Test func acceptedVariantsAllPass() {
        let item = ExerciseEnvelope(
            id: "fb_variants", unitId: "u01", concepts: ["x"], difficulty: 1, language: .text, explanation: "e",
            payload: FillBlankPayload(text: "Write it {{0}}.", blanks: [.init(accepted: ["briefly", "in one line"])], wordBank: ["briefly", "in one line", "nicely"])
        )
        #expect(grade(item, fills: [0: "briefly"]).isCorrect)
        #expect(grade(item, fills: [0: "in one line"]).isCorrect)
        #expect(!grade(item, fills: [0: "nicely"]).isCorrect)
    }

    @Test func codeVariantAndReveal() {
        let item = StepPreviewData.fillBlankCode
        #expect(grade(item, fills: [0: "<"]).isCorrect)
        #expect(!grade(item, fills: [0: "<="]).isCorrect)
        #expect(grade(item, fills: [:]).correctAnswer == .text("let total = 0;\nfor (let i = 0; i < items.length; i++) {\n  total += items[i];\n}"))
    }

    @Test func revealFillsTheText() {
        #expect(filledAnswer(StepPreviewData.fillBlankText.payload) == "Summarize this report for my team in 3 bullets, under 60 words.")
    }

    @Test func parsesPlaceholders() {
        #expect(FillBlankSegment.parse("A {{0}} b {{1}}.") == [.text("A "), .blank(0), .text(" b "), .blank(1), .text(".")])
        #expect(FillBlankSegment.parse("{{0}}") == [.blank(0)])
        #expect(FillBlankSegment.parse("no blanks") == [.text("no blanks")])
        #expect(FillBlankSegment.parse("bad {{x}} one") == [.text("bad {{x}} one")])
    }

    @Test(arguments: [
        ("My team {{0}}, {{1}}.", [[.text("My")], [.text("team")], [.blank(0), .text(",")], [.blank(1), .text(".")]]),
        ("Say ({{0}}) or \"{{1}}\" now", [
            [.text("Say")], [.text("("), .blank(0), .text(")")], [.text("or")],
            [.text("\""), .blank(1), .text("\"")], [.text("now")],
        ]),
        ("{{0}} {{1}}", [[.blank(0)], [.blank(1)]]),
        ("{{0}}{{1}}", [[.blank(0), .blank(1)]]),
        ("{{0}}, then\nstop", [[.blank(0), .text(",")], [.text("then")], [.text("stop")]]),
    ] as [(String, [[FillBlankSegment]])])
    func punctuationStaysWithItsBlank(text: String, units: [[FillBlankSegment]]) {
        #expect(FillBlankSegment.units(FillBlankSegment.parse(text)) == units)
    }

    @Test func decodesTextAndCodeVariants() throws {
        let json = """
        {"id":"fb_t","type":"fillBlank","unitId":"u02","concepts":["c"],"difficulty":1,"basedOn":[],"explanation":"e",
         "payload":{"text":"Explain it {{0}}.","blanks":[{"accepted":["for a 10-year-old"]}],"wordBank":["for a 10-year-old","well"]}}
        """
        let exercise = try JSONDecoder().decode(Exercise.self, from: Data(json.utf8))
        guard case .fillBlank(let item) = exercise else {
            Issue.record("expected fillBlank")
            return
        }
        #expect(item.payload.text == "Explain it {{0}}.")
        #expect(item.payload.code == nil)
        #expect(storedAnswerGradesCorrect(exercise))
    }
}

@MainActor
struct OrderStepsGradingTests {
    @Test func storedOrderIsCorrect() {
        let item = StepPreviewData.orderSteps
        #expect(grade(item, order: [1, 2, 0]).isCorrect)
    }

    @Test func otherOrdersAreWrong() {
        let item = StepPreviewData.orderSteps
        #expect(!grade(item, order: [0, 1, 2]).isCorrect)
        #expect(!grade(item, order: [1, 2]).isCorrect)
        #expect(!grade(item, order: []).isCorrect)
        #expect(!grade(item, order: [1, 2, 0, 0]).isCorrect)
    }

    @Test func acceptedAlternativeOrders() {
        let item = ExerciseEnvelope(
            id: "ord_alt", unitId: "u01", concepts: ["x"], difficulty: 1, language: .text, explanation: "e",
            payload: OrderStepsPayload(prompt: "p", items: ["a", "b", "c"], correctOrder: [2, 0, 1], acceptedOrders: [[2, 1, 0]])
        )
        #expect(grade(item, order: [2, 0, 1]).isCorrect)
        #expect(grade(item, order: [2, 1, 0]).isCorrect)
        #expect(!grade(item, order: [0, 1, 2]).isCorrect)
    }

    @Test func revealListsStepsInOrder() {
        let result = grade(StepPreviewData.orderSteps, order: [])
        #expect(result.correctAnswer == .text("1. Ask the AI for its source\n2. Open the link yourself\n3. Compare the quote with the page"))
    }

    @Test func outOfRangeKeyNeverCrashes() {
        let item = ExerciseEnvelope(
            id: "ord_bad", unitId: "u01", concepts: ["x"], difficulty: 1, language: .text, explanation: "e",
            payload: OrderStepsPayload(prompt: "p", items: ["a", "b"], correctOrder: [1, 7])
        )
        #expect(!grade(item, order: [1, 0]).isCorrect)
    }
}
