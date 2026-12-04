import Foundation
import OSLog

/// Units, lessons, and exercises loaded from a content folder laid out like the repo's
/// `content/` (docs/07-content-pipeline.md): `units/`, `lessons/`, `exercises/`.
///
/// Loading never throws and never crashes: a file that fails to decode is skipped,
/// logged as a warning, and recorded in `issues`.
public struct ContentLibrary: Sendable {
    public private(set) var units: [String: Unit] = [:]
    public private(set) var lessons: [String: Lesson] = [:]
    public private(set) var exercises: [String: Exercise] = [:]
    /// Files that were skipped, with the reason.
    public private(set) var issues: [ContentIssue] = []

    public init() {}

    /// The content bundled in the app (the launch units). The app target copies the repo's
    /// `content/units`, `content/lessons`, and `content/exercises` folders into its resources.
    public static func bundled(in bundle: Bundle = .main) -> ContentLibrary {
        guard let root = bundle.resourceURL else {
            var library = ContentLibrary()
            library.record(ContentIssue(path: bundle.bundlePath, message: "Bundle has no resources"))
            return library
        }
        return load(from: root)
    }

    /// Loads every JSON file under `units/`, `lessons/`, and `exercises/` in `root`.
    public static func load(from root: URL) -> ContentLibrary {
        var library = ContentLibrary()
        for file in jsonFiles(in: root.appending(path: Folder.units)) {
            if let unit = library.decode(Unit.self, at: file) { library.units[unit.id] = unit }
        }
        for file in jsonFiles(in: root.appending(path: Folder.lessons)) {
            if let lesson = library.decode(Lesson.self, at: file) { library.lessons[lesson.id] = lesson }
        }
        for file in jsonFiles(in: root.appending(path: Folder.exercises)) {
            if let exercise = library.decode(Exercise.self, at: file) { library.exercises[exercise.id] = exercise }
        }
        return library
    }

    /// The playable exercises of a lesson, in order. Refs this build can't play yet
    /// (teach cards, pools, live items, missing ids) are skipped with a logged warning.
    public func playableExercises(in lesson: Lesson) -> [Exercise] {
        lesson.exercises.compactMap { ref in
            if case .staticExercise(let id, _) = ref, let exercise = exercises[id] {
                return exercise
            }
            Self.logger.warning("Skipping exercise ref \(String(describing: ref), privacy: .public) in \(lesson.id, privacy: .public)")
            return nil
        }
    }

    // MARK: - Decoding

    /// Folder names inside a content root.
    public enum Folder {
        public static let units = "units"
        public static let lessons = "lessons"
        public static let exercises = "exercises"
    }

    /// The decoder used for all content files.
    public static func decoder() -> JSONDecoder {
        JSONDecoder()
    }

    private static let logger = Logger(subsystem: "LearnKit", category: "Content")

    private mutating func decode<T: Decodable>(_ type: T.Type, at file: URL) -> T? {
        do {
            return try Self.decoder().decode(T.self, from: Data(contentsOf: file))
        } catch {
            record(ContentIssue(path: file.lastPathComponent, message: String(describing: error)))
            return nil
        }
    }

    private mutating func record(_ issue: ContentIssue) {
        Self.logger.warning("Skipped content \(issue.path, privacy: .public): \(issue.message, privacy: .public)")
        issues.append(issue)
    }

    /// Every `.json` file under `folder`, recursively, sorted by path. Follows symlinks.
    static func jsonFiles(in folder: URL) -> [URL] {
        let folder = folder.resolvingSymlinksInPath()
        guard let enumerator = FileManager.default.enumerator(
            at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return [] }
        return enumerator
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "json" }
            .sorted { $0.path < $1.path }
    }
}

/// A content file that was skipped.
public struct ContentIssue: Hashable, Sendable, CustomStringConvertible {
    public let path: String
    public let message: String

    public init(path: String, message: String) {
        self.path = path
        self.message = message
    }

    public var description: String { "\(path): \(message)" }
}
