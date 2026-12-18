import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

/// The bundled packs as committed in the repo (`ios/LearnApp/Resources/ContentPacks`).
private let repoPacks = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()   // LearnAppTests
    .deletingLastPathComponent()   // ios
    .appending(path: "LearnApp/Resources/ContentPacks")

// MARK: - Bundled pack

struct BundledPackTests {
    @Test func bundledManifestDecodes() throws {
        let url = try #require(Bundle.main.url(forResource: "content-manifest", withExtension: "json"))
        let manifest = try ContentLibrary.decoder().decode(ContentManifest.self, from: Data(contentsOf: url))
        #expect(manifest.formatVersion == supportedContentFormatVersion)
        #expect(!manifest.packs.isEmpty)
        #expect(manifest.packs.contains { $0.unitId == "u01" })
    }

    /// Acceptance: decoding tests for the bundled pack. Every item decodes, checksums match.
    @Test func everyBundledPackDecodesCleanly() throws {
        let root = try #require(Bundle.main.resourceURL)
        let manifest = try ContentLibrary.decoder().decode(
            ContentManifest.self, from: Data(contentsOf: root.appending(path: ContentStore.manifestFileName))
        )
        for entry in manifest.packs {
            let data = try Data(contentsOf: root.appending(path: entry.path))
            #expect(ContentStore.checksum(of: data) == entry.checksum, "\(entry.path) checksum")
            let pack = try ContentLibrary.decoder().decode(ContentPack.self, from: data)
            #expect(pack.skipped.isEmpty, "\(pack.skipped)")
            #expect(pack.unitId == entry.unitId)
            #expect(pack.version == entry.version)
            #expect(pack.exercises.count + pack.teachCards.count == entry.itemCount)
            #expect(pack.units.map(\.id) == [entry.unitId])
            #expect(pack.lessons.allSatisfy { $0.unitId == entry.unitId })
            #expect(pack.exercises.allSatisfy { $0.item.id.contains("_\(entry.unitId)_") })
        }
    }

    @Test func appBundlesTheCommittedPacks() throws {
        for name in [ContentStore.manifestFileName, "pack-u01.json"] {
            let committed = try Data(contentsOf: repoPacks.appending(path: name))
            let bundled = try Data(contentsOf: #require(Bundle.main.resourceURL).appending(path: name))
            #expect(committed == bundled, "\(name) in the app differs from the repo")
        }
    }

    @Test func bundledStoreLoadsWithoutIssues() {
        let library = ContentStore.bundled().load()
        #expect(library.issues.isEmpty, "\(library.issues)")
        #expect(library.packVersions["u01"] != nil)
        #expect(library.units["u01"] != nil)
    }

    /// Acceptance: a lesson plays fully offline. Everything comes from the app bundle (no network
    /// code exists in this path), every ref resolves, and every item grades.
    @Test func firstLessonPlaysFullyOffline() throws {
        let library = ContentLibrary.bundled()
        let unit = try #require(library.units["u01"])
        let lessonId = try #require(unit.lessonIds.first)
        let lesson = try #require(library.lessons[lessonId])
        let exercises = library.playableExercises(in: lesson)
        #expect(!exercises.isEmpty)
        #expect(library.playableItems(in: lesson).count == lesson.exercises.count)
        for exercise in exercises {
            switch exercise {
            case .predictOutput(let item):
                #expect(grade(item, answerIndex: item.payload.answerIndex).isCorrect)
            case .tapTheLine(let item):
                #expect(grade(item, selectedLines: Set(item.payload.answerLines)).isCorrect)
            default:
                #expect(storedAnswerGradesCorrect(exercise))
            }
        }
    }
}

// MARK: - ContentStore behavior

/// Writes pack folders to a temporary directory.
struct PackFixture {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "packs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    /// Writes a folder with one pack per element and returns the folder.
    @discardableResult
    func folder(
        _ name: String,
        packs: [(unitId: String, version: Int, json: String)],
        retired: [String] = [],
        corruptChecksum: Bool = false,
        manifestFormat: Int = 1
    ) throws -> URL {
        let folder = root.appending(path: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var entries: [ContentManifest.Entry] = []
        for pack in packs {
            let data = Data(pack.json.utf8)
            let path = "pack-\(pack.unitId).json"
            try data.write(to: folder.appending(path: path))
            entries.append(.init(
                unitId: pack.unitId, version: pack.version, path: path,
                checksum: corruptChecksum ? String(repeating: "0", count: 64) : ContentStore.checksum(of: data),
                itemCount: 1, publishedAt: "2026-12-03T00:00:00.000Z"
            ))
        }
        let manifest = ContentManifest(formatVersion: manifestFormat, packs: entries, retiredItemIds: retired)
        try JSONEncoder().encode(manifest).write(to: folder.appending(path: ContentStore.manifestFileName))
        return folder
    }
}

private func exerciseJSON(id: String, type: String = "predictOutput", explanation: String = "Joins as text.") -> String {
    """
    {
      "id": "\(id)", "type": "\(type)", "unitId": "u01", "concepts": ["types"], "difficulty": 1,
      "language": "javascript", "basedOn": [], "explanation": "\(explanation)",
      "payload": { "code": ["console.log(1 + 1);"], "options": ["2", "11"], "answerIndex": 0 }
    }
    """
}

private func packJSON(version: Int, format: Int = 1, unitId: String = "u01", exercises: [String]) -> String {
    let refs = exercises.compactMap { json -> String? in
        guard let id = json.split(separator: "\"").dropFirst(3).first else { return nil }
        return #"{ "kind": "static", "id": "\#(id)" }"#
    }
    return """
    {
      "formatVersion": \(format), "unitId": "\(unitId)", "version": \(version), "tracks": [],
      "units": [{ "id": "\(unitId)", "title": "Unit", "concepts": ["types"], "basedOn": [], "lessonIds": ["\(unitId)-l01"] }],
      "lessons": [{ "id": "\(unitId)-l01", "unitId": "\(unitId)", "title": "Lesson", "step": "learnByHand",
                    "estimatedMinutes": 5, "exercises": [\(refs.joined(separator: ","))] }],
      "exercises": [\(exercises.joined(separator: ","))]
    }
    """
}

struct ContentStoreTests {
    @Test func unknownExerciseTypeIsSkippedAndTheRestLoads() throws {
        let fixture = try PackFixture()
        let folder = try fixture.folder("bundled", packs: [(
            "u01", 1,
            packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001"), exerciseJSON(id: "xx_u01_0001", type: "holoDeck")])
        )])
        let library = ContentStore(folders: [folder]).load()
        #expect(library.exercises.keys.sorted() == ["po_u01_0001"])
        #expect(library.issues.count == 1)
        #expect(library.issues.first?.message.contains("holoDeck") == true)
        // The lesson still plays: the unknown ref is skipped.
        let lesson = try #require(library.lessons["u01-l01"])
        #expect(library.playableExercises(in: lesson).map(\.id) == ["po_u01_0001"])
    }

