import Foundation

/// A unit of the path (docs/12-data-models.md, Unit). Ids are `u01` to `u12`.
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
    /// Unit ids this unit builds on, in the order to suggest them (unit graph, docs/04-curriculum.md).
    /// Used for the struggling suggestion, never as a lock. Missing in older packs: empty.
    public let prerequisites: [String]
    /// Learner profiles that get this unit offered as a quick check. Missing in older packs: empty.
    /// Profile values this build doesn't know are left out.
    public let skippableBy: [LearnerProfile]

    public init(
        id: String,
        trackId: String? = nil,
        title: String,
        concepts: [String],
        basedOn: [BasedOn],
        lessonIds: [String],
        checkpointLessonId: String? = nil,
        bossLessonId: String? = nil,
        prerequisites: [String] = [],
        skippableBy: [LearnerProfile] = []
    ) {
        self.id = id
        self.trackId = trackId
        self.title = title
        self.concepts = concepts
        self.basedOn = basedOn
        self.lessonIds = lessonIds
        self.checkpointLessonId = checkpointLessonId
        self.bossLessonId = bossLessonId
        self.prerequisites = prerequisites
        self.skippableBy = skippableBy
    }

    private enum CodingKeys: String, CodingKey {
        case id, trackId, title, concepts, basedOn, lessonIds, checkpointLessonId, bossLessonId
        case prerequisites, skippableBy
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        trackId = try container.decodeIfPresent(String.self, forKey: .trackId)
        title = try container.decode(String.self, forKey: .title)
        concepts = try container.decode([String].self, forKey: .concepts)
        basedOn = try container.decode([BasedOn].self, forKey: .basedOn)
        lessonIds = try container.decode([String].self, forKey: .lessonIds)
        checkpointLessonId = try container.decodeIfPresent(String.self, forKey: .checkpointLessonId)
        bossLessonId = try container.decodeIfPresent(String.self, forKey: .bossLessonId)
        prerequisites = try container.decodeIfPresent([String].self, forKey: .prerequisites) ?? []
        let profiles = try container.decodeIfPresent([String].self, forKey: .skippableBy) ?? []
        skippableBy = profiles.compactMap(LearnerProfile.init(rawValue:))
    }
}
