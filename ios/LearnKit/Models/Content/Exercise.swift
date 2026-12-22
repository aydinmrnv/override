import Foundation

/// Any exercise this build can play, decoded by peeking at `type`.
///
/// Known but not yet playable types throw `ContentError.unsupportedExerciseType`, and types
/// this build has never heard of throw `ContentError.unknownExerciseType`. `ContentLibrary`
/// skips both with a logged warning.
public enum Exercise: Codable, Hashable, Sendable, Identifiable {
    case predictOutput(PredictOutput)
    case tapTheLine(TapTheLine)
    case multipleChoice(MultipleChoice)
    case fillBlank(FillBlank)
    case orderSteps(OrderSteps)
    case tapThePart(TapThePart)
    case pickBetterPrompt(PickBetterPrompt)
    case buildThePrompt(BuildThePrompt)
    case predictAISays(PredictAISays)
    case spotHallucination(SpotHallucination)
    case codeReview(CodeReview)
    case systemDesign(SystemDesign)
    case packContext(PackContext)
    case driveAgent(DriveAgent)
    case runQuery(RunQuery)

    public var id: String { item.id }
    public var type: ExerciseType { item.type }

    /// The shared envelope fields.
    public var item: any ExerciseItem {
        switch self {
        case .predictOutput(let item): item
        case .tapTheLine(let item): item
        case .multipleChoice(let item): item
        case .fillBlank(let item): item
        case .orderSteps(let item): item
        case .tapThePart(let item): item
        case .pickBetterPrompt(let item): item
        case .buildThePrompt(let item): item
        case .predictAISays(let item): item
        case .spotHallucination(let item): item
        case .codeReview(let item): item
        case .systemDesign(let item): item
        case .packContext(let item): item
        case .driveAgent(let item): item
        case .runQuery(let item): item
        }
    }

    private struct TypeProbe: Decodable {
        let id: String?
        let type: String
    }

    public init(from decoder: any Decoder) throws {
        let probe = try TypeProbe(from: decoder)
        guard let type = ExerciseType(rawValue: probe.type) else {
            throw ContentError.unknownExerciseType(id: probe.id, type: probe.type)
        }
        switch type {
        case .predictOutput: self = .predictOutput(try PredictOutput(from: decoder))
        case .tapTheLine: self = .tapTheLine(try TapTheLine(from: decoder))
        case .multipleChoice: self = .multipleChoice(try MultipleChoice(from: decoder))
        case .fillBlank: self = .fillBlank(try FillBlank(from: decoder))
        case .orderSteps: self = .orderSteps(try OrderSteps(from: decoder))
        case .tapThePart: self = .tapThePart(try TapThePart(from: decoder))
        case .pickBetterPrompt: self = .pickBetterPrompt(try PickBetterPrompt(from: decoder))
        case .buildThePrompt: self = .buildThePrompt(try BuildThePrompt(from: decoder))
        case .predictAISays: self = .predictAISays(try PredictAISays(from: decoder))
        case .spotHallucination: self = .spotHallucination(try SpotHallucination(from: decoder))
        case .codeReview: self = .codeReview(try CodeReview(from: decoder))
        case .systemDesign: self = .systemDesign(try SystemDesign(from: decoder))
        case .packContext: self = .packContext(try PackContext(from: decoder))
        case .driveAgent: self = .driveAgent(try DriveAgent(from: decoder))
        case .runQuery: self = .runQuery(try RunQuery(from: decoder))
        default: throw ContentError.unsupportedExerciseType(id: probe.id, type: type)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .predictOutput(let item): try item.encode(to: encoder)
        case .tapTheLine(let item): try item.encode(to: encoder)
        case .multipleChoice(let item): try item.encode(to: encoder)
        case .fillBlank(let item): try item.encode(to: encoder)
        case .orderSteps(let item): try item.encode(to: encoder)
        case .tapThePart(let item): try item.encode(to: encoder)
        case .pickBetterPrompt(let item): try item.encode(to: encoder)
        case .buildThePrompt(let item): try item.encode(to: encoder)
        case .predictAISays(let item): try item.encode(to: encoder)
        case .spotHallucination(let item): try item.encode(to: encoder)
        case .codeReview(let item): try item.encode(to: encoder)
        case .systemDesign(let item): try item.encode(to: encoder)
        case .packContext(let item): try item.encode(to: encoder)
        case .driveAgent(let item): try item.encode(to: encoder)
        case .runQuery(let item): try item.encode(to: encoder)
        }
    }
}

/// Content problems that are skipped (with a logged warning), never fatal.
public enum ContentError: Error, Equatable, CustomStringConvertible {
    case unknownExerciseType(id: String?, type: String)
    case unsupportedExerciseType(id: String?, type: ExerciseType)

    public var description: String {
        switch self {
        case .unknownExerciseType(let id, let type):
            "Unknown exercise type \"\(type)\" (\(id ?? "no id"))"
        case .unsupportedExerciseType(let id, let type):
            "Exercise type \"\(type.rawValue)\" is not playable in this build yet (\(id ?? "no id"))"
        }
    }
}
