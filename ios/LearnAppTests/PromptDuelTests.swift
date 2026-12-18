import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func check(_ kind: FixedCheck.Kind, id: String = "r1", equals: Int? = nil, min: Int? = nil, max: Int? = nil,
                   values: [String]? = nil, pattern: String? = nil, requiredKeys: [String]? = nil) -> FixedCheck {
    FixedCheck(id: id, label: "x", kind: kind, equals: equals, min: min, max: max, values: values, pattern: pattern, requiredKeys: requiredKeys)
}

/// The same cases as `backend/supabase/functions/_shared/checks_test.ts`, so the device and the
/// backend agree on every result.
struct FixedChecksTests {
    @Test func countsBulletsWordsAndLinesLikeTheBackend() {
        let text = "- one\n* two\n• three\n1. four\n2) five\nnot a bullet\n-no space"
        #expect(FixedChecks.countBullets(text) == 5)
        #expect(FixedChecks.countWords("  three  little\nwords ") == 3)
        #expect(FixedChecks.passes(check(.lineCount, min: 2, max: 2), "a\n\n b \n"))
    }

    @Test func rangeChecksHonourEqualsMinAndMax() {
        let three = "- a\n- b\n- c"
        #expect(FixedChecks.passes(check(.bulletCount, equals: 3), three))
        #expect(!FixedChecks.passes(check(.bulletCount, equals: 2), three))
        #expect(!FixedChecks.passes(check(.wordCount, max: 5), "one two three four five six"))
        #expect(FixedChecks.passes(check(.wordCount, min: 2), "one two"))
    }

    @Test func textChecksAreCaseInsensitive() {
        let text = "Photos are due Friday, March 6."
        #expect(FixedChecks.passes(check(.includesAll, values: ["photos", "MARCH 6"]), text))
        #expect(FixedChecks.passes(check(.includesAny, values: ["monday", "friday"]), text))
        #expect(FixedChecks.passes(check(.excludesAll, values: ["password"]), text))
        #expect(!FixedChecks.passes(check(.excludesAll, values: ["due"]), text))
        #expect(FixedChecks.passes(check(.matchesPattern, pattern: "March \\d+"), text))
        #expect(FixedChecks.passes(check(.endsWithQuestion), "Is it Friday? "))
    }

    @Test func validJSONAcceptsOneFenceAndChecksRequiredKeys() {
        let c = check(.validJSON, requiredKeys: ["name"])
        #expect(FixedChecks.passes(c, "```json\n{\"name\": \"Ada\"}\n```"))
        #expect(!FixedChecks.passes(c, "{\"other\": 1}"))
        #expect(!FixedChecks.passes(c, "[1, 2]"))
        #expect(!FixedChecks.passes(check(.validJSON), "not json"))
    }

    @Test func runKeepsIdsAndLabelsInOrder() {
        let checks = [check(.bulletCount, equals: 1), check(.endsWithQuestion, id: "r2")]
        #expect(FixedChecks.run(checks, on: "- only?") == [
            RequirementResult(id: "r1", label: "x", passed: true),
            RequirementResult(id: "r2", label: "x", passed: true),
        ])
    }

    /// The bundled sample goal: its reference-style answer passes, a rambling one does not.
    @Test func sampleGoalChecks() throws {
        let goal = try #require(LiveContent.bundled().promptDuelGoal(id: "goal_email_bullets"))
        let good = "- Final photos due Friday, March 6.\n- Dana shares the product list today.\n- Price changes to Sam by Wednesday."
        #expect(FixedChecks.run(goal.requirements, on: good).allSatisfy(\.passed))
        let weak = "The printer moved the proof date and photos are due soon."
        #expect(!FixedChecks.run(goal.requirements, on: weak).allSatisfy(\.passed))
    }
}

struct PromptDuelResponseTests {
    @Test func decodesTheBackendShape() throws {
        let json = """
        { "answer": "- a\\n- b\\n- c", "requirementResults": [ { "id": "r1", "label": "3 bullet points", "passed": true } ],
          "promptScore": null, "missingIdeas": [], "betterPrompt": null, "promptVersion": "prompt-duel.v2", "sparksRemaining": 7 }
        """
        let response = try JSONDecoder().decode(PromptDuelResponse.self, from: Data(json.utf8))
        #expect(response.promptScore == nil)
        #expect(response.betterPrompt == nil)
        #expect(response.requirementResults.first?.passed == true)
        #expect(response.sparksRemaining == 7)
    }

    @Test func requestEncodesTheBackendFieldNames() throws {
        let data = try JSONEncoder().encode(PromptDuelRequest(goalId: "goal_email_bullets", prompt: "Summarize"))
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
        #expect(object == ["goalId": "goal_email_bullets", "prompt": "Summarize"])
    }

    @MainActor
    @Test func missingServerResultsAreCheckedOnDevice() {
        let goal = LivePreviewData.promptDuel
        let response = PromptDuelResponse(
            answer: "- one\n- two\n- three, due Friday",
            requirementResults: [RequirementResult(id: "r1", label: "3 bullet points", passed: false)],
            promptScore: 2, missingIdeas: [], betterPrompt: nil, promptVersion: "v", sparksRemaining: 1
        )
        let results = PromptDuelView.results(for: goal, response: response)
        #expect(results.map(\.id) == ["r1", "r2", "r3"])
        // The backend's result wins; the others run the same checks on device.
        #expect(results.map(\.passed) == [false, true, true])
    }

    @Test func resultAndXP() {
        let all = [RequirementResult(id: "r1", label: "a", passed: true), RequirementResult(id: "r2", label: "b", passed: true)]
        let result = promptDuelResult(stepId: "live.promptDuel.g", results: all, betterPrompt: "Better")
        #expect(result.isCorrect)
        #expect(result.tier == .liveChecks)
        #expect(!result.tier.wrongAnswerCostsHeart)
        #expect(!promptDuelResult(stepId: "s", results: [all[0], RequirementResult(id: "r3", label: "c", passed: false)], betterPrompt: nil).isCorrect)
        #expect(XPRules.promptDuel(requirementsPassed: 0) == 10)
        #expect(XPRules.promptDuel(requirementsPassed: 3) == 16)
        #expect(XPRules.promptDuel(requirementsPassed: 9) == 20)
    }

    @Test func promptDuelRefBecomesALiveStep() throws {
        var library = ContentLibrary.load(from: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appending(path: "content"))
        library.liveContent = try JSONDecoder().decode(LiveContent.self, from: Data(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().appending(path: "LearnApp/Resources/live-content.json")))
        let lesson = Lesson(id: "u03-test", unitId: "u03", title: "Test", step: .directAI, estimatedMinutes: 3,
                            exercises: [.live(.init(type: "promptDuel", goalId: "goal_email_bullets", fallbackId: "mc_u01_0001"))])
        guard case .live(let step) = library.playableItems(in: lesson).first else {
            Issue.record("Expected a live Prompt Duel step")
            return
        }
        #expect(step.exerciseType == .promptDuel)
        #expect(step.id == "live.promptDuel.goal_email_bullets")
    }
}
