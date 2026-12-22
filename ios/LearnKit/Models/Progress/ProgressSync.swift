import Foundation

/// One progress event queued on the device for `POST /progress/sync` (docs/13-backend-api.md,
/// `SyncRequestSchema` in `backend/supabase/functions/_shared/schemas/progress.ts`).
///
/// `clientEventId` makes uploads idempotent: the server stores each id once, so a batch that
/// is sent again after a lost response never counts twice.
public struct ProgressEvent: Codable, Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// A finished lesson. Its XP rides on this event (the server writes the XP row).
        case lessonComplete(lessonId: String, xp: Int, accuracy: Double?, isReplay: Bool)
        /// One graded answer.
        case exerciseAttempt(exerciseId: String, type: String, correct: Bool, timeMs: Int?)
        /// A pool item the learner has seen.
        case seenItem(itemId: String)
        /// XP earned outside a lesson (Daily Catch, Prompt Duel).
        case xp(amount: Int, reason: String)
    }

    public let clientEventId: UUID
    public let occurredAt: Date
    public let kind: Kind

    public var id: UUID { clientEventId }

    public init(clientEventId: UUID = UUID(), occurredAt: Date = .now, kind: Kind) {
        self.clientEventId = clientEventId
        self.occurredAt = occurredAt
        self.kind = kind
    }

    private enum CodingKeys: String, CodingKey {
        case kind, clientEventId, occurredAt
        case lessonId, xp, accuracy, isReplay
        case exerciseId, type, correct, timeMs
        case itemId, amount, reason
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        clientEventId = try c.decode(UUID.self, forKey: .clientEventId)
        let timestamp = try c.decode(String.self, forKey: .occurredAt)
        guard let date = Self.parse(timestamp) else {
            throw DecodingError.dataCorruptedError(forKey: .occurredAt, in: c, debugDescription: "Not ISO 8601")
        }
        occurredAt = date
        switch try c.decode(String.self, forKey: .kind) {
        case "lesson_complete":
            kind = .lessonComplete(
                lessonId: try c.decode(String.self, forKey: .lessonId),
                xp: try c.decode(Int.self, forKey: .xp),
                accuracy: try c.decodeIfPresent(Double.self, forKey: .accuracy),
                isReplay: try c.decode(Bool.self, forKey: .isReplay)
            )
        case "exercise_attempt":
            kind = .exerciseAttempt(
                exerciseId: try c.decode(String.self, forKey: .exerciseId),
                type: try c.decode(String.self, forKey: .type),
                correct: try c.decode(Bool.self, forKey: .correct),
                timeMs: try c.decodeIfPresent(Int.self, forKey: .timeMs)
            )
        case "seen_item":
            kind = .seenItem(itemId: try c.decode(String.self, forKey: .itemId))
        case "xp":
            kind = .xp(amount: try c.decode(Int.self, forKey: .amount), reason: try c.decode(String.self, forKey: .reason))
        case let other:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "Unknown kind \(other)")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(clientEventId, forKey: .clientEventId)
        try c.encode(Self.format(occurredAt), forKey: .occurredAt)
        switch kind {
        case let .lessonComplete(lessonId, xp, accuracy, isReplay):
            try c.encode("lesson_complete", forKey: .kind)
            try c.encode(lessonId, forKey: .lessonId)
            try c.encode(xp, forKey: .xp)
            try c.encodeIfPresent(accuracy, forKey: .accuracy)
            try c.encode(isReplay, forKey: .isReplay)
        case let .exerciseAttempt(exerciseId, type, correct, timeMs):
            try c.encode("exercise_attempt", forKey: .kind)
            try c.encode(exerciseId, forKey: .exerciseId)
            try c.encode(type, forKey: .type)
            try c.encode(correct, forKey: .correct)
            try c.encodeIfPresent(timeMs, forKey: .timeMs)
        case let .seenItem(itemId):
            try c.encode("seen_item", forKey: .kind)
            try c.encode(itemId, forKey: .itemId)
        case let .xp(amount, reason):
            try c.encode("xp", forKey: .kind)
            try c.encode(amount, forKey: .amount)
            try c.encode(reason, forKey: .reason)
        }
    }

    /// `2026-12-17T08:00:00.000Z`, which the server's `datetime({ offset: true })` accepts.
    static func format(_ date: Date) -> String {
        Date.ISO8601FormatStyle(includingFractionalSeconds: true).format(date)
    }

    static func parse(_ string: String) -> Date? {
        (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string))
            ?? (try? Date.ISO8601FormatStyle().parse(string))
    }
}

