import Foundation

/// A teach card (docs/05-exercise-types.md, Teach Card; docs/12-data-models.md, `teachCard`):
/// one short idea shown right before the exercises that use it. Never graded, no hearts, no XP.
///
/// Teach cards are stored like exercises (`type: "teachCard"`, id prefix `tc`) and referenced
/// from lessons with `{ "kind": "teachCard", "id": ... }`. They use the common envelope, but
/// the graded fields (`explanation`, `difficulty`) are left out because a teach card has no
/// answer to explain.
public struct TeachCard: Codable, Hashable, Sendable, Identifiable {
    /// Code examples on a teach card are tiny (docs/05-exercise-types.md).
    public static let maxCodeLines = 6

    public let id: String
    public let unitId: String
    public let concepts: [String]
    /// The language of `payload.code`. Plain text when missing.
    public let language: ExerciseLanguage?
    public let basedOn: [BasedOn]
    public let verification: Verification?
    public let payload: TeachCardPayload

    public var type: ExerciseType { .teachCard }

    public init(
        id: String,
        unitId: String,
        concepts: [String] = [],
        language: ExerciseLanguage? = nil,
        basedOn: [BasedOn] = [],
        verification: Verification? = nil,
        payload: TeachCardPayload
    ) {
        self.id = id
        self.unitId = unitId
        self.concepts = concepts
        self.language = language
        self.basedOn = basedOn
        self.verification = verification
        self.payload = payload
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, unitId, concepts, language, basedOn, verification, payload
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        guard type == ExerciseType.teachCard.rawValue else {
            throw DecodingError.dataCorruptedError(
                forKey: .type, in: container, debugDescription: "Expected type teachCard, found \(type)"
            )
        }
        id = try container.decode(String.self, forKey: .id)
        unitId = try container.decode(String.self, forKey: .unitId)
        concepts = try container.decodeIfPresent([String].self, forKey: .concepts) ?? []
        language = try container.decodeIfPresent(ExerciseLanguage.self, forKey: .language)
        basedOn = try container.decodeIfPresent([BasedOn].self, forKey: .basedOn) ?? []
        verification = try container.decodeIfPresent(Verification.self, forKey: .verification)
        payload = try container.decode(TeachCardPayload.self, forKey: .payload)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(unitId, forKey: .unitId)
        try container.encode(concepts, forKey: .concepts)
        try container.encodeIfPresent(language, forKey: .language)
        try container.encode(basedOn, forKey: .basedOn)
        try container.encodeIfPresent(verification, forKey: .verification)
        try container.encode(payload, forKey: .payload)
    }
}

/// `teachCard` payload (docs/12-data-models.md). Line indices are zero-based.
public struct TeachCardPayload: Codable, Hashable, Sendable {
    /// The title of the card's first page, and of every step without its own.
    public let title: String
    /// 2 to 3 short sentences.
    public let body: String
    /// Optional tiny example, at most `TeachCard.maxCodeLines` lines.
    public let code: [String]?
    /// Optional glossary term, underlined in `body`.
    public let glossaryTerm: String?
    /// Optional line of `code` to highlight (docs/19-screens.md, S14).
    public let highlightLine: Int?
    /// A worked example the learner taps through after the body. Empty when there is none.
    public let steps: [TeachStep]

    public init(
        title: String, body: String, code: [String]? = nil, glossaryTerm: String? = nil,
        highlightLine: Int? = nil, steps: [TeachStep] = []
    ) {
        self.title = title
        self.body = body
        self.code = code
        self.glossaryTerm = glossaryTerm
        self.highlightLine = highlightLine
        self.steps = steps
    }

    private enum CodingKeys: String, CodingKey { case title, body, code, glossaryTerm, highlightLine, steps }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        title = try container.decode(String.self, forKey: .title)
        body = try container.decode(String.self, forKey: .body)
        let code = try container.decodeIfPresent([String].self, forKey: .code)
        self.code = code?.isEmpty == true ? nil : code
        let term = try container.decodeIfPresent(String.self, forKey: .glossaryTerm)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        glossaryTerm = term?.isEmpty == true ? nil : term
        highlightLine = try container.decodeIfPresent(Int.self, forKey: .highlightLine)
        steps = try container.decodeIfPresent([TeachStep].self, forKey: .steps) ?? []

        if let problem = steps.lazy.compactMap(\.problem).first {
            throw DecodingError.dataCorruptedError(forKey: .steps, in: container, debugDescription: problem)
        }
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .title, in: container, debugDescription: "title is empty")
        }
        guard !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .body, in: container, debugDescription: "body is empty")
        }
        if let code = self.code, code.count > TeachCard.maxCodeLines {
            throw DecodingError.dataCorruptedError(
                forKey: .code, in: container,
                debugDescription: "code has \(code.count) lines, max \(TeachCard.maxCodeLines)"
            )
        }
        if let highlightLine, !(self.code ?? []).indices.contains(highlightLine) {
            throw DecodingError.dataCorruptedError(
                forKey: .highlightLine, in: container, debugDescription: "highlightLine must point at a line of code"
            )
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(title, forKey: .title)
        try container.encode(body, forKey: .body)
        try container.encodeIfPresent(code, forKey: .code)
        try container.encodeIfPresent(glossaryTerm, forKey: .glossaryTerm)
        try container.encodeIfPresent(highlightLine, forKey: .highlightLine)
        if !steps.isEmpty { try container.encode(steps, forKey: .steps) }
    }
}

/// One screen of a lesson: a teach card or an exercise, in the order the lesson lists them.
public enum LessonItem: Hashable, Sendable, Identifiable {
    case teachCard(TeachCard)
    case exercise(Exercise)
    /// A live AI step, with its saved version.
    case live(LiveStep)

    public var id: String {
        switch self {
        case .teachCard(let card): card.id
        case .exercise(let exercise): exercise.id
        case .live(let step): step.id
        }
    }

    /// Teach cards are never graded (no hearts, no XP).
    public var isGraded: Bool { teachCard == nil }

    /// Whether an answer with this exercise id belongs to this item: the exercise itself, or a
    /// live step or its saved version.
    public func accepts(answerFor exerciseId: String) -> Bool {
        switch self {
        case .teachCard: false
        case .exercise(let exercise): exercise.id == exerciseId
        case .live(let step): step.id == exerciseId || step.fallback?.id == exerciseId
        }
    }

    public var live: LiveStep? {
        if case .live(let step) = self { return step }
        return nil
    }

    public var exercise: Exercise? {
        if case .exercise(let exercise) = self { return exercise }
        return nil
    }

    public var teachCard: TeachCard? {
        if case .teachCard(let card) = self { return card }
        return nil
    }
}

/// An entry of an `exercises` array or folder: a teach card or a playable exercise.
public enum ContentItem: Decodable, Sendable {
    case teachCard(TeachCard)
    case exercise(Exercise)

    private struct TypeProbe: Decodable { let type: String }

    public init(from decoder: any Decoder) throws {
        if try TypeProbe(from: decoder).type == ExerciseType.teachCard.rawValue {
            self = .teachCard(try TeachCard(from: decoder))
        } else {
            self = .exercise(try Exercise(from: decoder))
        }
    }
}
