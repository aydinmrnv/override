import Foundation

/// What a Daily Catch day plays (docs/14-gamification.md, Daily Catch).
public enum DailyCatchKind: String, Codable, Hashable, Sendable, CaseIterable {
    /// Spot the Hallucination, Find mode.
    case hallucination
    /// Pick the Better Prompt, one try.
    case prompt
}

/// One day of the Daily Catch: the same for everyone.
public struct DailyCatchSlot: Codable, Hashable, Sendable {
    public let day: LocalDay
    /// "#42". Day #1 is the schedule's epoch.
    public let number: Int
    public let kind: DailyCatchKind
    public let itemId: String

    public init(day: LocalDay, number: Int, kind: DailyCatchKind, itemId: String) {
        self.day = day
        self.number = number
        self.kind = kind
        self.itemId = itemId
    }
}

/// The Daily Catch schedule, computed from `daily-catch.json` (a copy of the repo's
/// `content/daily-catch.json`). The backend runs the same rules
/// (`backend/supabase/functions/_shared/daily-catch.ts`), so the puzzle is the same offline.
///
/// Rules: day #1 is `epoch`. Kinds alternate in `DailyCatchKind.allCases` order, skipping kinds
/// with an empty pool. Each kind walks its pool in order and starts over at the end.
public struct DailyCatchSchedule: Codable, Hashable, Sendable {
    public let epoch: LocalDay
    public let pools: [DailyCatchKind: [String]]

    public init(epoch: LocalDay, pools: [DailyCatchKind: [String]]) {
        self.epoch = epoch
        self.pools = pools
    }

    private enum CodingKeys: String, CodingKey {
        case epoch, pools
    }

    private struct Pools: Codable {
        var hallucination: [String]?
        var prompt: [String]?
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let epochString = try container.decode(String.self, forKey: .epoch)
        guard let epoch = LocalDay(epochString) else {
            throw DecodingError.dataCorruptedError(forKey: .epoch, in: container, debugDescription: "Not a date: \(epochString)")
        }
        let pools = try container.decode(Pools.self, forKey: .pools)
        self.epoch = epoch
        self.pools = [.hallucination: pools.hallucination ?? [], .prompt: pools.prompt ?? []]
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(epoch.description, forKey: .epoch)
        try container.encode(Pools(hallucination: pools[.hallucination], prompt: pools[.prompt]), forKey: .pools)
    }

    /// The puzzle for `day`, or `nil` before the epoch or when every pool is empty.
    public func slot(for day: LocalDay) -> DailyCatchSlot? {
        let offset = epoch.days(to: day)
        guard offset >= 0 else { return nil }
        let kinds = DailyCatchKind.allCases.filter { !(pools[$0] ?? []).isEmpty }
        guard !kinds.isEmpty else { return nil }
        let kind = kinds[offset % kinds.count]
        let items = pools[kind] ?? []
        return DailyCatchSlot(day: day, number: offset + 1, kind: kind, itemId: items[(offset / kinds.count) % items.count])
    }

    /// Past days before `today`, newest first, back to #1, at most `limit`.
    public func pastSlots(before today: LocalDay, limit: Int = 365) -> [DailyCatchSlot] {
        Array((1...max(1, limit)).lazy.map { today.adding(days: -$0) }.prefix(while: { $0 >= epoch }).compactMap { slot(for: $0) })
    }

    /// The schedule bundled with the app (`daily-catch.json`), or `nil` when it is missing.
    public static func bundled(in bundle: Bundle = .main) -> DailyCatchSchedule? {
        guard let url = bundle.url(forResource: "daily-catch", withExtension: "json"),
              let data = try? Data(contentsOf: url)
        else { return nil }
        return try? JSONDecoder().decode(DailyCatchSchedule.self, from: data)
    }
}
