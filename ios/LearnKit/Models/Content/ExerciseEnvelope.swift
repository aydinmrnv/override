import Foundation

/// A type-specific payload (docs/12-data-models.md, Payloads by type).
public protocol ExercisePayload: Codable, Hashable, Sendable {
    /// The envelope `type` this payload belongs to.
    static var exerciseType: ExerciseType { get }
}

/// What every exercise view and grading function can rely on (docs/10-ios-app.md).
public protocol ExerciseItem: Identifiable, Hashable, Sendable where ID == String {
    var type: ExerciseType { get }
    /// Concept ids the item tests (for example `variables`).
    var concepts: [String] { get }
    /// `nil` for types with no code (`sortIt`, `pickTheFile`).
    var language: ExerciseLanguage? { get }
    var explanation: String { get }
    var altExplanation: String? { get }
    var basedOn: [BasedOn] { get }
}

/// The common exercise envelope (docs/12-data-models.md), generic over its payload.
///
/// Decoding fails if the JSON `type` doesn't match the payload, so a `PredictOutput`
/// always holds a Predict the Output item.
public struct ExerciseEnvelope<Payload: ExercisePayload>: ExerciseItem, Codable {
    public let id: String
    public let type: ExerciseType
    public let unitId: String
    public let concepts: [String]
    public let difficulty: Int
    /// The language of the item's code. `nil` for types with no code (docs/12-data-models.md).
    public let language: ExerciseLanguage?
    public let basedOn: [BasedOn]
    public let explanation: String
    public let altExplanation: String?
    public let verification: Verification?
    /// Owner review stamp written by the pipeline's review tool.
    public let reviewedBy: String?
    public let reviewedAt: String?
    public let payload: Payload

    public init(
        id: String,
        unitId: String,
        concepts: [String],
        difficulty: Int,
        language: ExerciseLanguage? = nil,
        basedOn: [BasedOn] = [],
        explanation: String,
        altExplanation: String? = nil,
        verification: Verification? = nil,
        reviewedBy: String? = nil,
        reviewedAt: String? = nil,
        payload: Payload
    ) {
        self.id = id
        self.type = Payload.exerciseType
        self.unitId = unitId
        self.concepts = concepts
        self.difficulty = difficulty
        self.language = language
        self.basedOn = basedOn
        self.explanation = explanation
        self.altExplanation = altExplanation
        self.verification = verification
        self.reviewedBy = reviewedBy
        self.reviewedAt = reviewedAt
        self.payload = payload
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, unitId, concepts, difficulty, language, basedOn
        case explanation, altExplanation, verification, reviewedBy, reviewedAt, payload
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(ExerciseType.self, forKey: .type)
        guard type == Payload.exerciseType else {
            throw DecodingError.dataCorruptedError(
                forKey: .type, in: container,
                debugDescription: "Expected type \(Payload.exerciseType.rawValue), found \(type.rawValue)"
            )
        }
        id = try container.decode(String.self, forKey: .id)
        unitId = try container.decode(String.self, forKey: .unitId)
        concepts = try container.decode([String].self, forKey: .concepts)
        difficulty = try container.decode(Int.self, forKey: .difficulty)
        language = try container.decodeIfPresent(ExerciseLanguage.self, forKey: .language)
        basedOn = try container.decodeIfPresent([BasedOn].self, forKey: .basedOn) ?? []
        explanation = try container.decode(String.self, forKey: .explanation)
        altExplanation = try container.decodeIfPresent(String.self, forKey: .altExplanation)
        verification = try container.decodeIfPresent(Verification.self, forKey: .verification)
        reviewedBy = try container.decodeIfPresent(String.self, forKey: .reviewedBy)
        reviewedAt = try container.decodeIfPresent(String.self, forKey: .reviewedAt)
        payload = try container.decode(Payload.self, forKey: .payload)
    }
}