/// `POST /progress/sync` body.
public struct ProgressSyncRequest: Encodable, Sendable {
    /// The server's batch limit (`MAX_SYNC_EVENTS`).
    public static let maxEvents = 200

    public let events: [ProgressEvent]

    public init(events: [ProgressEvent]) {
        self.events = events
    }
}

/// The learner's streak as the server computed it (`GET /me` and `POST /progress/sync`).
public struct StreakSummary: Codable, Equatable, Sendable {
    /// 0 once the streak is broken and no freeze covers the missed days.
    public let current: Int
    public let longest: Int
    /// `YYYY-MM-DD` in the learner's timezone, or `nil` before the first lesson.
    public let lastActiveDate: String?
    public let freezes: Int

    public init(current: Int, longest: Int, lastActiveDate: String?, freezes: Int) {
        self.current = current
        self.longest = longest
        self.lastActiveDate = lastActiveDate
        self.freezes = freezes
    }
}

/// `POST /progress/sync` response (`SyncResponseSchema`).
public struct ProgressSyncResponse: Codable, Equatable, Sendable {
    public struct Total: Codable, Equatable, Sendable {
        public let total: Int
        public init(total: Int) { self.total = total }
    }

    public struct Balance: Codable, Equatable, Sendable {
        public let balance: Int
        public init(balance: Int) { self.balance = balance }
    }

    public let streak: StreakSummary
    public let xp: Total
    public let sparks: Balance

    public init(streak: StreakSummary, xp: Total, sparks: Balance) {
        self.streak = streak
        self.xp = xp
        self.sparks = sparks
    }
}

/// `GET /progress` response (`RestoreResponseSchema`): the account's progress, for a device
/// that has none yet.
public struct ProgressSnapshot: Decodable, Equatable, Sendable {
    /// The latest completion of one lesson or checkpoint.
    public struct Lesson: Decodable, Equatable, Sendable {
        public let lessonId: String
        public let completedAt: Date
        public let xp: Int
        /// 0 to 1.
        public let accuracy: Double?

        public init(lessonId: String, completedAt: Date, xp: Int, accuracy: Double?) {
            self.lessonId = lessonId
            self.completedAt = completedAt
            self.xp = xp
            self.accuracy = accuracy
        }

        private enum CodingKeys: String, CodingKey {
            case lessonId, completedAt, xp, accuracy
        }

        public init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            lessonId = try c.decode(String.self, forKey: .lessonId)
            guard let date = ProgressEvent.parse(try c.decode(String.self, forKey: .completedAt)) else {
                throw DecodingError.dataCorruptedError(forKey: .completedAt, in: c, debugDescription: "Not ISO 8601")
            }
            completedAt = date
            xp = try c.decode(Int.self, forKey: .xp)
            accuracy = try c.decodeIfPresent(Double.self, forKey: .accuracy)
        }
    }

    public let lessons: [Lesson]
    public let streak: StreakSummary
    public let xp: ProgressSyncResponse.Total
    public let dailyGoalMinutes: Int?

    public init(lessons: [Lesson], streak: StreakSummary, xp: ProgressSyncResponse.Total, dailyGoalMinutes: Int?) {
        self.lessons = lessons
        self.streak = streak
        self.xp = xp
        self.dailyGoalMinutes = dailyGoalMinutes
    }

    /// The account's daily goal (5 minutes per lesson), or `nil` when it never set one.
    public var dailyGoal: DailyGoal? {
        dailyGoalMinutes.map { DailyGoal(lessonsPerDay: $0 / DailyGoal.default.minutes) }
    }
}