    @Test func knownButUnplayableTypeIsSkipped() throws {
        let fixture = try PackFixture()
        let folder = try fixture.folder("bundled", packs: [(
            "u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "stb_u01_0001", type: "spotTheBug")])
        )])
        let library = ContentStore(folders: [folder]).load()
        #expect(library.exercises.isEmpty)
        #expect(library.issues.count == 1)
        #expect(library.units["u01"] != nil)
    }

    @Test func newerDownloadedPackOverridesTheBundledOne() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "Old.")]))])
        let cache = try fixture.folder("cache", packs: [("u01", 2, packJSON(version: 2, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "New.")]))])
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.issues.isEmpty, "\(library.issues)")
        #expect(library.packVersions["u01"] == 2)
        #expect(library.exercises["po_u01_0001"]?.item.explanation == "New.")
    }

    @Test func olderCachedPackDoesNotReplaceANewerBundledOne() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 3, packJSON(version: 3, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "Bundled.")]))])
        let cache = try fixture.folder("cache", packs: [("u01", 2, packJSON(version: 2, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "Cached.")]))])
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 3)
        #expect(library.exercises["po_u01_0001"]?.item.explanation == "Bundled.")
    }

    @Test func corruptDownloadFallsBackToTheBundledPack() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "Bundled.")]))])
        let cache = try fixture.folder(
            "cache", packs: [("u01", 2, packJSON(version: 2, exercises: [exerciseJSON(id: "po_u01_0001", explanation: "Cached.")]))],
            corruptChecksum: true
        )
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 1)
        #expect(library.exercises["po_u01_0001"]?.item.explanation == "Bundled.")
        #expect(library.issues.count == 1)
        #expect(library.issues.first?.message == "Checksum mismatch")
    }

    @Test func packWithANewerFormatFallsBack() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let cache = try fixture.folder("cache", packs: [("u01", 2, packJSON(version: 2, format: 99, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 1)
        #expect(library.issues.count == 1)
    }

    @Test func manifestWithANewerFormatIsIgnored() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let cache = try fixture.folder(
            "cache", packs: [("u01", 2, packJSON(version: 2, exercises: [exerciseJSON(id: "po_u01_0001")]))], manifestFormat: 99
        )
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 1)
        #expect(library.issues.count == 1)
    }

    @Test func packThatDisagreesWithItsManifestIsRejected() throws {
        let fixture = try PackFixture()
        // Manifest says v2, file says v5.
        let folder = try fixture.folder("bundled", packs: [("u01", 2, packJSON(version: 5, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let library = ContentStore(folders: [folder]).load()
        #expect(library.units.isEmpty)
        #expect(library.issues.count == 1)
    }

    @Test func retiredItemsAreDropped() throws {
        let fixture = try PackFixture()
        let folder = try fixture.folder(
            "bundled",
            packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001"), exerciseJSON(id: "po_u01_0002")]))],
            retired: ["po_u01_0002"]
        )
        let library = ContentStore(folders: [folder]).load()
        #expect(library.exercises.keys.sorted() == ["po_u01_0001"])
        let lesson = try #require(library.lessons["u01-l01"])
        #expect(library.playableExercises(in: lesson).map(\.id) == ["po_u01_0001"])
    }

    @Test func missingFolderIsRecordedNotFatal() throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let library = ContentStore(folders: [fixture.root.appending(path: "nope"), bundled]).load()
        #expect(library.packVersions["u01"] == 1)
        #expect(library.issues.count == 1)
    }

    @Test func packFromTheRepoDecodesWithTheSameItemsAsContentFolder() throws {
        let data = try Data(contentsOf: repoPacks.appending(path: "pack-u01.json"))
        let pack = try ContentLibrary.decoder().decode(ContentPack.self, from: data)
        let folder = ContentLibrary.load(from: repoPacks
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "content"))
        #expect(Set(pack.exercises) == Set(folder.exercises.values.filter { $0.item.id.contains("_u01_") }))
        #expect(Set(pack.lessons) == Set(folder.lessons.values.filter { $0.unitId == "u01" }))
    }
}

// MARK: - Downloading newer packs (#38)

struct ContentUpdaterTests {
    private let base = URL(string: "https://project.example.invalid/storage/v1/object/public/content-packs/")!
    private let manifestURL = URL(string: "https://project.example.invalid/functions/v1/content/manifest")!

    private func remoteManifest(unitId: String = "u01", version: Int, checksum: String, retired: [String] = []) -> String {
        """
        {"formatVersion":1,"baseUrl":"\(base.absoluteString)","packs":[{"unitId":"\(unitId)","version":\(version),\
        "path":"packs/\(unitId)/v\(version).json","checksum":"\(checksum)","itemCount":1,"publishedAt":"2026-12-18T10:00:00.000Z"}],\
        "retiredItemIds":[\(retired.map { "\"\($0)\"" }.joined(separator: ","))]}
        """
    }

    private func updater(_ transport: StubTransport, cache: URL, bundled: URL) -> ContentUpdater {
        ContentUpdater(manifestURL: manifestURL, anonKey: "anon", transport: transport, cacheFolder: cache, installedFolders: [cache, bundled])
    }

    @Test func downloadsANewerPackAndTheStoreUsesItNextLaunch() async throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let cache = fixture.root.appending(path: "cache")
        let newer = packJSON(version: 2, exercises: [exerciseJSON(id: "po_u01_0001"), exerciseJSON(id: "po_u01_0002")])
        let transport = StubTransport()
        transport.on("GET /functions/v1/content/manifest", .init(status: 200, body: remoteManifest(version: 2, checksum: ContentStore.checksum(of: Data(newer.utf8)), retired: ["po_u01_0001"])))
        transport.on("GET /storage/v1/object/public/content-packs/packs/u01/v2.json", .init(status: 200, body: newer))

        let result = await updater(transport, cache: cache, bundled: bundled).update()
        #expect(result.updated == ["u01"])
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 2)
        // Retired items from the server are dropped from every pack.
        #expect(library.exercises.keys.sorted() == ["po_u01_0002"])
    }

    @Test func aBrokenDownloadKeepsTheBundledPack() async throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 1, packJSON(version: 1, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let cache = fixture.root.appending(path: "cache")
        let transport = StubTransport()
        transport.on("GET /functions/v1/content/manifest", .init(status: 200, body: remoteManifest(version: 2, checksum: String(repeating: "a", count: 64))))
        transport.on("GET /storage/v1/object/public/content-packs/packs/u01/v2.json", .init(status: 200, body: "{ truncated"))

        let result = await updater(transport, cache: cache, bundled: bundled).update()
        #expect(result.failed == ["u01"])
        #expect(!FileManager.default.fileExists(atPath: cache.appending(path: "pack-u01-v2.json").path()))
        let library = ContentStore(folders: [cache, bundled]).load()
        #expect(library.packVersions["u01"] == 1)
        #expect(library.exercises["po_u01_0001"] != nil)
    }

    @Test func skipsPacksTheAppAlreadyHasAndWorksOffline() async throws {
        let fixture = try PackFixture()
        let bundled = try fixture.folder("bundled", packs: [("u01", 3, packJSON(version: 3, exercises: [exerciseJSON(id: "po_u01_0001")]))])
        let cache = fixture.root.appending(path: "cache")
        let transport = StubTransport()
        transport.on("GET /functions/v1/content/manifest", .init(status: 200, body: remoteManifest(version: 2, checksum: String(repeating: "a", count: 64))))
        #expect(await updater(transport, cache: cache, bundled: bundled).update() == .init())
        #expect(!transport.routes().contains { $0.contains("packs/u01") })

        let offline = StubTransport()
        offline.goOffline()
        #expect(await updater(offline, cache: cache, bundled: bundled).update() == .init())
    }
}
