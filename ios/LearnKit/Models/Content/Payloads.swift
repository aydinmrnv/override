import Foundation

/// A Predict the Output item.
public typealias PredictOutput = ExerciseEnvelope<PredictOutputPayload>
/// A Tap the Line item.
public typealias TapTheLine = ExerciseEnvelope<TapTheLinePayload>

/// `predictOutput` payload. The answer is the real output, verified by running the code.
public struct PredictOutputPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.predictOutput

    public let code: [String]
    /// 3 to 4 outputs. Multi-line outputs use `\n`.
    public let options: [String]
    public let answerIndex: Int

    public init(code: [String], options: [String], answerIndex: Int) {
        self.code = code
        self.options = options
        self.answerIndex = answerIndex
    }

    private enum CodingKeys: String, CodingKey { case code, options, answerIndex }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decode([String].self, forKey: .code)
        options = try container.decode([String].self, forKey: .options)
        answerIndex = try container.decode(Int.self, forKey: .answerIndex)
        guard !code.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .code, in: container, debugDescription: "code is empty")
        }
        guard options.count >= 2 else {
            throw DecodingError.dataCorruptedError(forKey: .options, in: container, debugDescription: "needs at least 2 options")
        }
        guard options.indices.contains(answerIndex) else {
            throw DecodingError.dataCorruptedError(
                forKey: .answerIndex, in: container, debugDescription: "answerIndex \(answerIndex) is not an option"
            )
        }
    }
}

/// `tapTheLine` payload. Line indices are zero-based.
public struct TapTheLinePayload: ExercisePayload {
    public static let exerciseType = ExerciseType.tapTheLine

    public let prompt: String
    public let code: [String]
    public let answerLines: [Int]

    public init(prompt: String, code: [String], answerLines: [Int]) {
        self.prompt = prompt
        self.code = code
        self.answerLines = answerLines
    }

    private enum CodingKeys: String, CodingKey { case prompt, code, answerLines }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        prompt = try container.decode(String.self, forKey: .prompt)
        code = try container.decode([String].self, forKey: .code)
        answerLines = try container.decode([Int].self, forKey: .answerLines)
        guard !answerLines.isEmpty, answerLines.allSatisfy(code.indices.contains) else {
            throw DecodingError.dataCorruptedError(
                forKey: .answerLines, in: container, debugDescription: "answerLines must point at lines of code"
            )
        }
        guard Set(answerLines).count == answerLines.count else {
            throw DecodingError.dataCorruptedError(forKey: .answerLines, in: container, debugDescription: "answerLines repeat")
        }
    }

    /// More than one correct line means the learner can select several.
    public var allowsMultipleSelection: Bool { answerLines.count > 1 }
}
