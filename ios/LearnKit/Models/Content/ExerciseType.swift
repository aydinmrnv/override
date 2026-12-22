import Foundation

/// Every exercise `type` in docs/05-exercise-types.md and docs/18-lesson-plan.md.
///
/// Knowing a type does not mean this build can play it: see `Exercise` for the playable ones.
public enum ExerciseType: String, Codable, Hashable, Sendable, CaseIterable {
    case teachCard
    case predictOutput
    case tapTheLine
    case fillBlank
    case orderSteps
    case multipleChoice
    case pickBetterPrompt
    case spotTheBug
    case codeReview
    case handFix
    case promptDuel
    case buildChallenge
    case teachItBack
    case codeXray
    case tapThePart
    case buildThePrompt
    case predictAISays
    case spotHallucination
    case systemDesign
    case packContext
    case driveAgent
    case runQuery
}

/// The language an exercise's code is written in (`language` in the envelope).
///
/// A struct rather than an enum so a language this build doesn't know still decodes
/// (it renders as plain text).
public struct ExerciseLanguage: RawRepresentable, Codable, Hashable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    public static let javascript = ExerciseLanguage(rawValue: "javascript")
    public static let html = ExerciseLanguage(rawValue: "html")
    public static let css = ExerciseLanguage(rawValue: "css")
    public static let python = ExerciseLanguage(rawValue: "python")
    /// Text-only items (prompts, AI answers) have no `language`; they decode as this.
    public static let text = ExerciseLanguage(rawValue: "text")
}
