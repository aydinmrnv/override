import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

/// Sort It decoding and grading (docs/05-exercise-types.md, docs/12-data-models.md, Sort It).
private let sortItJSON = """
{
  "id": "srt_u02_9999", "type": "sortIt", "unitId": "u02", "concepts": ["frontend"],
  "difficulty": 1, "basedOn": [], "explanation": "Each part has one job.",
  "payload": {
    "prompt": "Where does each piece live?",
    "groups": ["Frontend", "Backend", "Database"],
    "items": [
      { "text": "Sign up button", "group": 0 },
      { "text": "Password check", "group": 1 },
      { "text": "Saved orders", "group": 2 },
      { "text": "Error message under the email field", "group": 0 },
      { "text": "Sending the welcome email", "group": 1 }
    ]
  }
}
"""

private func decodeSortIt(_ json: String) throws -> Exercise {
    try ContentLibrary.decoder().decode(Exercise.self, from: Data(json.utf8))
}

private func payloadJSON(groups: String, items: String) -> String {
    #"{ "prompt": "Sort them.", "groups": \#(groups), "items": \#(items) }"#
}

private func decodePayload(_ json: String) throws -> SortItPayload {
    try JSONDecoder().decode(SortItPayload.self, from: Data(json.utf8))
}

private func sortItItem() throws -> SortIt {
    guard case .sortIt(let item) = try decodeSortIt(sortItJSON) else {
        throw ContentError.unknownExerciseType(id: nil, type: "not sortIt")
    }
    return item
}

/// The correct group of every item, keyed by item index.
private func answer(_ item: SortIt) -> [Int: Int] {
    Dictionary(uniqueKeysWithValues: item.payload.items.enumerated().map { ($0.offset, $0.element.group) })
}

struct SortItDecodingTests {
    @Test func decodesWithoutLanguage() throws {
        let item = try sortItItem()
        #expect(item.type == .sortIt)
        #expect(item.language == nil)
        #expect(item.payload.groups == ["Frontend", "Backend", "Database"])
        #expect(item.payload.items.count == 5)
        #expect(item.payload.items[1] == SortItPayload.Item(text: "Password check", group: 1))
    }

    @Test func roundTripsThroughEncoding() throws {
        let exercise = try decodeSortIt(sortItJSON)
        let data = try JSONEncoder().encode(exercise)
        #expect(!String(decoding: data, as: UTF8.self).contains("\"language\""))
        #expect(try ContentLibrary.decoder().decode(Exercise.self, from: data) == exercise)
    }

    @Test func validPayloadDecodes() throws {
        let json = payloadJSON(
            groups: #"["A", "B"]"#,
            items: #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }, { "text": "4", "group": 1 }]"#
        )
        #expect(try decodePayload(json).items.count == 4)
    }

