import Foundation

/// A Sort It item ("Where does this live?").
public typealias SortIt = ExerciseEnvelope<SortItPayload>

/// `sortIt` payload (docs/12-data-models.md, docs/05-exercise-types.md, Sort It).
///
/// The learner places every item in one of the groups. Each item has exactly one correct
/// group, stored as a zero-based index into `groups`. Payloads that break the size rules are
/// rejected while decoding, so a decoded item is always playable.
public struct SortItPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.sortIt

    /// 2 to 4 groups.
    public static let groupCount = 2...4
    /// 4 to 8 items.
    public static let itemCount = 4...8
    /// Item texts are short plain text.
    public static let maxItemLength = 40

    public struct Item: Codable, Hashable, Sendable {
        public let text: String
        /// Zero-based index into `groups`.
        public let group: Int

        public init(text: String, group: Int) {
            self.text = text
            self.group = group
        }
    }

    public let prompt: String
    public let groups: [String]
    /// In authored order. The app shuffles them for display.
    public let items: [Item]

    public init(prompt: String, groups: [String], items: [Item]) {
        self.prompt = prompt
        self.groups = groups
        self.items = items
    }

    private enum CodingKeys: String, CodingKey { case prompt, groups, items }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        prompt = try container.decode(String.self, forKey: .prompt)
        groups = try container.decode([String].self, forKey: .groups)
        items = try container.decode([Item].self, forKey: .items)

        func fail(_ key: CodingKeys, _ message: String) -> DecodingError {
            DecodingError.dataCorruptedError(forKey: key, in: container, debugDescription: message)
        }
        func trimmed(_ text: String) -> String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        func isBlank(_ text: String) -> Bool { trimmed(text).isEmpty }
        guard !isBlank(prompt) else { throw fail(.prompt, "prompt is empty") }
        guard Self.groupCount.contains(groups.count) else {
            throw fail(.groups, "needs 2 to 4 groups, found \(groups.count)")
        }
        guard !groups.contains(where: isBlank), Set(groups.map(trimmed)).count == groups.count else {
            throw fail(.groups, "group labels must be unique and non-empty")
        }
        guard Self.itemCount.contains(items.count) else {
            throw fail(.items, "needs 4 to 8 items, found \(items.count)")
        }
        let texts = items.map(\.text)
        guard !texts.contains(where: isBlank), texts.allSatisfy({ $0.count <= Self.maxItemLength }),
              Set(texts.map(trimmed)).count == texts.count else {
            throw fail(.items, "item texts must be unique, non-empty, and at most \(Self.maxItemLength) characters")
        }
        guard items.allSatisfy({ groups.indices.contains($0.group) }) else {
            throw fail(.items, "every item's group must be a group index")
        }
        guard Set(items.map(\.group)).count == groups.count else {
            throw fail(.items, "every group needs at least one item")
        }
    }
}
