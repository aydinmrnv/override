import Foundation

/// A Pick the File item ("Which file does this change belong in?").
public typealias PickTheFile = ExerciseEnvelope<PickTheFilePayload>

/// `pickTheFile` payload (docs/12-data-models.md, docs/05-exercise-types.md, Pick the File).
///
/// Only file paths are stored; folders come from the paths. `answerFiles` are zero-based
/// indices into `files`. Payloads that break the rules are rejected while decoding, so a
/// decoded item always draws a valid tree and has a reachable answer.
public struct PickTheFilePayload: ExercisePayload {
    public static let exerciseType = ExerciseType.pickTheFile

    /// At most 15 files.
    public static let maxFiles = 15
    /// At most 4 folders above a file.
    public static let maxFolderDepth = 4
    /// Each path segment fits on a phone row.
    public static let maxSegmentLength = 32
    /// 1 to 3 correct files.
    public static let answerCount = 1...3
    /// At least 2 files are not answers.
    public static let minWrongFiles = 2
    /// The top folder label when `rootName` is missing.
    public static let defaultRootName = "project"

    public let goal: String
    /// The label of the top folder. Optional in content; see `rootLabel`.
    public let rootName: String?
    /// Relative paths, shown in this order.
    public let files: [String]
    /// Zero-based indices into `files`.
    public let answerFiles: [Int]

    public init(goal: String, rootName: String? = nil, files: [String], answerFiles: [Int]) {
        self.goal = goal
        self.rootName = rootName
        self.files = files
        self.answerFiles = answerFiles
    }

    /// The top folder label shown above the tree.
    public var rootLabel: String { rootName ?? Self.defaultRootName }

    /// Whether the learner picks more than one file.
    public var allowsMultipleSelection: Bool { answerFiles.count > 1 }

    private enum CodingKeys: String, CodingKey { case goal, rootName, files, answerFiles }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        goal = try container.decode(String.self, forKey: .goal)
        rootName = try container.decodeIfPresent(String.self, forKey: .rootName)
        files = try container.decode([String].self, forKey: .files)
        answerFiles = try container.decode([Int].self, forKey: .answerFiles)

        func fail(_ key: CodingKeys, _ message: String) -> DecodingError {
            DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: message)
        }
        guard !goal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw fail(.goal, "goal is empty") }
        if let rootName, !Self.isValidSegment(rootName) {
            throw fail(.rootName, "rootName must be one folder name of at most \(Self.maxSegmentLength) characters")
        }
        guard files.count <= Self.maxFiles else { throw fail(.files, "at most \(Self.maxFiles) files, found \(files.count)") }
        guard Set(files).count == files.count else { throw fail(.files, "file paths must be unique") }
        for file in files {
            let segments = file.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard segments.allSatisfy(Self.isValidSegment) else {
                throw fail(.files, "\"\(file)\" is not a valid relative path")
            }
            guard segments.count - 1 <= Self.maxFolderDepth else {
                throw fail(.files, "\"\(file)\" is more than \(Self.maxFolderDepth) folders deep")
            }
        }
        // A path can't be both a file and a folder of another file, or the tree can't be drawn.
        let fileSet = Set(files)
        for file in files {
            let segments = file.split(separator: "/").map(String.init)
            for count in segments.indices.dropFirst() where fileSet.contains(segments.prefix(count).joined(separator: "/")) {
                throw fail(.files, "\"\(file)\" uses a file as a folder")
            }
        }
        guard Self.answerCount.contains(answerFiles.count), Set(answerFiles).count == answerFiles.count,
              answerFiles.allSatisfy(files.indices.contains) else {
            throw fail(.answerFiles, "needs 1 to 3 unique file indices")
        }
        guard files.count - answerFiles.count >= Self.minWrongFiles else {
            throw fail(.answerFiles, "at least \(Self.minWrongFiles) files must not be answers")
        }
    }

    /// One folder or file name: not empty, not `.` or `..`, no `/`, no outer spaces, short.
    /// An empty first segment is how a leading `/` shows up, so absolute paths fail here too.
    private static func isValidSegment(_ segment: String) -> Bool {
        !segment.isEmpty && segment != "." && segment != ".." && !segment.contains("/")
            && segment.trimmingCharacters(in: .whitespaces) == segment && segment.count <= maxSegmentLength
    }
}

/// One row of the project tree drawn from a Pick the File payload.
public struct ProjectTreeRow: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// A folder label. Not tappable.
        case folder
        /// A file, with its index into the payload's `files`.
        case file(index: Int)
    }

    public let kind: Kind
    /// The last path segment (folder or file name).
    public let name: String
    /// 0 for the root folder, 1 for what sits directly inside it, and so on.
    public let depth: Int
    /// The folders above this row, outermost first, not counting the root.
    public let folders: [String]
    /// Unique within one tree.
    public let id: String

    public init(kind: Kind, name: String, depth: Int, folders: [String], id: String) {
        self.kind = kind
        self.name = name
        self.depth = depth
        self.folders = folders
        self.id = id
    }
}

extension PickTheFilePayload {
    /// The tree rows in display order: the root folder, then each file in the given order,
    /// preceded by any folder that differs from the previous file's folders. Every folder is
    /// expanded. Files authored grouped by folder draw a plain tree; a folder that comes back
    /// after another one is shown again, so every file always sits under its own folders.
    public var treeRows: [ProjectTreeRow] {
        var rows = [ProjectTreeRow(kind: .folder, name: rootLabel, depth: 0, folders: [], id: "root")]
        var previous: [String] = []
        for (index, file) in files.enumerated() {
            let segments = file.split(separator: "/").map(String.init)
            let folders = Array(segments.dropLast())
            let shared = zip(previous, folders).prefix { $0 == $1 }.count
            for level in shared..<folders.count {
                rows.append(ProjectTreeRow(
                    kind: .folder, name: folders[level], depth: level + 1,
                    folders: Array(folders.prefix(level)), id: "folder-\(index)-\(level)"
                ))
            }
            rows.append(ProjectTreeRow(
                kind: .file(index: index), name: segments.last ?? file, depth: folders.count + 1,
                folders: folders, id: "file-\(index)"
            ))
            previous = folders
        }
        return rows
    }
}
