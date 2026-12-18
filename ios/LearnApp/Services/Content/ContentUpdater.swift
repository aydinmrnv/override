import Foundation
import Models
import OSLog

/// Downloads content packs published after this build (issue #38, docs/07-content-pipeline.md Step 4).
///
/// On launch the app asks `GET /content/manifest` for the latest pack per unit. Every pack newer
/// than what the app already has (bundled or downloaded) is downloaded, checked against its SHA-256
/// checksum, decoded, and only then saved to the pack cache with a new cache manifest. The library
/// is loaded at launch, so new content shows on the next launch. Any failure leaves the cache as
/// it was, and `ContentStore` always falls back to the bundled pack.
nonisolated struct ContentUpdater: Sendable {
    let manifestURL: URL
    let anonKey: String
    let transport: any HTTPTransport
    let cacheFolder: URL
    /// Folders whose packs the app already has, highest priority first (cache, then bundled).
    let installedFolders: [URL]

    struct Result: Equatable, Sendable {
        var updated: [String] = []
        var failed: [String] = []
    }

    /// `GET /content/manifest` (`ManifestResponseSchema` in backend/supabase/functions/_shared/schemas/content.ts).
    struct RemoteManifest: Decodable, Sendable {
        let formatVersion: Int
        let baseUrl: URL
        let packs: [ContentManifest.Entry]
        let retiredItemIds: [String]
    }

    private static let logger = Logger(subsystem: "LearnApp", category: "ContentUpdater")

    static func live(config: AppConfig, transport: any HTTPTransport = URLSessionTransport()) -> ContentUpdater? {
        guard let cache = ContentStore.cacheFolder() else { return nil }
        return ContentUpdater(
            manifestURL: config.functionsURL.appending(path: "content/manifest"),
            anonKey: config.supabaseAnonKey,
            transport: transport,
            cacheFolder: cache,
            installedFolders: ContentStore.installed().folders
        )
    }

    /// Checks for newer packs and saves them. Never throws: problems are logged and counted.
    @discardableResult
    func update() async -> Result {
        var result = Result()
        let remote: RemoteManifest
        do {
            var request = URLRequest(url: manifestURL)
            request.setValue(anonKey, forHTTPHeaderField: "apikey")
            let (data, response) = try await transport.send(request)
            guard response.statusCode == 200 else { throw URLError(.badServerResponse) }
            remote = try JSONDecoder().decode(RemoteManifest.self, from: data)
        } catch {
            Self.logger.info("Content manifest unavailable: \(String(describing: error), privacy: .public)")
            return result
        }
        guard remote.formatVersion <= supportedContentFormatVersion else { return result }

        let have = ContentStore(folders: installedFolders).listedVersions()
        var cached = cachedEntries()
        for entry in remote.packs where entry.version > have[entry.unitId, default: 0] {
            do {
                let fileName = "pack-\(entry.unitId)-v\(entry.version).json"
                try await download(entry, from: remote.baseUrl, to: fileName)
                cached[entry.unitId] = ContentManifest.Entry(
                    unitId: entry.unitId, version: entry.version, path: fileName,
                    checksum: entry.checksum, itemCount: entry.itemCount, publishedAt: entry.publishedAt
                )
                result.updated.append(entry.unitId)
            } catch {
                Self.logger.error("Pack \(entry.unitId, privacy: .public) v\(entry.version) not saved: \(String(describing: error), privacy: .public)")
                result.failed.append(entry.unitId)
            }
        }
        // The retired list can change without a new pack, so the cache manifest is rewritten either way.
        do {
            try writeCacheManifest(entries: cached, retired: remote.retiredItemIds)
            removeUnlisted(keeping: Set(cached.values.map(\.path)))
        } catch {
            Self.logger.error("Cache manifest not saved: \(String(describing: error), privacy: .public)")
        }
        return result
    }

    enum UpdateError: Error {
        case badStatus(Int)
        case checksumMismatch
        case wrongPack
    }

    private func download(_ entry: ContentManifest.Entry, from base: URL, to fileName: String) async throws {
        let (data, response) = try await transport.send(URLRequest(url: base.appending(path: entry.path)))
        guard response.statusCode == 200 else { throw UpdateError.badStatus(response.statusCode) }
        guard ContentStore.checksum(of: data) == entry.checksum.lowercased() else { throw UpdateError.checksumMismatch }
        // Decoding proves this build can read it before anything is saved.
        let pack = try ContentLibrary.decoder().decode(ContentPack.self, from: data)
        guard pack.unitId == entry.unitId, pack.version == entry.version else { throw UpdateError.wrongPack }
        try FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        try data.write(to: cacheFolder.appending(path: fileName), options: .atomic)
    }

    private func cachedEntries() -> [String: ContentManifest.Entry] {
        let url = cacheFolder.appending(path: ContentStore.manifestFileName)
        guard let data = try? Data(contentsOf: url),
              let manifest = try? ContentLibrary.decoder().decode(ContentManifest.self, from: data) else { return [:] }
        return Dictionary(manifest.packs.map { ($0.unitId, $0) }, uniquingKeysWith: { a, b in a.version >= b.version ? a : b })
    }

    private func writeCacheManifest(entries: [String: ContentManifest.Entry], retired: [String]) throws {
        try FileManager.default.createDirectory(at: cacheFolder, withIntermediateDirectories: true)
        let manifest = ContentManifest(packs: entries.keys.sorted().compactMap { entries[$0] }, retiredItemIds: retired)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(manifest).write(to: cacheFolder.appending(path: ContentStore.manifestFileName), options: .atomic)
    }

    /// Deletes older downloaded pack files the manifest no longer lists.
    private func removeUnlisted(keeping: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: cacheFolder.path())) ?? []
        for file in files where file.hasPrefix("pack-") && file.hasSuffix(".json") && !keeping.contains(file) {
            try? FileManager.default.removeItem(at: cacheFolder.appending(path: file))
        }
    }
}
