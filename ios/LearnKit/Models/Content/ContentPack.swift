import Foundation

/// The pack and manifest format version this build reads. Packs and manifests with a newer
/// `formatVersion` are skipped, so an old app falls back to the content it already has.
public let supportedContentFormatVersion = 1

/// A versioned content pack: one unit with its lessons and exercises (docs/07-content-pipeline.md,
/// Step 4). Built by `pnpm bundle-packs` in `pipeline/`.
///
/// Decoding is lenient per item: a unit, lesson, or exercise that fails to decode (for example an
/// unknown exercise type) is left out and listed in `skipped`, so one bad item never drops the pack.
public struct ContentPack: Decodable, Sendable {
    public let formatVersion: Int
    public let unitId: String
    public let version: Int
    public let tracks: [Track]
    public let units: [Unit]
    public let lessons: [Lesson]
    public let exercises: [Exercise]
    /// Teach cards, stored in the pack's `exercises` array with `type: "teachCard"`.
    public let teachCards: [TeachCard]
    /// Items left out while decoding, with the reason.
    public let skipped: [ContentIssue]

    private enum CodingKeys: String, CodingKey {
        case formatVersion, unitId, version, tracks, units, lessons, exercises
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try container.decode(Int.self, forKey: .formatVersion)
        guard formatVersion <= supportedContentFormatVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .formatVersion, in: container,
                debugDescription: "Pack format \(formatVersion) is newer than this build reads (\(supportedContentFormatVersion))"
            )
        }
        unitId = try container.decode(String.self, forKey: .unitId)
        version = try container.decode(Int.self, forKey: .version)

        var skipped: [ContentIssue] = []
        func items<T: Decodable>(_ key: CodingKeys, _: T.Type) throws -> [T] {
            let decoded = try container.decodeIfPresent([Lenient<T>].self, forKey: key) ?? []
            return decoded.enumerated().compactMap { index, item in
                switch item.result {
                case .success(let value):
                    return value
                case .failure(let error):
                    skipped.append(ContentIssue(path: "\(key.stringValue)[\(index)]", message: Self.describe(error)))
                    return nil
                }
            }
        }
        tracks = try items(.tracks, Track.self)
        units = try items(.units, Unit.self)
        lessons = try items(.lessons, Lesson.self)
        let contentItems = try items(.exercises, ContentItem.self)
        exercises = contentItems.compactMap { if case .exercise(let item) = $0 { item } else { nil } }
        teachCards = contentItems.compactMap { if case .teachCard(let card) = $0 { card } else { nil } }
        self.skipped = skipped
    }

    private static func describe(_ error: any Error) -> String {
        if let error = error as? ContentError { return error.description }
        return String(describing: error)
    }
}

/// Decodes one array element without throwing, so a bad element doesn't fail the whole array.
private struct Lenient<T: Decodable>: Decodable {
    let result: Result<T, any Error>

    init(from decoder: any Decoder) throws {
        result = Result { try T(from: decoder) }
    }
}

/// Lists the packs in a folder (docs/07-content-pipeline.md). Mirrors one row per unit of the
/// `content_packs` table and the `GET /content/manifest` response (docs/13-backend-api.md).
public struct ContentManifest: Codable, Hashable, Sendable {
    public let formatVersion: Int
    public let packs: [Entry]
    /// Item ids pulled after shipping (docs/17-operations.md). The app never shows them.
    public let retiredItemIds: [String]

    public struct Entry: Codable, Hashable, Sendable {
        public let unitId: String
        public let version: Int
        /// The pack file, relative to the manifest's folder.
        public let path: String
        /// Lowercase hex SHA-256 of the pack file bytes.
        public let checksum: String
        public let itemCount: Int
        public let publishedAt: String

        public init(unitId: String, version: Int, path: String, checksum: String, itemCount: Int, publishedAt: String) {
            self.unitId = unitId
            self.version = version
            self.path = path
            self.checksum = checksum
            self.itemCount = itemCount
            self.publishedAt = publishedAt
        }
    }

    public init(formatVersion: Int = supportedContentFormatVersion, packs: [Entry], retiredItemIds: [String] = []) {
        self.formatVersion = formatVersion
        self.packs = packs
        self.retiredItemIds = retiredItemIds
    }

    private enum CodingKeys: String, CodingKey { case formatVersion, packs, retiredItemIds }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try container.decode(Int.self, forKey: .formatVersion)
        guard formatVersion <= supportedContentFormatVersion else {
            throw DecodingError.dataCorruptedError(
                forKey: .formatVersion, in: container,
                debugDescription: "Manifest format \(formatVersion) is newer than this build reads (\(supportedContentFormatVersion))"
            )
        }
        packs = try container.decode([Entry].self, forKey: .packs)
        retiredItemIds = try container.decodeIfPresent([String].self, forKey: .retiredItemIds) ?? []
    }
}
