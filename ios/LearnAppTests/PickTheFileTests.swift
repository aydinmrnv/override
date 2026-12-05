import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

/// Pick the File decoding, tree, and grading (docs/05-exercise-types.md, docs/12-data-models.md).
private let pickTheFileJSON = """
{
  "id": "ptf_u02_9999", "type": "pickTheFile", "unitId": "u02", "concepts": ["project-structure"],
  "difficulty": 1, "basedOn": [], "explanation": "The button has its own file.",
  "payload": {
    "goal": "Change the color of the Sign up button.",
    "rootName": "my-app",
    "files": [
      "package.json",
      ".env",
      "src/App.jsx",
      "src/components/Header.jsx",
      "src/components/SignupButton.jsx",
      "src/lib/api.js",
      "supabase/migrations/001_users.sql"
    ],
    "answerFiles": [4]
  }
}
"""

private func decodeExercise(_ json: String) throws -> Exercise {
    try ContentLibrary.decoder().decode(Exercise.self, from: Data(json.utf8))
}

private func decodePayload(_ json: String) throws -> PickTheFilePayload {
    try JSONDecoder().decode(PickTheFilePayload.self, from: Data(json.utf8))
}

private func payloadJSON(files: String, answerFiles: String, rootName: String? = nil) -> String {
    let root = rootName.map { #""rootName": "\#($0)", "# } ?? ""
    return #"{ "goal": "Change it.", \#(root)"files": \#(files), "answerFiles": \#(answerFiles) }"#
}

private func pickTheFileItem(_ json: String = pickTheFileJSON) throws -> PickTheFile {
    guard case .pickTheFile(let item) = try decodeExercise(json) else {
        throw ContentError.unknownExerciseType(id: nil, type: "not pickTheFile")
    }
    return item
}

/// Two correct files: the profile page and the migration.
private let twoFilesJSON = pickTheFileJSON
    .replacingOccurrences(of: "ptf_u02_9999", with: "ptf_u02_9998")
    .replacingOccurrences(of: #""answerFiles": [4]"#, with: #""answerFiles": [6, 4]"#)

struct PickTheFileDecodingTests {
    @Test func decodesWithoutLanguage() throws {
        let item = try pickTheFileItem()
        #expect(item.type == .pickTheFile)
        #expect(item.language == nil)
        #expect(item.payload.rootLabel == "my-app")
        #expect(item.payload.files.count == 7)
        #expect(item.payload.answerFiles == [4])
        #expect(!item.payload.allowsMultipleSelection)
    }

    @Test func roundTripsThroughEncoding() throws {
        let item = try pickTheFileItem()
        let data = try JSONEncoder().encode(Exercise.pickTheFile(item))
        #expect(try ContentLibrary.decoder().decode(Exercise.self, from: data) == .pickTheFile(item))
    }

    @Test func missingRootNameUsesTheDefault() throws {
        let payload = try decodePayload(payloadJSON(files: #"["a.js", "b.js", "c.js"]"#, answerFiles: "[0]"))
        #expect(payload.rootName == nil)
        #expect(payload.rootLabel == "project")
    }

    @Test func multipleCorrectFilesTurnOnMultiSelect() throws {
        let item = try pickTheFileItem(twoFilesJSON)
        #expect(item.payload.allowsMultipleSelection)
    }

    @Test(arguments: [
        // Too few wrong files.
        (#"["a.js", "b.js", "c.js"]"#, "[0, 1]"),
        // No answer, too many answers, repeated answer, answer out of range.
        (#"["a.js", "b.js", "c.js"]"#, "[]"),
        (#"["a.js", "b.js", "c.js", "d.js", "e.js", "f.js"]"#, "[0, 1, 2, 3]"),
        (#"["a.js", "b.js", "c.js", "d.js"]"#, "[1, 1]"),
        (#"["a.js", "b.js", "c.js"]"#, "[3]"),
        (#"["a.js", "b.js", "c.js"]"#, "[-1]"),
        // Bad paths: leading slash, "..", empty segment, repeated path, too deep, long segment.
        (#"["/a.js", "b.js", "c.js"]"#, "[1]"),
        (#"["../a.js", "b.js", "c.js"]"#, "[1]"),
        (#"["src//a.js", "b.js", "c.js"]"#, "[1]"),
        (#"["a.js", "a.js", "c.js"]"#, "[2]"),
        (#"["a/b/c/d/e/f.js", "b.js", "c.js"]"#, "[1]"),
        (#"["thisFileNameIsMuchTooLongForAPhoneRow.js", "b.js", "c.js"]"#, "[1]"),
        // A file used as a folder.
        (#"["src", "src/a.js", "c.js"]"#, "[2]"),
        // More than 15 files.
        ("[" + (0..<16).map { #""f\#($0).js""# }.joined(separator: ", ") + "]", "[0]"),
    ])
    func invalidPayloadFailsToDecode(files: String, answerFiles: String) {
        #expect(throws: DecodingError.self) { try decodePayload(payloadJSON(files: files, answerFiles: answerFiles)) }
    }

    @Test func rootNameWithASlashFailsToDecode() {
        #expect(throws: DecodingError.self) {
            try decodePayload(payloadJSON(files: #"["a.js", "b.js", "c.js"]"#, answerFiles: "[0]", rootName: "my/app"))
        }
    }

    @Test func fourFoldersDeepIsAllowed() throws {
        let payload = try decodePayload(payloadJSON(files: #"["a/b/c/d/e.js", "b.js", "c.js"]"#, answerFiles: "[0]"))
        #expect(payload.treeRows.last(where: { $0.kind == .file(index: 0) })?.depth == 5)
    }

    @Test func badItemIsSkippedByTheLibrary() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let exercises = root.appending(path: "exercises/static")
        try FileManager.default.createDirectory(at: exercises, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(pickTheFileJSON.utf8).write(to: exercises.appending(path: "ptf_u02_9999.json"))
        let outOfRange = pickTheFileJSON
            .replacingOccurrences(of: "ptf_u02_9999", with: "ptf_u02_9997")
            .replacingOccurrences(of: #""answerFiles": [4]"#, with: #""answerFiles": [9]"#)
        try Data(outOfRange.utf8).write(to: exercises.appending(path: "ptf_u02_9997.json"))

        let library = ContentLibrary.load(from: root)
        #expect(library.exercises.keys.sorted() == ["ptf_u02_9999"])
    }
}

struct ProjectTreeTests {
    @Test func buildsFoldersFromThePaths() throws {
        let rows = try pickTheFileItem().payload.treeRows
        #expect(rows.map(\.name) == [
            "my-app", "package.json", ".env", "src", "App.jsx", "components", "Header.jsx", "SignupButton.jsx",
            "lib", "api.js", "supabase", "migrations", "001_users.sql",
        ])
        #expect(rows.map(\.depth) == [0, 1, 1, 1, 2, 2, 3, 3, 2, 3, 1, 2, 3])
        let button = try #require(rows.first { $0.kind == .file(index: 4) })
        #expect(button.folders == ["src", "components"])
        #expect(rows.first { $0.name == "components" }?.folders == ["src"])
        #expect(Set(rows.map(\.id)).count == rows.count)
    }

    @Test func folderThatComesBackIsShownAgain() throws {
        let payload = try decodePayload(payloadJSON(files: #"["src/a.js", "lib/b.js", "src/c.js"]"#, answerFiles: "[0]"))
        #expect(payload.treeRows.map(\.name) == ["project", "src", "a.js", "lib", "b.js", "src", "c.js"])
    }
}

struct PickTheFileGradingTests {
    @Test func singleCorrectFileIsCorrect() throws {
        let item = try pickTheFileItem()
        let result = grade(item, selectedFiles: [4])
        #expect(result.isCorrect)
        #expect(result.exerciseId == "ptf_u02_9999")
        #expect(result.explanation == "The button has its own file.")
        #expect(result.correctAnswer == .files(["src/components/SignupButton.jsx"]))
        #expect(wrongPicks(item, selectedFiles: [4]).isEmpty)
    }

    @Test func multipleCorrectFilesNeedAllOfThem() throws {
        let item = try pickTheFileItem(twoFilesJSON)
        #expect(grade(item, selectedFiles: [4, 6]).isCorrect)
        // Reveal lists the files in tree order, not answer order.
        #expect(grade(item, selectedFiles: [4, 6]).correctAnswer
            == .files(["src/components/SignupButton.jsx", "supabase/migrations/001_users.sql"]))
        #expect(!grade(item, selectedFiles: [4]).isCorrect)
        #expect(!grade(item, selectedFiles: [6]).isCorrect)
        #expect(!grade(item, selectedFiles: [4, 6, 0]).isCorrect)
        #expect(!grade(item, selectedFiles: [4, 5]).isCorrect)
        #expect(wrongPicks(item, selectedFiles: [4, 5]) == [5])
    }

    @Test func wrongFileIsWrong() throws {
        let item = try pickTheFileItem()
        let result = grade(item, selectedFiles: [3])
        #expect(!result.isCorrect)
        #expect(result.correctAnswer == .files(["src/components/SignupButton.jsx"]))
        #expect(wrongPicks(item, selectedFiles: [3]) == [3])
    }

    @Test func nothingSelectedIsWrong() throws {
        let item = try pickTheFileItem()
        #expect(!grade(item, selectedFiles: []).isCorrect)
        #expect(wrongPicks(item, selectedFiles: []).isEmpty)
    }

    @Test func unknownFileIndexIsWrong() throws {
        let item = try pickTheFileItem()
        #expect(!grade(item, selectedFiles: [4, 42]).isCorrect)
        #expect(!grade(item, selectedFiles: [-1]).isCorrect)
    }

    @Test func xpFollowsTheStaticRules() {
        #expect(XPRules.exercise(.pickTheFile, isCorrect: true) == XPRules.staticCorrect)
        #expect(XPRules.exercise(.pickTheFile, isCorrect: false) == 0)
    }
}

struct PickTheFileSampleContentTests {
    @Test func bundledPackDecodesTheSampleItems() throws {
        let library = ContentLibrary.bundled()
        let single = try #require(library.exercises["ptf_u01_0001"])
        let double = try #require(library.exercises["ptf_u01_0002"])
        guard case .pickTheFile(let one) = single, case .pickTheFile(let two) = double else {
            Issue.record("sample items are not Pick the File")
            return
        }
        #expect(one.language == nil && two.language == nil)
        #expect(!one.payload.allowsMultipleSelection)
        #expect(two.payload.allowsMultipleSelection)
        #expect(grade(one, selectedFiles: Set(one.payload.answerFiles)).isCorrect)
        #expect(grade(two, selectedFiles: Set(two.payload.answerFiles)).isCorrect)
    }
}
