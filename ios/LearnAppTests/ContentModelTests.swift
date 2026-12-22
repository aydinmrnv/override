import Foundation
import Models
import Testing
@testable import LearnApp

/// The repo's `content/` folder, read straight from the source tree (tests run in the Simulator,
/// which can read the Mac's file system).
private let repoContent = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()   // LearnAppTests
    .deletingLastPathComponent()   // ios
    .deletingLastPathComponent()   // repo root
    .appending(path: "content")

private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
    try ContentLibrary.decoder().decode(T.self, from: Data(json.utf8))
}

/// Folders under content/ that only the pipeline reads: authored live definitions (the app gets
/// them from the generated live-content.json), unreviewed drafts and generation specs.
private let pipelineOnlyFolders: Set<String> = ["live", "drafts", "generation"]

/// Lesson tags and plan templates. Not lesson content: it has no id, and the app reads a bundled copy.
private let plansFile = "plans.json"

private func allJSONFiles(in folder: URL) -> [URL] {
    let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)
    return (enumerator?.compactMap { $0 as? URL } ?? [])
        .filter { $0.pathExtension == "json" }
        .filter { file in
            let relative = file.path.replacingOccurrences(of: folder.path + "/", with: "")
            let top = relative.split(separator: "/").first.map(String.init) ?? ""
            return !pipelineOnlyFolders.contains(top) && relative != plansFile
        }
        .sorted { $0.path < $1.path }
}

struct ContentFolderTests {
    @Test func contentFolderIsReachable() {
        #expect(FileManager.default.fileExists(atPath: repoContent.path), "content/ not found at \(repoContent.path)")
    }

    /// Acceptance: every JSON file in content/ decodes.
    @Test func everyJSONFileInContentDecodes() throws {
        let files = allJSONFiles(in: repoContent)
        #expect(!files.isEmpty)
        for file in files {
            let relative = file.path.replacingOccurrences(of: repoContent.path + "/", with: "")
            let folder = relative.split(separator: "/").first.map(String.init) ?? ""
            let data = try Data(contentsOf: file)
            do {
                switch folder {
                case ContentLibrary.Folder.units: _ = try ContentLibrary.decoder().decode(Unit.self, from: data)
                case ContentLibrary.Folder.lessons: _ = try ContentLibrary.decoder().decode(Lesson.self, from: data)
                case ContentLibrary.Folder.exercises: _ = try ContentLibrary.decoder().decode(ContentItem.self, from: data)
                default: Issue.record("\(relative): no decoder for content/\(folder) yet. Add one to ContentLibrary.")
                }
            } catch {
                Issue.record("\(relative) failed to decode: \(error)")
            }
        }
    }

    @Test func fileNamesMatchIds() throws {
        let library = ContentLibrary.load(from: repoContent)
        #expect(library.issues.isEmpty, "\(library.issues)")
        for file in allJSONFiles(in: repoContent) {
            let id = file.deletingPathExtension().lastPathComponent
            let known = library.units[id] != nil || library.lessons[id] != nil || library.exercises[id] != nil || library.teachCards[id] != nil
            #expect(known, "\(file.lastPathComponent) should contain id \"\(id)\"")
        }
    }

    /// `pnpm bundle-packs` copies content/plans.json into the app, and tags every lesson once.
    @Test func appBundlesTheSamePlans() throws {
        struct Plans: Decodable {
            struct Tags: Decodable { let levels: [String: Int] }
            let units: [String: Tags]
        }
        let source = try Data(contentsOf: repoContent.appending(path: plansFile))
        let url = try #require(Bundle.main.url(forResource: "plans", withExtension: "json"))
        let bundled = try Data(contentsOf: url)
        #expect(bundled == source, "Run `pnpm bundle-packs` in pipeline/")
        let library = ContentLibrary.load(from: repoContent)
        let plans = try JSONDecoder().decode(Plans.self, from: source)
        #expect(Set(plans.units.keys) == Set(library.units.keys))
        for (id, unit) in library.units {
            #expect(Set(plans.units[id]?.levels.keys.map { $0 } ?? []) == Set(unit.lessonIds), "\(id) tags")
        }
    }

