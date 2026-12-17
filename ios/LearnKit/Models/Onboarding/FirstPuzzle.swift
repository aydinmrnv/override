import Foundation

/// The bundled first puzzle of onboarding (docs/19-screens.md, S2): a very easy Spot the
/// Hallucination item in Find mode.
///
/// The JSON keys follow the `spotHallucination` payload in docs/12-data-models.md, so the same
/// file can move to that model once the Spot the Hallucination view ships (issue #22). It adds
/// `id`, `explanation`, and `ignoredSourceIds` (the source sentence the AI went against, which
/// the reveal highlights).
///
/// Verified by source in the exercise: `verificationProblems` must be empty (a test checks it).
public struct FirstPuzzle: Codable, Hashable, Sendable, Identifiable {
    /// A sentence of the source.
    public struct SourceSentence: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let text: String

        public init(id: String, text: String) {
            self.id = id
            self.text = text
        }
    }

    /// A claim in the AI's answer, tagged with the source sentences that support it.
    public struct Claim: Codable, Hashable, Sendable, Identifiable {
        public let id: String
        public let text: String
        /// Empty when nothing in the source supports the claim.
        public let supportedBy: [String]

        public init(id: String, text: String, supportedBy: [String]) {
            self.id = id
            self.text = text
            self.supportedBy = supportedBy
        }
    }

    /// The AI's lines around the puzzle.
    public struct AIVoice: Codable, Hashable, Sendable {
        /// Shown with the answer: "Trust me, it's all in there."
        public let claim: String
        /// Shown when the learner catches it.
        public let caughtLine: String

        public init(claim: String, caughtLine: String) {
            self.claim = claim
            self.caughtLine = caughtLine
        }
    }

    public let id: String
    /// What the learner asked the AI to do.
    public let task: String
    public let source: [SourceSentence]
    public let answer: [Claim]
    public let hasHallucination: Bool
    public let hallucinationSpanIds: [String]
    public let hallucinationType: String
    /// Source sentences the made-up claim goes against. Highlighted in the reveal.
    public let ignoredSourceIds: [String]
    public let explanation: String
    public let ai: AIVoice

    public init(
        id: String,
        task: String,
        source: [SourceSentence],
        answer: [Claim],
        hasHallucination: Bool,
        hallucinationSpanIds: [String],
        hallucinationType: String,
        ignoredSourceIds: [String],
        explanation: String,
        ai: AIVoice
    ) {
        self.id = id
        self.task = task
        self.source = source
        self.answer = answer
        self.hasHallucination = hasHallucination
        self.hallucinationSpanIds = hallucinationSpanIds
        self.hallucinationType = hallucinationType
        self.ignoredSourceIds = ignoredSourceIds
        self.explanation = explanation
        self.ai = ai
    }

    /// The bundled file name (without extension).
    public static let resourceName = "onboarding-first-puzzle"

    /// Loads the bundled puzzle. `nil` if it is missing, does not decode, or fails verification.
    public static func bundled(in bundle: Bundle = .main) -> FirstPuzzle? {
        guard
            let url = bundle.url(forResource: resourceName, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let puzzle = try? JSONDecoder().decode(FirstPuzzle.self, from: data),
            puzzle.verificationProblems.isEmpty
        else { return nil }
        return puzzle
    }

    /// Source-in-exercise checks (docs/12-data-models.md, spotHallucination). Empty when valid.
    public var verificationProblems: [String] {
        var problems: [String] = []
        let sourceIds = Set(source.map(\.id))
        let claimIds = Set(answer.map(\.id))
        let unsupported = Set(answer.filter { $0.supportedBy.isEmpty }.map(\.id))
        if sourceIds.count != source.count { problems.append("duplicate source ids") }
        if claimIds.count != answer.count { problems.append("duplicate claim ids") }
        if !sourceIds.isDisjoint(with: claimIds) { problems.append("source and claim ids overlap") }
        if answer.count < 2 { problems.append("needs at least 2 claims") }
        if unsupported != Set(hallucinationSpanIds) {
            problems.append("unsupported claims do not match hallucinationSpanIds")
        }
        if hasHallucination == hallucinationSpanIds.isEmpty {
            problems.append("hasHallucination does not match hallucinationSpanIds")
        }
        // The onboarding puzzle must be winnable by one tap: exactly one made-up claim.
        if hallucinationSpanIds.count != 1 { problems.append("needs exactly one made-up claim") }
        for claim in answer where !Set(claim.supportedBy).isSubset(of: sourceIds) {
            problems.append("claim \(claim.id) cites a missing source")
        }
        if !Set(ignoredSourceIds).isSubset(of: sourceIds) {
            problems.append("ignoredSourceIds cites a missing source")
        }
        return problems
    }
}
