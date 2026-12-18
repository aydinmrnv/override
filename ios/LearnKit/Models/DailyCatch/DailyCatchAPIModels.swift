import Foundation

// `/daily-bug` wire types (backend `_shared/schemas/daily-bug.ts`, docs/13-backend-api.md).

/// A stored result inside `GET /daily-bug`.
public struct DailyBugResult: Codable, Equatable, Sendable {
    public let solved: Bool
    public let timeMs: Int?
    public let topPercent: Int?

    public init(solved: Bool, timeMs: Int?, topPercent: Int?) {
        self.solved = solved
        self.timeMs = timeMs
        self.topPercent = topPercent
    }
}

/// `GET /daily-bug`: today's puzzle for the learner's timezone.
public struct DailyBugToday: Codable, Equatable, Sendable {
    public let date: String
    public let number: Int
    public let kind: DailyCatchKind
    public let itemId: String
    public let result: DailyBugResult?

    public init(date: String, number: Int, kind: DailyCatchKind, itemId: String, result: DailyBugResult?) {
        self.date = date
        self.number = number
        self.kind = kind
        self.itemId = itemId
        self.result = result
    }

    /// The slot this describes, or `nil` when the date does not parse.
    public var slot: DailyCatchSlot? {
        LocalDay(date).map { DailyCatchSlot(day: $0, number: number, kind: kind, itemId: itemId) }
    }
}

/// `POST /daily-bug/result` body. `timeMs` is always sent (`null` for a miss without a time).
public struct DailyBugResultRequest: Encodable, Equatable, Sendable {
    public let date: String
    public let solved: Bool
    public let timeMs: Int?

    public init(date: String, solved: Bool, timeMs: Int?) {
        self.date = date
        self.solved = solved
        self.timeMs = timeMs
    }

    private enum CodingKeys: String, CodingKey {
        case date, solved, timeMs
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(date, forKey: .date)
        try container.encode(solved, forKey: .solved)
        if let timeMs {
            try container.encode(timeMs, forKey: .timeMs)
        } else {
            try container.encodeNil(forKey: .timeMs)
        }
    }
}

/// `POST /daily-bug/result` response.
public struct DailyBugResultResponse: Codable, Equatable, Sendable {
    public let date: String
    public let number: Int
    public let kind: DailyCatchKind
    public let solved: Bool
    public let timeMs: Int?
    public let topPercent: Int?
    public let alreadySubmitted: Bool

    public init(date: String, number: Int, kind: DailyCatchKind, solved: Bool, timeMs: Int?, topPercent: Int?, alreadySubmitted: Bool) {
        self.date = date
        self.number = number
        self.kind = kind
        self.solved = solved
        self.timeMs = timeMs
        self.topPercent = topPercent
        self.alreadySubmitted = alreadySubmitted
    }
}
