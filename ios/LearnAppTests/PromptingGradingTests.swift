import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

/// Grades an item with its own stored key. Used by the bundled-content tests for every type.
func storedAnswerGradesCorrect(_ exercise: Exercise) -> Bool {
    switch exercise {
    case .predictOutput(let item): grade(item, answerIndex: item.payload.answerIndex).isCorrect
    case .tapTheLine(let item): grade(item, selectedLines: Set(item.payload.answerLines)).isCorrect
    case .multipleChoice(let item): grade(item, answerIndex: item.payload.answerIndex).isCorrect
    case .fillBlank(let item):
        grade(item, fills: Dictionary(uniqueKeysWithValues: item.payload.blanks.enumerated().compactMap { index, blank in
            blank.accepted.first.map { (index, $0) }
        })).isCorrect
    case .orderSteps(let item): grade(item, order: item.payload.correctOrder).isCorrect
    case .pickBetterPrompt(let item): grade(item, answerIndex: item.payload.answerIndex).isCorrect
    case .predictAISays(let item): grade(item, answerIndex: item.payload.answerIndex).isCorrect
    case .tapThePart(let item): grade(item, selectedSpanIds: Set(item.payload.answerSpanIds)).isCorrect
    case .sortIt(let item):
        grade(item, assignments: Dictionary(uniqueKeysWithValues: item.payload.items.map { ($0.id, $0.group) })).isCorrect
    case .codeReview(let item):
        grade(item, verdict: item.payload.verdict, selectedLines: Set(item.payload.problemLines)).isCorrect
    case .spotHallucination(let item):
        grade(
            item,
            selectedSpanIds: Set(item.payload.hallucinationSpanIds),
            allSupported: item.payload.hallucinationSpanIds.isEmpty
        ).isCorrect
    case .buildThePrompt(let item):
        grade(
            item,
            placements: Dictionary(uniqueKeysWithValues: item.payload.slots.filter(\.required).compactMap { slot in
                slot.accepted.first.map { (slot.id, $0) }
            })
        ).isCorrect
    case .systemDesign(let item):
        switch item.payload.mode {
        case .build:
            grade(item, placements: Dictionary(uniqueKeysWithValues: item.payload.slots.compactMap { slot in
                slot.accepted?.first.map { (slot.id, $0) }
            })).isCorrect
        case .trace: grade(item, trace: (item.payload.path ?? []).map(\.node)).isCorrect
        case .find: grade(item, foundNodeIds: Set(item.payload.answerNodeIds ?? [])).isCorrect
        }
    case .packContext(let item):
        grade(item, includedIds: Set(item.payload.items.filter { $0.keep == .must }.map(\.id))).isCorrect
    case .driveAgent(let item): grade(item, firstPicks: item.payload.steps.map(\.answerIndex)).isCorrect
    }
}

@MainActor
struct ChoiceGradingTests {
    @Test func multipleChoiceKeyAndOutOfRange() {
        let item = PromptingPreviewData.multipleChoice
        #expect(grade(item, answerIndex: 1).isCorrect)
        #expect(!grade(item, answerIndex: 0).isCorrect)
        #expect(!grade(item, answerIndex: 9).isCorrect)
        #expect(grade(item, answerIndex: 0).correctAnswer == .option(index: 1, text: item.payload.options[1]))
    }

    @Test func pickBetterPromptBothModes() {
        #expect(grade(PromptingPreviewData.pickBetterPrompt, answerIndex: 1).isCorrect)
        #expect(!grade(PromptingPreviewData.pickBetterPrompt, answerIndex: 0).isCorrect)
        #expect(grade(PromptingPreviewData.pickFollowUp, answerIndex: 1).isCorrect)
        #expect(!grade(PromptingPreviewData.pickFollowUp, answerIndex: 2).isCorrect)
        #expect(PromptingPreviewData.pickFollowUp.payload.isFollowUp)
    }

    @Test func predictAISays() {
        #expect(grade(PromptingPreviewData.predictAISays, answerIndex: 0).isCorrect)
        #expect(!grade(PromptingPreviewData.predictAISays, answerIndex: 2).isCorrect)
        #expect(!grade(PromptingPreviewData.predictAISays, answerIndex: -1).isCorrect)
    }
}

@MainActor
struct TapThePartGradingTests {
    private var item: TapThePart { PromptingPreviewData.tapThePart }

    @Test func exactSelectionOnly() {
        #expect(grade(item, selectedSpanIds: ["s1"]).isCorrect)
        #expect(!grade(item, selectedSpanIds: ["s1", "s2"]).isCorrect)
        #expect(!grade(item, selectedSpanIds: ["s2"]).isCorrect)
        #expect(!grade(item, selectedSpanIds: []).isCorrect)
    }

    @Test func revealQuotesTheAnswer() {
        #expect(grade(item, selectedSpanIds: ["s2"]).correctAnswer == .text("\u{201C}Write something about our new product\u{201D}"))
    }
}

@MainActor
struct SpotHallucinationGradingTests {
    private var item: SpotHallucination { PromptingPreviewData.spotHallucination }

