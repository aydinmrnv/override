import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func review(_ verdict: CodeReviewPayload.Verdict, lines: [Int]) -> CodeReview {
    CodeReview(
        id: "cr_test",
        unitId: "u12",
        concepts: ["review"],
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        payload: CodeReviewPayload(
            prTitle: "Add total",
            prDescription: "Adds up the cart.",
            code: ["let total = 0;", "for (const p of prices) total += p;", "return total;"],
            verdict: verdict,
            problemLines: lines
        )
    )
}

struct CodeReviewGradingTests {
    @Test func rightVerdictAndLineIsCorrect() {
        let item = review(.bug, lines: [1])
        let result = grade(item, verdict: .bug, selectedLines: [1])
        #expect(result.isCorrect)
        #expect(result.tier == .fixedKey)
        #expect(result.correctAnswer == .text("Bug, line 2"))
    }

    @Test func rightVerdictWrongLineIsWrong() {
        #expect(!grade(review(.bug, lines: [1]), verdict: .bug, selectedLines: [2]).isCorrect)
        #expect(!grade(review(.bug, lines: [1]), verdict: .bug, selectedLines: [1, 2]).isCorrect)
        #expect(!grade(review(.bug, lines: [1]), verdict: .bug, selectedLines: []).isCorrect)
    }

    @Test func wrongVerdictRightLineIsWrong() {
        #expect(!grade(review(.security, lines: [0]), verdict: .bug, selectedLines: [0]).isCorrect)
    }

    /// A genuinely fine PR: only Approve is right, and no line is needed.
    @Test func fineCodeNeedsApprove() {
        let item = review(.approve, lines: [])
        #expect(grade(item, verdict: .approve, selectedLines: []).isCorrect)
        #expect(grade(item, verdict: .approve, selectedLines: [1]).isCorrect)
        for verdict in [CodeReviewPayload.Verdict.bug, .security, .overcomplicated] {
            #expect(!grade(item, verdict: verdict, selectedLines: [1]).isCorrect)
        }
        #expect(grade(item, verdict: .bug, selectedLines: [0]).correctAnswer == .text("Approve"))
    }

    @Test func approvingAProblemIsWrong() {
        #expect(!grade(review(.overcomplicated, lines: [0, 1]), verdict: .approve, selectedLines: []).isCorrect)
        #expect(grade(review(.overcomplicated, lines: [0, 1]), verdict: .overcomplicated, selectedLines: [0, 1]).correctAnswer
            == .text("Overcomplicated, lines 1, 2"))
    }

    @Test func codeReviewEarnsAIExerciseXP() {
        #expect(XPRules.exercise(.codeReview, isCorrect: true) == 15)
    }
}

struct CodeReviewDecodingTests {
    private func decode(_ payload: String) throws -> Exercise {
        let json = """
        { "id": "cr_u12_0001", "type": "codeReview", "unitId": "u12", "concepts": ["secrets"], "difficulty": 1,
          "language": "javascript", "explanation": "Keys belong on a server.", "payload": \(payload) }
        """
        return try ContentLibrary.decoder().decode(Exercise.self, from: Data(json.utf8))
    }

    @Test func decodesTheDocumentedShape() throws {
        let exercise = try decode(#"""
        { "prTitle": "Add API call for weather", "prDescription": "Works great!", "code": ["const key = 'x';", "fetch(url)"],
          "verdict": "security", "problemLines": [0] }
        """#)
        guard case .codeReview(let item) = exercise else {
            Issue.record("Expected a code review, got \(exercise)")
            return
        }
        #expect(item.payload.verdict == .security)
        #expect(item.payload.problemLines == [0])
        #expect(item.payload.fileName == nil)
    }

    @Test func approveNeedsNoLines() throws {
        let exercise = try decode(#"{ "prTitle": "t", "prDescription": "d", "code": ["a"], "verdict": "approve" }"#)
        #expect(exercise.type == .codeReview)
    }

    @Test func rejectsKeysThatCannotBeRight() {
        #expect(throws: (any Error).self) { try decode(#"{ "prTitle": "t", "prDescription": "d", "code": ["a"], "verdict": "bug", "problemLines": [] }"#) }
        #expect(throws: (any Error).self) { try decode(#"{ "prTitle": "t", "prDescription": "d", "code": ["a"], "verdict": "bug", "problemLines": [3] }"#) }
        #expect(throws: (any Error).self) { try decode(#"{ "prTitle": "t", "prDescription": "d", "code": ["a"], "verdict": "approve", "problemLines": [0] }"#) }
        #expect(throws: (any Error).self) { try decode(#"{ "prTitle": "t", "prDescription": "d", "code": ["a"], "verdict": "ship it", "problemLines": [] }"#) }
    }
}
