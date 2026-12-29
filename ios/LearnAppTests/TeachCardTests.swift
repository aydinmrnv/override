import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try ContentLibrary.decoder().decode(T.self, from: Data(json.utf8))
}

private func teachCardJSON(id: String = "tc_u01_0001", payload: String) -> String {
    """
    { "id": "\(id)", "type": "teachCard", "unitId": "u01", "concepts": ["types"], "language": "javascript", "payload": \(payload) }
    """
}

/// The example from docs/12-data-models.md.
private let docPayload = #"""
{ "title": "Strings and numbers", "body": "Text in quotes is a string, even when it looks like a number. Adding a string and a number joins them.", "code": ["\"2\" + 2  // \"22\""], "glossaryTerm": "string" }
"""#

struct TeachCardDecodingTests {
    @Test func decodesTheDocumentedExample() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: docPayload))
        #expect(card.id == "tc_u01_0001")
        #expect(card.type == .teachCard)
        #expect(card.unitId == "u01")
        #expect(card.language == .javascript)
        #expect(card.payload.title == "Strings and numbers")
        #expect(card.payload.body.hasPrefix("Text in quotes"))
        #expect(card.payload.code == [#""2" + 2  // "22""#])
        #expect(card.payload.glossaryTerm == "string")
        #expect(card.payload.highlightLine == nil)
    }

    @Test func optionalFieldsMayBeMissing() throws {
        let json = #"{ "id": "tc_u01_0002", "type": "teachCard", "unitId": "u01", "payload": { "title": "Order", "body": "Code runs top to bottom." } }"#
        let card = try decode(TeachCard.self, json)
        #expect(card.concepts.isEmpty)
        #expect(card.language == nil)
        #expect(card.basedOn.isEmpty)
        #expect(card.payload.code == nil)
        #expect(card.payload.glossaryTerm == nil)
    }

    @Test func emptyCodeAndBlankTermBecomeNil() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: #"{ "title": "T", "body": "B.", "code": [], "glossaryTerm": "  " }"#))
        #expect(card.payload.code == nil)
        #expect(card.payload.glossaryTerm == nil)
    }

    @Test func decodesAHighlightedLine() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: #"{ "title": "T", "body": "B.", "code": ["a", "b"], "highlightLine": 1 }"#))
        #expect(card.payload.highlightLine == 1)
    }

    @Test(arguments: [
        #"{ "title": "", "body": "B." }"#,
        #"{ "title": "T", "body": " " }"#,
        #"{ "body": "B." }"#,
        #"{ "title": "T", "body": "B.", "code": ["1", "2", "3", "4", "5", "6", "7"] }"#,
        #"{ "title": "T", "body": "B.", "code": ["a"], "highlightLine": 1 }"#,
        #"{ "title": "T", "body": "B.", "highlightLine": 0 }"#,
    ])
    func rejectsInvalidPayloads(payload: String) {
        #expect(throws: DecodingError.self) { try decode(TeachCard.self, teachCardJSON(payload: payload)) }
    }

    @Test func sixCodeLinesIsTheMaximum() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: #"{ "title": "T", "body": "B.", "code": ["1", "2", "3", "4", "5", "6"] }"#))
        #expect(card.payload.code?.count == TeachCard.maxCodeLines)
    }

    @Test func rejectsAnotherType() {
        let json = #"{ "id": "po_u01_0001", "type": "predictOutput", "unitId": "u01", "payload": { "title": "T", "body": "B." } }"#
        #expect(throws: DecodingError.self) { try decode(TeachCard.self, json) }
    }

    @Test func roundTrips() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: docPayload))
        let again = try decode(TeachCard.self, String(decoding: JSONEncoder().encode(card), as: UTF8.self))
        #expect(again == card)
    }

    @Test func contentItemSplitsTeachCardsFromExercises() throws {
        guard case .teachCard = try decode(ContentItem.self, teachCardJSON(payload: docPayload)) else {
            Issue.record("Expected a teach card")
            return
        }
        let exercise = """
        { "id": "po_u01_0009", "type": "predictOutput", "unitId": "u01", "concepts": [], "difficulty": 1, "language": "javascript",
          "explanation": "E.", "payload": { "code": ["1"], "options": ["1", "2"], "answerIndex": 0 } }
        """
        guard case .exercise = try decode(ContentItem.self, exercise) else {
            Issue.record("Expected an exercise")
            return
        }
    }
}

struct TeachPageTitleTests {
    @Test func everyPageShowsItsOwnTitle() throws {
        let payload = #"{ "title": "First", "body": "B.", "steps": [{ "title": "Second", "text": "One." }, { "title": "Third", "text": "Two." }] }"#
        let card = try decode(TeachCard.self, teachCardJSON(payload: payload)).payload
        #expect((0...2).map(card.title(at:)) == ["First", "Second", "Third"])
    }

    @Test func aStepWithoutATitleKeepsTheCards() throws {
        let payload = #"{ "title": "First", "body": "B.", "steps": [{ "text": "One." }] }"#
        let card = try decode(TeachCard.self, teachCardJSON(payload: payload)).payload
        #expect(card.title(at: 1) == "First")
    }

    @Test func aBlankStepTitleIsRejected() {
        let payload = #"{ "title": "First", "body": "B.", "steps": [{ "title": " ", "text": "One." }] }"#
        #expect(throws: DecodingError.self) { try decode(TeachCard.self, teachCardJSON(payload: payload)) }
    }
}

struct TeachStepTests {
    private let payload = #"""
    { "title": "T", "body": "B.", "code": ["a"], "steps": [
      { "text": "One." },
      { "text": "Two.", "table": { "name": "users", "columns": ["id", "name"], "rows": [["1", "Ana"]] }, "highlight": [0] },
      { "text": "Three." },
      { "text": "Four.", "flow": { "items": ["Browser", "Server"], "active": 1 } }
    ] }
    """#

    @Test func aStepWithoutAPictureKeepsTheOneBefore() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: payload)).payload
        let table = DataTable(name: "users", columns: ["id", "name"], rows: [["1", "Ana"]])
        #expect(card.visual(at: 0) == .code(["a"], highlighted: []))
        #expect(card.visual(at: 1) == .code(["a"], highlighted: []))
        #expect(card.visual(at: 2) == .table(table, highlighted: [0]))
        #expect(card.visual(at: 3) == .table(table, highlighted: [0]))
        #expect(card.visual(at: 4) == .flow(TeachStep.Flow(items: ["Browser", "Server"], active: 1)))
    }

    @Test func stepsRoundTrip() throws {
        let card = try decode(TeachCard.self, teachCardJSON(payload: payload))
        #expect(try decode(TeachCard.self, String(decoding: JSONEncoder().encode(card), as: UTF8.self)) == card)
    }

    @Test(arguments: [
        #"{ "text": " " }"#,
        #"{ "text": "A.", "code": ["a"], "flow": { "items": ["a", "b"] } }"#,
        #"{ "text": "A.", "code": ["a"], "highlight": [1] }"#,
        #"{ "text": "A.", "flow": { "items": ["a", "b"], "active": 2 } }"#,
        #"{ "text": "A.", "table": { "columns": ["a", "b"], "rows": [["1"]] } }"#,
    ])
    func rejectsBrokenSteps(step: String) {
        let json = teachCardJSON(payload: #"{ "title": "T", "body": "B.", "steps": ["# + step + "] }")
        #expect(throws: DecodingError.self) { try decode(TeachCard.self, json) }
    }
}

struct TeachCardPackTests {
    private func packJSON() -> String {
        """
        {
          "formatVersion": 1, "unitId": "u01", "version": 1, "tracks": [], "units": [],
          "lessons": [{
            "id": "u01-l01", "unitId": "u01", "title": "T", "step": "learnByHand", "estimatedMinutes": 3,
            "exercises": [
              { "kind": "teachCard", "id": "tc_u01_0001" },
              { "kind": "static", "id": "po_u01_0001" },
              { "kind": "teachCard", "id": "tc_u01_9999" },
              { "kind": "pool", "pool": "spotTheBug", "concept": "x", "difficulty": 1 }
            ]
          }],
          "exercises": [
            \(teachCardJSON(payload: docPayload)),
            { "id": "po_u01_0001", "type": "predictOutput", "unitId": "u01", "concepts": [], "difficulty": 1, "language": "javascript",
              "explanation": "E.", "payload": { "code": ["1"], "options": ["1", "2"], "answerIndex": 0 } },
            \(teachCardJSON(id: "tc_u01_bad", payload: #"{ "title": "", "body": "B." }"#))
          ]
        }
        """
    }

    @Test func packLoadsTeachCardsAndPlaysThemInLessonOrder() throws {
        let pack = try decode(ContentPack.self, packJSON())
        #expect(pack.teachCards.map(\.id) == ["tc_u01_0001"])
        #expect(pack.exercises.map(\.id) == ["po_u01_0001"])
        #expect(pack.skipped.count == 1)

        let fixture = try PackFixture()
        let folder = try fixture.folder("bundled", packs: [("u01", 1, packJSON())])
        let library = ContentStore(folders: [folder]).load()
        #expect(library.teachCards.keys.sorted() == ["tc_u01_0001"])
        let lesson = try #require(library.lessons["u01-l01"])
        // The missing teach card and the pool ref are skipped.
        #expect(library.playableItems(in: lesson).map(\.id) == ["tc_u01_0001", "po_u01_0001"])
        #expect(library.playableExercises(in: lesson).map(\.id) == ["po_u01_0001"])
    }

    @Test func retiredTeachCardsAreDropped() throws {
        let fixture = try PackFixture()
        let folder = try fixture.folder("bundled", packs: [("u01", 1, packJSON())], retired: ["tc_u01_0001"])
        let library = ContentStore(folders: [folder]).load()
        #expect(library.teachCards.isEmpty)
        let lesson = try #require(library.lessons["u01-l01"])
        #expect(library.playableItems(in: lesson).map(\.id) == ["po_u01_0001"])
    }
}

@MainActor
struct LessonSessionTeachCardTests {
    private let card = TeachCardPreviewData.withCode
    private let other = TeachCardPreviewData.textOnly

    private func item(_ n: Int) -> PredictOutput {
        PredictOutput(
            id: "po_tc_\(n)", unitId: "u01", concepts: [], difficulty: 1, language: .javascript,
            explanation: "Because.",
            payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
        )
    }

    private func session(
        _ items: [LessonItem], mode: LessonSession.Mode = .lesson, hearts: Int? = 1, requeuesWrongAnswers: Bool = false
    ) -> LessonSession {
        let lesson = Lesson(id: "u01-l01", unitId: "u01", title: "T", step: .learnByHand, estimatedMinutes: 3, exercises: [])
        return LessonSession(lesson: lesson, items: items, mode: mode, hearts: hearts, requeuesWrongAnswers: requeuesWrongAnswers)
    }

    private func answer(_ session: LessonSession, correct: Bool) {
        guard case .predictOutput(let item) = session.currentStep?.exercise else {
            Issue.record("No predict output step on screen")
            return
        }
        session.record(grade(item, answerIndex: correct ? 0 : 1))
    }

    @Test func teachCardsCountAsStepsButAreNeverGraded() {
        let session = session([.teachCard(card), .exercise(.predictOutput(item(1)))])
        #expect(session.steps.count == 2)
        #expect(session.currentStep?.teachCard == card)
        #expect(session.reviewableTeachCard == nil)

        session.continuePastTeachCard()
        #expect(session.phase == .answering)
        #expect(session.completedSteps == 1)
        #expect(session.stepNumber == 2)
        #expect(session.answers.isEmpty)
        #expect(session.exerciseXP.isEmpty)
        #expect(session.hearts == 1)
    }

    @Test func theQuestionNumberSkipsTeachCards() {
        let session = session([.teachCard(card), .exercise(.predictOutput(item(1))), .exercise(.predictOutput(item(2)))])
        #expect(session.questionNumber == 1)
        #expect(session.questionCount == 2)
        session.continuePastTeachCard()
        #expect(session.questionNumber == 1)
        answer(session, correct: true)
        session.advance()
        #expect(session.questionNumber == 2)
    }

    @Test func advanceAndRecordIgnoreTeachCards() {
        let session = session([.teachCard(card), .exercise(.predictOutput(item(1)))])
        session.advance()
        session.record(grade(item(1), answerIndex: 1))
        #expect(session.currentStep?.teachCard == card)
        #expect(session.answers.isEmpty)
        #expect(session.hearts == 1)
    }

    @Test func continueIsIgnoredOnAnExercise() {
        let session = session([.exercise(.predictOutput(item(1))), .teachCard(card)])
        session.continuePastTeachCard()
        #expect(session.currentStep?.exercise?.id == "po_tc_1")
    }

    @Test func aLessonEndingOnATeachCardFinishes() {
        let session = session([.exercise(.predictOutput(item(1))), .teachCard(card)])
        answer(session, correct: true)
        session.advance()
        session.continuePastTeachCard()
        #expect(session.phase == .finished)
        #expect(session.progress == 1)
        #expect(session.lessonXP.exercises == 10)
    }

    @Test func bannerReopensTheMostRecentTeachCard() {
        let session = session([
            .teachCard(card),
            .exercise(.predictOutput(item(1))),
            .exercise(.predictOutput(item(2))),
            .teachCard(other),
            .exercise(.predictOutput(item(3))),
        ], hearts: nil)
        session.continuePastTeachCard()
        answer(session, correct: true)
        #expect(session.reviewableTeachCard == card)
        session.advance()
        answer(session, correct: false)
        #expect(session.reviewableTeachCard == card)
        session.advance()
        #expect(session.reviewableTeachCard == nil, "Not offered while a teach card is on screen")
        session.continuePastTeachCard()
        answer(session, correct: true)
        #expect(session.reviewableTeachCard == other)
    }

    @Test func retryReopensTheTeachCardBeforeItsOriginalPosition() {
        let session = session([
            .teachCard(card),
            .exercise(.predictOutput(item(1))),
            .teachCard(other),
            .exercise(.predictOutput(item(2))),
        ], hearts: nil, requeuesWrongAnswers: true)
        session.continuePastTeachCard()
        answer(session, correct: false)
        session.advance()
        session.continuePastTeachCard()
        answer(session, correct: true)
        #expect(session.reviewableTeachCard == other)
        session.advance()
        #expect(session.currentStep?.attempt == 1)
        answer(session, correct: true)
        #expect(session.reviewableTeachCard == card, "The retry of exercise 1 reopens the card that came before it")
    }

    @Test func onlyTeachCardsIsAValidLesson() {
        let session = session([.teachCard(card)], hearts: 0)
        #expect(!session.isEmpty)
        session.continuePastTeachCard()
        #expect(session.phase == .finished)
        #expect(session.answers.isEmpty)
    }
}

struct TeachCardTextTests {
    @Test func underlinesTheFirstMatchOfTheGlossaryTerm() throws {
        let text = TeachCardText.body("A String is text. A string joins.", glossaryTerm: "string")
        let underlined = text.runs.filter { $0.underlineStyle != nil }
        #expect(underlined.count == 1)
        let run = try #require(underlined.first)
        #expect(String(text[run.range].characters) == "String")
    }

    @Test func leavesTheBodyAloneWithoutAMatch() {
        let text = TeachCardText.body("Code runs in order.", glossaryTerm: "variable")
        #expect(text.runs.allSatisfy { $0.underlineStyle == nil })
        #expect(String(text.characters) == "Code runs in order.")
        #expect(TeachCardText.body("Code.", glossaryTerm: nil).runs.allSatisfy { $0.underlineStyle == nil })
    }
}