    @Test func findTheMadeUpClaim() {
        #expect(grade(item, selectedSpanIds: ["a3"], allSupported: false).isCorrect)
        #expect(!grade(item, selectedSpanIds: ["a3", "a1"], allSupported: false).isCorrect)
        #expect(!grade(item, selectedSpanIds: [], allSupported: true).isCorrect)
        #expect(!grade(item, selectedSpanIds: ["a3"], allSupported: true).isCorrect)
    }

    @Test func allSupportedItems() {
        let p = item.payload
        let clean = SpotHallucination(
            id: "sth_clean",
            unitId: "u01",
            concepts: ["checking"],
            difficulty: 1,
            language: .text,
            explanation: "Every claim is in the article.",
            payload: SpotHallucinationPayload(
                task: p.task,
                source: p.source,
                answer: Array(p.answer.prefix(2)),
                hasHallucination: false,
                hallucinationSpanIds: []
            )
        )
        #expect(grade(clean, selectedSpanIds: [], allSupported: true).isCorrect)
        #expect(!grade(clean, selectedSpanIds: ["a1"], allSupported: false).isCorrect)
        #expect(grade(clean, selectedSpanIds: ["a1"], allSupported: false).correctAnswer == .allSupported)
        #expect(stages(of: clean) == [.find])
    }

    @Test func diagnoseAndFixFollowFind() {
        #expect(stages(of: item) == [.find, .diagnose, .fix])
        #expect(grade(item, diagnosisIndex: 0).isCorrect)
        #expect(!grade(item, diagnosisIndex: 1).isCorrect)
        #expect(!grade(item, diagnosisIndex: 9).isCorrect)
        #expect(grade(item, diagnosisIndex: 2).correctAnswer == .option(index: 0, text: "Not in the article"))
        #expect(grade(item, fixIndex: 1).isCorrect)
        #expect(!grade(item, fixIndex: 0).isCorrect)
    }

    @Test func stagesFollowTheStoredOptions() {
        let p = item.payload
        let findOnly = SpotHallucination(
            id: "sth_find",
            unitId: "u01",
            concepts: ["checking"],
            difficulty: 1,
            language: .text,
            explanation: "The article never mentions accidents.",
            payload: SpotHallucinationPayload(
                task: p.task,
                source: p.source,
                answer: p.answer,
                hasHallucination: true,
                hallucinationSpanIds: ["a3"],
                hallucinationType: "invented-fact",
                diagnosisOptions: p.diagnosisOptions,
                diagnosisAnswerIndex: p.diagnosisAnswerIndex
            )
        )
        #expect(stages(of: findOnly) == [.find, .diagnose])
        #expect(!grade(findOnly, fixIndex: 0).isCorrect)
    }
}

@MainActor
struct SortItGradingTests {
    private var item: SortIt { PromptingPreviewData.sortIt }

    @Test func everyItemInItsGroup() {
        let right = ["i1": "safe", "i2": "never", "i3": "safe", "i4": "never"]
        #expect(grade(item, assignments: right).isCorrect)
        var oneWrong = right
        oneWrong["i3"] = "never"
        #expect(!grade(item, assignments: oneWrong).isCorrect)
        var missing = right
        missing["i4"] = nil
        #expect(!grade(item, assignments: missing).isCorrect)
    }
}

@MainActor
struct BuildThePromptGradingTests {
    private var item: BuildThePrompt { PromptingPreviewData.buildThePrompt }

    @Test func requiredSlotsFilledWithAcceptedChips() {
        #expect(grade(item, placements: ["goal": "c1", "audience": "c2", "format": "c4"]).isCorrect)
        #expect(grade(item, placements: ["goal": "c1", "audience": "c2", "constraints": "c3", "format": "c4"]).isCorrect)
    }

    @Test func missingRequiredSlotIsWrong() {
        #expect(!grade(item, placements: ["goal": "c1", "format": "c4"]).isCorrect)
    }

    @Test func distractorOrNeverChipIsWrong() {
        #expect(!grade(item, placements: ["goal": "c5", "audience": "c2", "format": "c4"]).isCorrect)
        #expect(!grade(item, placements: ["goal": "c1", "audience": "c2", "constraints": "c6", "format": "c4"]).isCorrect)
    }

    @Test func revealIsACorrectPrompt() {
        let reveal = grade(item, placements: [:]).correctAnswer
        #expect(reveal == .text(exampleAnswer(item.payload)))
        #expect(exampleAnswer(item.payload).hasPrefix("Write a reminder"))
    }
}

@MainActor
struct PromptingDecodingTests {
    @Test func textItemsDecodeWithoutLanguage() throws {
        let json = """
        {"id":"mc_u01_0001","type":"multipleChoice","unitId":"u01","concepts":["prediction"],"difficulty":1,
         "basedOn":[],"explanation":"Because.","payload":{"prompt":"Q?","options":["A","B"],"answerIndex":0}}
        """
        let exercise = try JSONDecoder().decode(Exercise.self, from: Data(json.utf8))
        guard case .multipleChoice(let item) = exercise else {
            Issue.record("decoded as \(exercise.type)")
            return
        }
        #expect(item.language == .text)
    }

    @Test func spanBreakKeyDecodes() throws {
        let json = #"{"id":"s1","text":"Hi","role":"source","break":true}"#
        let span = try JSONDecoder().decode(TextSpan.self, from: Data(json.utf8))
        #expect(span.startsParagraph == true)
        #expect(span.role == .source)
    }
}
