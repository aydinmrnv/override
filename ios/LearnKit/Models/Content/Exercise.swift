import Foundation

/// Any exercise this build can play, decoded by peeking at `type`.
///
/// Known but not yet playable types throw `ContentError.unsupportedExerciseType`, and types
/// this build has never heard of throw `ContentError.unknownExerciseType`. `ContentLibrary`
/// skips both with a logged warning.
public enum Exercise: Codable, Hashable, Sendable, Identifiable {
    case predictOutput(PredictOutput)
    case tapTheLine(TapTheLine)
    case sortIt(SortIt)
    case pickTheFile(PickTheFile)

    public var id: String { item.id }
    public var type: ExerciseType { item.type }

    /// The shared envelope fields.
    public var item: any ExerciseItem {
        switch self {
        case .predictOutput(let item): item
        case .tapTheLine(let item): item
        case .sortIt(let item): item
        case .pickTheFile(let item): item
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
        case .sortIt: self = .sortIt(try SortIt(from: decoder))
        case .pickTheFile: self = .pickTheFile(try PickTheFile(from: decoder))
        default: throw ContentError.unsupportedExerciseType(id: probe.id, type: type)
        }
    }

    public func encode(to encoder: any Encoder) throws {
        switch self {
        case .predictOutput(let item): try item.encode(to: encoder)
        case .tapTheLine(let item): try item.encode(to: encoder)
        case .sortIt(let item): try item.encode(to: encoder)
        case .pickTheFile(let item): try item.encode(to: encoder)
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
