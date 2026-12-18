import Foundation
import Models
import SwiftData

// SwiftData models for progress on this device (docs/10-ios-app.md, Persistence). Each row
// carries a `clientEventId` so the backend sync (M7) can upload it idempotently.

/// One completed lesson, replays and reviews included (`lesson_progress` in
/// docs/12-data-models.md). Leaving a lesson early saves nothing.
@Model
final class LessonCompletionRecord {
    var clientEventId: UUID
    var lessonId: String
    var completedAt: Date
    /// The learner's calendar day at completion ("2026-12-17"), fixed when saved.
    var day: String
    /// XP earned, already halved on a replay.
    var xp: Int
    /// Percent of graded answers that were right.
    var accuracy: Int
    /// Replay or review mode.
    var isReplay: Bool

    init(lessonId: String, completedAt: Date, day: LocalDay, xp: Int, accuracy: Int, isReplay: Bool) {
        self.clientEventId = UUID()
        self.lessonId = lessonId
        self.completedAt = completedAt
        self.day = day.description
        self.xp = xp
        self.accuracy = accuracy
        self.isReplay = isReplay
    }
}

/// One XP award (`xp_events` in docs/12-data-models.md). Total XP is the sum, never stored.
@Model
final class XPEventRecord {
    var clientEventId: UUID
    var amount: Int
    /// Why the XP was given, for example `lesson_complete`.
    var reason: String
    /// The lesson or item the XP came from.
    var refId: String?
    var createdAt: Date
    var day: String

    init(amount: Int, reason: String, refId: String?, createdAt: Date, day: LocalDay) {
        self.clientEventId = UUID()
        self.amount = amount
        self.reason = reason
        self.refId = refId
        self.createdAt = createdAt
        self.day = day.description
    }
}

/// A unit's checkpoint and test out (`unit_progress` in docs/12-data-models.md). One row per
/// unit whose checkpoint was passed. A test out keeps the lessons it marked complete here, so
/// they count as complete without a lesson completion (they earn no XP and no daily goal).
@Model
final class UnitProgressRecord {
    var clientEventId: UUID
    var unitId: String
    var checkpointLessonId: String
    var checkpointPassedAt: Date
    /// Passed while the checkpoint was ahead of the learner.
    var testedOut: Bool
    /// Lessons and earlier checkpoints the test out marked complete, earlier units included.
    var testedOutLessonIds: [String]

    init(unitId: String, checkpointLessonId: String, checkpointPassedAt: Date, testedOut: Bool, testedOutLessonIds: [String]) {
        self.clientEventId = UUID()
        self.unitId = unitId
        self.checkpointLessonId = checkpointLessonId
        self.checkpointPassedAt = checkpointPassedAt
        self.testedOut = testedOut
        self.testedOutLessonIds = testedOutLessonIds
    }
}

/// The streak, stored as one row holding the encoded `Streak` value (`streaks` in
/// docs/12-data-models.md). The rules live in `Streak`; this only keeps it across launches.
@Model
final class StreakRecord {
    var data: Data
    var updatedAt: Date

    init(streak: Streak, updatedAt: Date) {
        self.data = (try? JSONEncoder().encode(streak)) ?? Data()
        self.updatedAt = updatedAt
    }

    var streak: Streak {
        get { (try? JSONDecoder().decode(Streak.self, from: data)) ?? .empty }
        set { data = (try? JSONEncoder().encode(newValue)) ?? data }
    }
}

enum ProgressSchema {
    static let models: [any PersistentModel.Type] = [
        LessonCompletionRecord.self,
        XPEventRecord.self,
        StreakRecord.self,
        UnitProgressRecord.self,
    ]

    /// The app's progress database. `inMemory` for previews and tests; `url` for a test that
    /// reopens the same file to check that progress survives a relaunch.
    static func container(inMemory: Bool = false, url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration(schema: schema, url: url)
        } else {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        }
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
