import Foundation

/// A unit of the path (docs/12-data-models.md, Unit). Ids are `u01` to `u11`.
public struct Unit: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    /// Present in the older track-based examples. Launch units have no track.
    public let trackId: String?
    public let title: String
    public let concepts: [String]
    public let basedOn: [BasedOn]
    public let lessonIds: [String]
    public let checkpointLessonId: String?
    /// The unit's boss level (`u01-boss`), from docs/18-lesson-plan.md.
    public let bossLessonId: String?

    public init(
        id: String,
        trackId: String? = nil,
        title: String,
        concepts: [String],
        basedOn: [BasedOn],
        lessonIds: [String],
        checkpointLessonId: String? = nil,
        bossLessonId: String? = nil
    ) {
        self.id = id
        self.trackId = trackId
        self.title = title
        self.concepts = concepts
        self.basedOn = basedOn
        self.lessonIds = lessonIds
        self.checkpointLessonId = checkpointLessonId
        self.bossLessonId = bossLessonId
    }
}