    @Test func referencesResolve() {
        let library = ContentLibrary.load(from: repoContent)
        for lesson in library.lessons.values {
            #expect(library.units[lesson.unitId] != nil, "\(lesson.id) points at a missing unit")
            // Matches pipeline/src/pack.ts: a unit lists its lessons in lessonIds, checkpointLessonId, or bossLessonId.
            let unit = library.units[lesson.unitId]
            let listed = unit?.lessonIds.contains(lesson.id) == true
                || unit?.checkpointLessonId == lesson.id
                || unit?.bossLessonId == lesson.id
            #expect(listed, "\(lesson.id) is not listed in its unit")
            for ref in lesson.exercises {
                if case .staticExercise(let id, _) = ref {
                    #expect(library.exercises[id] != nil, "\(lesson.id) references missing exercise \(id)")
                }
            }
        }
        for exercise in library.exercises.values {
            if case .predictOutput(let item) = exercise {
                #expect(library.units[item.unitId] != nil, "\(item.id) points at a missing unit")
            }
            if case .tapTheLine(let item) = exercise {
                #expect(library.units[item.unitId] != nil, "\(item.id) points at a missing unit")
            }
        }
    }

    @Test func exerciseIdsFollowTheIdScheme() {
        // docs/18-lesson-plan.md: <prefix>_<unit>_<nnnn>
        let library = ContentLibrary.load(from: repoContent)
        let prefixes: [ExerciseType: String] = [
            .predictOutput: "po", .tapTheLine: "ttl", .multipleChoice: "mc", .tapThePart: "ttp",
            .pickBetterPrompt: "pbp", .buildThePrompt: "btp", .predictAISays: "pws", .spotHallucination: "sth",
            .fillBlank: "fb", .orderSteps: "ord", .systemDesign: "sd", .packContext: "ctx", .driveAgent: "drv", .runQuery: "rq",
        ]
        for card in library.teachCards.values {
            #expect(card.id.hasPrefix("tc_"), "\(card.id) prefix")
        }
        for exercise in library.exercises.values {
            let parts = exercise.id.split(separator: "_").map(String.init)
            #expect(parts.count == 3, "\(exercise.id)")
            #expect(parts.first == prefixes[exercise.type], "\(exercise.id) prefix")
            #expect(parts.last?.count == 4 && parts.last?.allSatisfy(\.isNumber) == true, "\(exercise.id) number")
        }
    }

    @Test func sampleLessonHasTheExpectedItems() throws {
        let library = ContentLibrary.load(from: repoContent)
        let lesson = try #require(library.lessons["s01-l01"])
        #expect(library.playableItems(in: lesson).count == lesson.exercises.count)
        let exercises = library.playableExercises(in: lesson)
        #expect(lesson.step == .directAI)
        #expect(exercises.contains { $0.type == .driveAgent })
        #expect(exercises.contains { $0.type == .systemDesign })
        #expect(exercises.allSatisfy { $0.item.language == .text })
    }

    /// docs/04-curriculum.md, "Lesson recipe": lessons are played, not read.
    @Test func lessonsAreMostlyHandsOn() {
        let library = ContentLibrary.load(from: repoContent)
        let handsOn: Set<ExerciseType> = [.systemDesign, .packContext, .driveAgent, .runQuery]
        for unit in library.units.values {
            for lesson in unit.lessonIds.compactMap({ library.lessons[$0] }) {
                let exercises = library.playableExercises(in: lesson)
                let played = exercises.filter { handsOn.contains($0.type) }.count
                #expect(played >= 2, "\(lesson.id) has only \(played) hands-on exercises")
                let questions = exercises.filter { $0.type == .multipleChoice }.count
                #expect(questions <= 2, "\(lesson.id) has \(questions) multiple choice questions")
            }
        }
    }

