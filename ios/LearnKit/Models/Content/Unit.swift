import Foundation

/// A unit of the path (docs/12-data-models.md, Unit). Ids look like `s01`.
public struct Unit: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    /// Place in the path, lowest first. Ids are names, not positions, so the path can be
    /// reordered without touching progress.
    public let order: Int?
    /// Present in the older track-based examples. Launch units have no track.
    public let trackId: String?
    public let title: String
    public let concepts: [String]
    public let basedOn: [BasedOn]
    public let lessonIds: [String]
    public let checkpointLessonId: String?
    /// The unit's boss level (`s01-boss`), from docs/18-lesson-plan.md.
    public let bossLessonId: String?
    /// Early access (docs/08-monetization.md): the local day (`YYYY-MM-DD`) the unit opens
    /// for free learners. Before it only paid learners can play the unit. Nil: open to all.
    public let freeFrom: String?

    public init(
        id: String,
        order: Int? = nil,
        trackId: String? = nil,
        title: String,
        concepts: [String],
        basedOn: [BasedOn],
        lessonIds: [String],
        checkpointLessonId: String? = nil,
        bossLessonId: String? = nil,
        freeFrom: String? = nil
    ) {
        self.id = id
        self.order = order
        self.trackId = trackId
        self.title = title
        self.concepts = concepts
        self.basedOn = basedOn
        self.lessonIds = lessonIds
        self.checkpointLessonId = checkpointLessonId
        self.bossLessonId = bossLessonId
        self.freeFrom = freeFrom
    }

    /// Path order. Units without an `order` come last, by id.
    public static func comesBefore(_ lhs: Unit, _ rhs: Unit) -> Bool {
        (lhs.order ?? .max, lhs.id) < (rhs.order ?? .max, rhs.id)
    }

    /// Whether the unit is still early access on `today` (`YYYY-MM-DD`, the learner's local day).
    /// ISO days compare as strings. A malformed `freeFrom` counts as open, so a content typo
    /// never locks a unit.
    public func isEarlyAccess(today: String) -> Bool {
        guard let freeFrom, Unit.isDay(freeFrom) else { return false }
        return today < freeFrom
    }

    // Days in content and `LocalDay` are Gregorian, whatever calendar the phone uses.

    /// `freeFrom` as a date at local midnight in `calendar`, for "Free on {date}".
    public func freeFromDate(calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        freeFrom.flatMap { Unit.date(fromDay: $0, calendar: calendar) }
    }

    /// A `YYYY-MM-DD` day at local midnight in `calendar`, or nil when it does not parse.
    public static func date(fromDay day: String, calendar: Calendar = Calendar(identifier: .gregorian)) -> Date? {
        guard isDay(day) else { return nil }
        let parts = day.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// The learner's local day as `YYYY-MM-DD`.
    public static func day(of date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func isDay(_ value: String) -> Bool {
        value.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil
    }
}