    @Test(arguments: [
        // Unknown group: index 2 with only 2 groups.
        (#"["A", "B"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 2 }, { "text": "4", "group": 1 }]"#),
        // Negative group index.
        (#"["A", "B"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": -1 }, { "text": "4", "group": 1 }]"#),
        // Empty group: nothing belongs in C.
        (#"["A", "B", "C"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }, { "text": "4", "group": 1 }]"#),
        // Only 1 group.
        (#"["A"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 0 }, { "text": "3", "group": 0 }, { "text": "4", "group": 0 }]"#),
        // 5 groups.
        (#"["A", "B", "C", "D", "E"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 2 }, { "text": "4", "group": 3 }, { "text": "5", "group": 4 }]"#),
        // Duplicate group label.
        (#"["A", "A"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }, { "text": "4", "group": 1 }]"#),
        // Blank group label.
        (#"["A", " "]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }, { "text": "4", "group": 1 }]"#),
        // Only 3 items.
        (#"["A", "B"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }]"#),
        // Duplicate item text.
        (#"["A", "B"]"#, #"[{ "text": "1", "group": 0 }, { "text": "2", "group": 1 }, { "text": "1", "group": 0 }, { "text": "4", "group": 1 }]"#),
        // Item text over 40 characters.
        (#"["A", "B"]"#, #"[{ "text": "This item text is far too long to fit on a chip", "group": 0 }, { "text": "2", "group": 1 }, { "text": "3", "group": 0 }, { "text": "4", "group": 1 }]"#),
    ])
    func invalidPayloadFailsToDecode(groups: String, items: String) {
        #expect(throws: DecodingError.self) { try decodePayload(payloadJSON(groups: groups, items: items)) }
    }

    @Test func badItemIsSkippedByTheLibrary() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let exercises = root.appending(path: "exercises/static")
        try FileManager.default.createDirectory(at: exercises, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(sortItJSON.utf8).write(to: exercises.appending(path: "srt_u02_9999.json"))
        let unknownGroup = sortItJSON
            .replacingOccurrences(of: "srt_u02_9999", with: "srt_u02_9998")
            .replacingOccurrences(of: #""Saved orders", "group": 2"#, with: #""Saved orders", "group": 7"#)
        try Data(unknownGroup.utf8).write(to: exercises.appending(path: "srt_u02_9998.json"))

        let library = ContentLibrary.load(from: root)
        #expect(library.exercises.keys.sorted() == ["srt_u02_9999"])
    }
}

struct SortItGradingTests {
    @Test func allCorrectIsCorrect() throws {
        let item = try sortItItem()
        let result = grade(item, placements: answer(item))
        #expect(result.isCorrect)
        #expect(result.exerciseId == "srt_u02_9999")
        #expect(result.explanation == "Each part has one job.")
        #expect(result.correctAnswer == .groups(["Frontend", "Backend", "Database", "Frontend", "Backend"]))
        #expect(misplacedItems(item, placements: answer(item)).isEmpty)
    }

    @Test func oneWrongItemIsWrong() throws {
        let item = try sortItItem()
        var placements = answer(item)
        placements[1] = 0 // Password check in Frontend.
        let result = grade(item, placements: placements)
        #expect(!result.isCorrect)
        #expect(misplacedItems(item, placements: placements) == [1])
        // The reveal still lists every item's correct group.
        #expect(result.correctAnswer == .groups(["Frontend", "Backend", "Database", "Frontend", "Backend"]))
    }

    @Test func emptyGroupIsWrong() throws {
        // Everything in Frontend leaves Backend and Database empty.
        let item = try sortItItem()
        let placements = Dictionary(uniqueKeysWithValues: item.payload.items.indices.map { ($0, 0) })
        #expect(!grade(item, placements: placements).isCorrect)
        #expect(misplacedItems(item, placements: placements) == [1, 2, 4])
    }

    @Test func unknownGroupIsWrong() throws {
        let item = try sortItItem()
        var placements = answer(item)
        placements[2] = 9
        #expect(!grade(item, placements: placements).isCorrect)
        placements[2] = -1
        #expect(!grade(item, placements: placements).isCorrect)
        #expect(misplacedItems(item, placements: placements) == [2])
    }

    @Test func unplacedItemIsWrong() throws {
        let item = try sortItItem()
        var placements = answer(item)
        placements[0] = nil
        #expect(!grade(item, placements: placements).isCorrect)
        #expect(!grade(item, placements: [:]).isCorrect)
        #expect(misplacedItems(item, placements: [:]) == Set(item.payload.items.indices))
    }

    @Test func unknownItemIndexIsIgnored() throws {
        let item = try sortItItem()
        var placements = answer(item)
        placements[42] = 0
        #expect(grade(item, placements: placements).isCorrect)
    }

    @Test func xpFollowsTheStaticRules() {
        #expect(XPRules.exercise(.sortIt, isCorrect: true) == XPRules.staticCorrect)
        #expect(XPRules.exercise(.sortIt, isCorrect: false) == 0)
    }
}

struct SortItSampleContentTests {
    @Test func sampleLessonPlaysSortItItems() throws {
        let library = ContentLibrary.bundled()
        let lesson = try #require(library.lessons["u01-l02"])
        let exercises = library.playableExercises(in: lesson)
        #expect(exercises.count == lesson.exercises.count)
        #expect(exercises.filter { $0.type == .sortIt }.count == 2)
        #expect(exercises.allSatisfy { $0.item.language == nil })
    }
}