    /// Nothing is asked before it is taught (docs/04-curriculum.md, "Lesson recipe").
    @Test func lessonsTeachBeforeTheyAsk() {
        let library = ContentLibrary.load(from: repoContent)
        for unit in library.units.values {
            for lesson in unit.lessonIds.compactMap({ library.lessons[$0] }) {
                let steps = library.playableItems(in: lesson).first?.teachCard?.payload.steps.count ?? 0
                #expect(steps >= 3, "\(lesson.id) does not open with a worked example")
            }
        }
    }

    @Test func appBundlesTheSameContent() {
        let bundled = ContentLibrary.bundled()
        let repo = ContentLibrary.load(from: repoContent)
        #expect(bundled.issues.isEmpty, "\(bundled.issues)")
        #expect(Set(bundled.units.keys) == Set(repo.units.keys))
        #expect(Set(bundled.lessons.keys) == Set(repo.lessons.keys))
        #expect(bundled.exercises == repo.exercises)
    }
}

struct ExerciseDecodingTests {
    private let predictOutputJSON = """
    {
      "id": "po_u01_9999", "type": "predictOutput", "unitId": "u01", "concepts": ["types"],
      "difficulty": 1, "language": "javascript",
      "basedOn": [{ "label": "MDN", "url": "https://developer.mozilla.org/" }],
      "explanation": "One.", "altExplanation": "Two.",
      "verification": { "passed": true, "checks": ["runs"], "verifiedAt": "2026-12-01T10:00:00.123Z", "pipelineVersion": "1.0.0" },
      "payload": { "code": ["console.log(1);"], "options": ["1", "2", "Error"], "answerIndex": 0 }
    }
    """

    @Test func decodesTheFullEnvelope() throws {
        let exercise = try decode(Exercise.self, predictOutputJSON)
        guard case .predictOutput(let item) = exercise else {
            Issue.record("Expected predictOutput")
            return
        }
        #expect(item.id == "po_u01_9999")
        #expect(item.altExplanation == "Two.")
        #expect(item.verification?.passed == true)
        #expect(item.basedOn.first?.url.host() == "developer.mozilla.org")
        #expect(item.payload.options == ["1", "2", "Error"])
    }

    @Test func roundTripsThroughEncoding() throws {
        let exercise = try decode(Exercise.self, predictOutputJSON)
        let data = try JSONEncoder().encode(exercise)
        #expect(try ContentLibrary.decoder().decode(Exercise.self, from: data) == exercise)
    }

