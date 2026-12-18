import Foundation
import OSLog

/// Tracks, units, lessons, and exercises, loaded from content packs (`ContentStore`) or from a
/// folder laid out like the repo's `content/` (docs/07-content-pipeline.md): `units/`,
/// `lessons/`, `exercises/`.
///
/// Loading never throws and never crashes: anything that fails to decode is skipped,
/// logged as a warning, and recorded in `issues`.
public struct ContentLibrary: Sendable {
    public private(set) var tracks: [String: Track] = [:]
    public private(set) var units: [String: Unit] = [:]
    public private(set) var lessons: [String: Lesson] = [:]
    public private(set) var exercises: [String: Exercise] = [:]
    public private(set) var teachCards: [String: TeachCard] = [:]
    /// Files and items that were skipped, with the reason.
    public private(set) var issues: [ContentIssue] = []
    /// The pack version loaded for each unit id (empty when loaded from a folder).
    public private(set) var packVersions: [String: Int] = [:]
    /// Live step definitions (Teach It Back, Prompt Duel, Explain), bundled with the app.
    public var liveContent: LiveContent = .empty

    public init() {}

    /// The content packs bundled in the app (the launch units), loaded through `ContentStore`.
    /// The packs are built from the repo's `content/` by `pnpm bundle-packs` in `pipeline/`.
    public static func bundled(in bundle: Bundle = .main) -> ContentLibrary {
        var library = ContentStore.bundled(in: bundle).load()
        library.liveContent = .bundled(in: bundle)
        return library
    }

    /// Downloaded packs (newer versions published after this build) in front of the bundled ones.
    /// This is what the app shows; see `ContentStore.installed()`.
    public static func installed(in bundle: Bundle = .main) -> ContentLibrary {
        ContentStore.installed(in: bundle).load()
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
            switch library.decode(ContentItem.self, at: file) {
            case .exercise(let exercise): library.exercises[exercise.id] = exercise
            case .teachCard(let card): library.teachCards[card.id] = card
            case nil: break
            }
        }
        return library
    }

    /// The playable steps of a lesson (teach cards, exercises, and live steps), in the order the
    /// lesson lists them. A live step whose definition this build doesn't have plays its saved
    /// version. Refs this build can't play (pools, missing ids) are skipped with a logged warning.
    public func playableItems(in lesson: Lesson) -> [LessonItem] {
        lesson.exercises.flatMap { ref -> [LessonItem] in
            switch ref {
            case .staticExercise(let id, let explain):
                guard let exercise = exercises[id] else { break }
                // `explain: true` adds the live Explain step right after the item (S22).
                if explain, exercise.type == .spotHallucination, let item = liveContent.explain(itemId: id) {
                    // The authored saved version when this build has it, else one built from the rubric.
                    let authored = item.fallbackId == id ? nil : exercises[item.fallbackId]
                    let fallback = authored ?? ExplainFallback.exercise(for: item, unitId: lesson.unitId)
                    return [.exercise(exercise), .live(LiveStep(kind: .explain(item), fallback: fallback))]
                }
                return [.exercise(exercise)]
            case .teachCard(let id):
                if let card = teachCards[id] { return [.teachCard(card)] }
            case .live(let live):
                if let item = liveItem(live) { return [item] }
            case .pool, .unknown:
                break
            }
            Self.logger.warning("Skipping exercise ref \(String(describing: ref), privacy: .public) in \(lesson.id, privacy: .public)")
            return []
        }
    }

    /// A live ref as a step. Every live step needs its saved version (the pipeline rejects a
    /// lesson without one), so a ref whose fallback is missing is skipped.
    func liveItem(_ ref: LessonExerciseRef.LiveRef) -> LessonItem? {
        guard let fallback = exercises[ref.fallbackId] else { return nil }
        switch ref.type {
        case ExerciseType.teachItBack.rawValue:
            if let id = ref.exerciseId, let item = liveContent.teachItBack(id: id) {
                return .live(LiveStep(kind: .teachItBack(item), fallback: fallback))
            }
        case ExerciseType.promptDuel.rawValue:
            if let id = ref.goalId, let goal = liveContent.promptDuelGoal(id: id) {
                return .live(LiveStep(kind: .promptDuel(goal), fallback: fallback))
            }
        default:
            break
        }
        return .exercise(fallback)
    }

    /// The playable graded exercises of a lesson, in order (teach cards left out).
    public func playableExercises(in lesson: Lesson) -> [Exercise] {
        playableItems(in: lesson).compactMap(\.exercise)
    }

    // MARK: - Packs

    /// Adds a pack's items. Items the pack skipped while decoding are logged and recorded.
    mutating func add(_ pack: ContentPack) {
        for track in pack.tracks { tracks[track.id] = track }
        for unit in pack.units { units[unit.id] = unit }
        for lesson in pack.lessons { lessons[lesson.id] = lesson }
        for exercise in pack.exercises { exercises[exercise.id] = exercise }
        for card in pack.teachCards { teachCards[card.id] = card }
        for issue in pack.skipped {
            record(ContentIssue(path: "\(pack.unitId) v\(pack.version) \(issue.path)", message: issue.message))
        }
        packVersions[pack.unitId] = pack.version
    }

    /// Removes retired exercise ids (docs/17-operations.md). Lessons that reference them skip them.
    mutating func retire(_ ids: Set<String>) {
        for id in ids where exercises.removeValue(forKey: id) != nil || teachCards.removeValue(forKey: id) != nil {
            Self.logger.info("Retired exercise \(id, privacy: .public)")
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

    mutating func record(_ issue: ContentIssue) {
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
