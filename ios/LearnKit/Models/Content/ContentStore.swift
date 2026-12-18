import CryptoKit
import Foundation
import OSLog

/// Loads content packs from one or more pack folders into a `ContentLibrary`.
///
/// Each folder holds a `content-manifest.json` and the pack files it lists. For every unit the
/// store picks the highest pack version across all folders, checks its SHA-256 checksum, and
/// decodes it. If that pack is missing, corrupt, or too new for this build, the store falls back
/// to the next version down, so the bundled pack always backs up a downloaded one.
///
/// The app loads `ContentStore.installed()`: the downloaded pack cache (`cacheFolder`, written by
/// the app's content updater from `GET /content/manifest`) in front of the bundled packs. A broken
/// or missing download falls back to the bundled pack. Loading is synchronous and local, so lessons
/// render on first frame and work offline.
public struct ContentStore: Sendable {
    /// Pack folders, highest priority first. On equal versions the earlier folder wins.
    public let folders: [URL]

    public static let manifestFileName = "content-manifest.json"

    public init(folders: [URL]) {
        self.folders = folders
    }

    /// The packs bundled in the app. Xcode copies `Resources/ContentPacks` flat into the
    /// bundle's resource folder.
    public static func bundled(in bundle: Bundle = .main) -> ContentStore {
        ContentStore(folders: bundle.resourceURL.map { [$0] } ?? [])
    }

    /// Where downloaded packs live: Application Support/ContentPacks. Nil only if the system has no
    /// Application Support folder.
    public static func cacheFolder(fileManager: FileManager = .default) -> URL? {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appending(path: "ContentPacks")
    }

    /// Downloaded packs first, then the bundled ones.
    public static func installed(in bundle: Bundle = .main) -> ContentStore {
        ContentStore(folders: [cacheFolder()].compactMap { $0 } + bundled(in: bundle).folders)
    }

    /// The highest pack version each folder's manifest lists per unit, without reading packs.
    public func listedVersions() -> [String: Int] {
        var out: [String: Int] = [:]
        for folder in folders {
            let url = folder.appending(path: Self.manifestFileName)
            guard let data = try? Data(contentsOf: url),
                  let manifest = try? ContentLibrary.decoder().decode(ContentManifest.self, from: data) else { continue }
            for entry in manifest.packs where entry.version > out[entry.unitId, default: 0] {
                out[entry.unitId] = entry.version
            }
        }
        return out
    }

    /// Reads every manifest and the best pack per unit. Never throws: problems are logged and
    /// recorded in the library's `issues`.
    public func load() -> ContentLibrary {
        var library = ContentLibrary()
        if folders.isEmpty {
            library.record(ContentIssue(path: "ContentStore", message: "No pack folders"))
        }

        var candidates: [String: [Candidate]] = [:]
        var retired = Set<String>()
        for (rank, folder) in folders.enumerated() {
            let manifestURL = folder.appending(path: Self.manifestFileName)
            do {
                let manifest = try ContentLibrary.decoder().decode(ContentManifest.self, from: Data(contentsOf: manifestURL))
                retired.formUnion(manifest.retiredItemIds)
                for entry in manifest.packs {
                    candidates[entry.unitId, default: []].append(Candidate(entry: entry, folder: folder, rank: rank))
                }
            } catch {
                library.record(ContentIssue(path: manifestURL.path, message: String(describing: error)))
            }
        }

        for unitId in candidates.keys.sorted() {
            let ordered = candidates[unitId, default: []].sorted {
                $0.entry.version != $1.entry.version ? $0.entry.version > $1.entry.version : $0.rank < $1.rank
            }
            for candidate in ordered {
                switch Self.read(candidate) {
                case .success(let pack):
                    library.add(pack)
                case .failure(let issue):
                    library.record(issue)
                    continue
                }
                break
            }
        }

        library.retire(retired)
        return library
    }

    // MARK: - Reading one pack

    private struct Candidate {
        let entry: ContentManifest.Entry
        let folder: URL
        let rank: Int
    }

    private static func read(_ candidate: Candidate) -> Result<ContentPack, ContentIssue> {
        let entry = candidate.entry
        let url = candidate.folder.appending(path: entry.path)
        let label = "\(entry.path) (\(entry.unitId) v\(entry.version))"
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            return .failure(ContentIssue(path: label, message: "Pack file missing: \(error.localizedDescription)"))
        }
        guard checksum(of: data) == entry.checksum.lowercased() else {
            return .failure(ContentIssue(path: label, message: "Checksum mismatch"))
        }
        let pack: ContentPack
        do {
            pack = try ContentLibrary.decoder().decode(ContentPack.self, from: data)
        } catch {
            return .failure(ContentIssue(path: label, message: String(describing: error)))
        }
        guard pack.unitId == entry.unitId, pack.version == entry.version else {
            return .failure(ContentIssue(
                path: label, message: "Pack says \(pack.unitId) v\(pack.version), manifest says \(entry.unitId) v\(entry.version)"
            ))
        }
        return .success(pack)
    }

    /// Lowercase hex SHA-256, the manifest's checksum format.
    public static func checksum(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

extension ContentIssue: Error {}
