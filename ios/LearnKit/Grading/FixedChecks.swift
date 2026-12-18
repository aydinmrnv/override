import Foundation
import Models

/// Deterministic checks on AI output text (docs/12-data-models.md, "Fixed checks"). A port of
/// `backend/supabase/functions/_shared/checks.ts`, rule for rule, so a cached or recorded answer
/// shows the same results on device as the backend computed. `FixedChecksTests` runs the same
/// cases as `checks_test.ts`.
public enum FixedChecks {
    /// Lines that start with `-`, `*`, `•`, `1.` or `1)` followed by a space and text.
    public static func countBullets(_ text: String) -> Int {
        lines(text).count { line in
            line.firstMatch(of: bullet) != nil
        }
    }

    public static func countWords(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    public static func countLines(_ text: String) -> Int {
        lines(text).count { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    public static func passes(_ check: FixedCheck, _ text: String) -> Bool {
        let lower = text.lowercased()
        switch check.kind {
        case .bulletCount: return inRange(countBullets(text), check)
        case .wordCount: return inRange(countWords(text), check)
        case .lineCount: return inRange(countLines(text), check)
        case .includesAll: return (check.values ?? []).allSatisfy { lower.contains($0.lowercased()) }
        case .includesAny: return (check.values ?? []).contains { lower.contains($0.lowercased()) }
        case .excludesAll: return (check.values ?? []).allSatisfy { !lower.contains($0.lowercased()) }
        case .matchesPattern:
            guard let pattern = check.pattern,
                  let regex = try? NSRegularExpression(pattern: pattern) else { return false }
            return regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        case .validJSON:
            guard let data = unfence(text).data(using: .utf8),
                  let value = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return false }
            guard let keys = check.requiredKeys else { return true }
            guard let object = value as? [String: Any] else { return false }
            return keys.allSatisfy { object[$0] != nil }
        case .endsWithQuestion:
            return text.trimmingCharacters(in: .whitespacesAndNewlines).hasSuffix("?")
        }
    }

    /// Every check, in order, with its id and label.
    public static func run(_ checks: [FixedCheck], on text: String) -> [RequirementResult] {
        checks.map { RequirementResult(id: $0.id, label: $0.label, passed: passes($0, text)) }
    }

    // MARK: Helpers

    nonisolated(unsafe) private static let bullet = /^\s*(?:[-*•]|\d+[.)])\s+\S/

    private static func lines(_ text: String) -> [Substring] {
        text.split(separator: "\n", omittingEmptySubsequences: false)
    }

    private static func inRange(_ n: Int, _ check: FixedCheck) -> Bool {
        if let equals = check.equals, n != equals { return false }
        if let min = check.min, n < min { return false }
        if let max = check.max, n > max { return false }
        return true
    }

    /// Strips one Markdown code fence around JSON, since models often add one.
    private static func unfence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = trimmed.wholeMatch(of: /```(?:json)?\s*\n([\s\S]*?)\n```/) {
            return String(match.1)
        }
        return trimmed
    }
}

/// One requirement's result on an answer ("3 bullet points: passed").
public struct RequirementResult: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let passed: Bool

    public init(id: String, label: String, passed: Bool) {
        self.id = id
        self.label = label
        self.passed = passed
    }
}

/// A Prompt Duel result (tier B): correct when every requirement passed. Never costs a heart.
public func promptDuelResult(stepId: String, results: [RequirementResult], betterPrompt: String?) -> AnswerResult {
    AnswerResult(
        exerciseId: stepId,
        isCorrect: !results.isEmpty && results.allSatisfy(\.passed),
        correctAnswer: .text(betterPrompt ?? ""),
        explanation: "",
        altExplanation: nil,
        tier: .liveChecks
    )
}
