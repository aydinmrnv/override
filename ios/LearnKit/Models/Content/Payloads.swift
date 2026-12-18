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

/// A Code Review item (AI for Coding only).
public typealias CodeReview = ExerciseEnvelope<CodeReviewPayload>

/// `codeReview` payload (docs/12-data-models.md): the AI's "pull request" and the verified
/// verdict. Line indices are zero-based. Verified by code execution in the pipeline.
public struct CodeReviewPayload: ExercisePayload {
    public static let exerciseType = ExerciseType.codeReview

    /// The four verdicts, in the order the grid shows them (S23).
    public enum Verdict: String, Codable, Hashable, Sendable, CaseIterable {
        case approve, bug, security, overcomplicated

        /// Every verdict but Approve points at a problem line.
        public var needsLine: Bool { self != .approve }
    }

    public let prTitle: String
    public let prDescription: String
    /// Shown above the code ("weather.js"). Optional.
    public let fileName: String?
    public let code: [String]
    public let verdict: Verdict
    /// The problem lines. Empty for Approve.
    public let problemLines: [Int]

    public init(
        prTitle: String,
        prDescription: String,
        fileName: String? = nil,
        code: [String],
        verdict: Verdict,
        problemLines: [Int]
    ) {
        self.prTitle = prTitle
        self.prDescription = prDescription
        self.fileName = fileName
        self.code = code
        self.verdict = verdict
        self.problemLines = problemLines
    }

    private enum CodingKeys: String, CodingKey { case prTitle, prDescription, fileName, code, verdict, problemLines }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        prTitle = try container.decode(String.self, forKey: .prTitle)
        prDescription = try container.decode(String.self, forKey: .prDescription)
        fileName = try container.decodeIfPresent(String.self, forKey: .fileName)
        code = try container.decode([String].self, forKey: .code)
        verdict = try container.decode(Verdict.self, forKey: .verdict)
        problemLines = try container.decodeIfPresent([Int].self, forKey: .problemLines) ?? []
        guard !code.isEmpty else {
            throw DecodingError.dataCorruptedError(forKey: .code, in: container, debugDescription: "code is empty")
        }
        guard problemLines.allSatisfy(code.indices.contains) else {
            throw DecodingError.dataCorruptedError(
                forKey: .problemLines, in: container, debugDescription: "problemLines must point at lines of code"
            )
        }
        guard verdict.needsLine != problemLines.isEmpty else {
            throw DecodingError.dataCorruptedError(
                forKey: .problemLines, in: container,
                debugDescription: verdict.needsLine ? "a \(verdict.rawValue) verdict needs a problem line" : "approve has no problem lines"
            )
        }
    }
}