    @Test func unknownTypeIsAContentError() {
        let json = #"{ "id": "cc_u01_0001", "type": "confusedClient", "payload": {} }"#
        #expect(throws: ContentError.unknownExerciseType(id: "cc_u01_0001", type: "confusedClient")) {
            try decode(Exercise.self, json)
        }
    }

    @Test func knownButUnplayableTypeIsAContentError() {
        let json = #"{ "id": "stb_u01_0001", "type": "spotTheBug", "payload": {} }"#
        #expect(throws: ContentError.unsupportedExerciseType(id: "stb_u01_0001", type: .spotTheBug)) {
            try decode(Exercise.self, json)
        }
    }

    @Test func typedEnvelopeRejectsAnotherType() {
        let json = predictOutputJSON.replacingOccurrences(of: "\"predictOutput\"", with: "\"tapTheLine\"")
        #expect(throws: DecodingError.self) { try decode(PredictOutput.self, json) }
    }

    @Test(arguments: [-1, 3])
    func answerIndexOutsideTheOptionsFailsToDecode(answerIndex: Int) {
        let json = predictOutputJSON.replacingOccurrences(of: "\"answerIndex\": 0", with: "\"answerIndex\": \(answerIndex)")
        #expect(throws: DecodingError.self) { try decode(Exercise.self, json) }
    }

    @Test(arguments: ["[]", "[3]", "[0, 0]"])
    func invalidAnswerLinesFailToDecode(answerLines: String) {
        let json = """
        { "prompt": "Tap it.", "code": ["a", "b", "c"], "answerLines": \(answerLines) }
        """
        #expect(throws: DecodingError.self) { try decode(TapTheLinePayload.self, json) }
    }

    @Test func unknownLanguageStillDecodes() throws {
        let json = predictOutputJSON.replacingOccurrences(of: "\"javascript\"", with: "\"rust\"")
        let exercise = try decode(Exercise.self, json)
        #expect(exercise.item.language.rawValue == "rust")
        if case .predictOutput(let item) = exercise {
            #expect(item.language.codeLanguage == .plainText)
        }
    }

    @Test func libraryLoadSkipsBadFilesWithoutCrashing() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let exercises = root.appending(path: "exercises/static")
        try FileManager.default.createDirectory(at: exercises, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        try Data(predictOutputJSON.utf8).write(to: exercises.appending(path: "po_u01_9999.json"))
        try Data(#"{ "id": "x", "type": "confusedClient" }"#.utf8).write(to: exercises.appending(path: "x.json"))
        try Data("not json".utf8).write(to: exercises.appending(path: "broken.json"))

        let library = ContentLibrary.load(from: root)
        #expect(library.exercises.keys.sorted() == ["po_u01_9999"])
        #expect(library.issues.map(\.path).sorted() == ["broken.json", "x.json"])
    }
}

struct LessonDecodingTests {
    @Test func decodesEveryRefKind() throws {
        let json = """
        {
          "id": "u01-l05", "unitId": "u01", "title": "Trust me, it works", "step": "checkAI", "estimatedMinutes": 5,
          "exercises": [
            { "kind": "static", "id": "po_u01_0001" },
            { "kind": "static", "id": "stb_u01_0002", "explain": true },
            { "kind": "pool", "pool": "spotTheBug", "concept": "variables", "difficulty": 1 },
            { "kind": "teachCard", "id": "tc_u01_0003" },
            { "kind": "live", "type": "promptDuel", "goalId": "goal_counter_reset", "fallbackId": "pd_u01_0002_fb" },
            { "kind": "hologram", "id": "h1" }
          ]
        }
        """
        let lesson = try decode(Lesson.self, json)
        #expect(lesson.step == .checkAI)
        #expect(lesson.basedOn == nil)
        #expect(lesson.exercises == [
            .staticExercise(id: "po_u01_0001"),
            .staticExercise(id: "stb_u01_0002", explain: true),
            .pool(.init(pool: "spotTheBug", concept: "variables", difficulty: 1)),
            .teachCard(id: "tc_u01_0003"),
            .live(.init(type: "promptDuel", goalId: "goal_counter_reset", fallbackId: "pd_u01_0002_fb")),
            .unknown(kind: "hologram"),
        ])

        let roundTripped = try ContentLibrary.decoder().decode(Lesson.self, from: JSONEncoder().encode(lesson))
        #expect(roundTripped.exercises.prefix(5) == lesson.exercises.prefix(5))
    }

    @Test func playableExercisesSkipRefsThisBuildCannotPlay() throws {
        let root = repoContent
        var lessonJSON = try String(contentsOf: root.appending(path: "lessons/s01-l01.json"), encoding: .utf8)
        lessonJSON = lessonJSON.replacingOccurrences(
            of: #""exercises": ["#,
            with: #""exercises": [ { "kind": "teachCard", "id": "tc_s01_0001" }, { "kind": "static", "id": "missing_s01_0001" },"#
        )
        let lesson = try decode(Lesson.self, lessonJSON)
        let library = ContentLibrary.load(from: root)
        // The added teach card resolves; only the missing static ref is skipped.
        #expect(library.playableItems(in: lesson).count == lesson.exercises.count - 1)
    }
}
