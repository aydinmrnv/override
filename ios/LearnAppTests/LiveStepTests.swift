import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private let repoRoot = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()   // LearnAppTests
    .deletingLastPathComponent()   // ios
    .deletingLastPathComponent()   // repo root

private let backendLive = repoRoot.appending(path: "backend/supabase/functions/_shared/content/live.json")
private let appLive = repoRoot.appending(path: "ios/LearnApp/Resources/live-content.json")

private func multipleChoice(_ id: String) -> Exercise {
    .multipleChoice(MultipleChoice(
        id: id,
        unitId: "u01",
        concepts: ["context"],
        difficulty: 1,
        language: .text,
        explanation: "Because.",
        payload: MultipleChoicePayload(prompt: "Why?", options: ["Right", "Wrong"], answerIndex: 0)
    ))
}

private let rubricItem = RubricItem(
    id: "tib_test",
    question: "Why?",
    referenceExplanation: "Because the model only has the prompt.",
    keyIdeas: ["only has the prompt"],
    misconceptions: ["it is lazy"],
    fallbackId: "mc_test"
)

struct LiveContentTests {
    /// The app grades nothing live itself, but it shows the same definitions the backend grades
    /// against, so its copy must never drift.
    @Test func appCopyMatchesTheBackend() throws {
        #expect(try Data(contentsOf: appLive) == Data(contentsOf: backendLive),
                "Copy backend/supabase/functions/_shared/content/live.json to ios/LearnApp/Resources/live-content.json")
    }

    @Test func bundledCopyDecodes() throws {
        // The ids change as the pipeline publishes live definitions, so only the shape is checked.
        let content = try JSONDecoder().decode(LiveContent.self, from: Data(contentsOf: appLive))
        #expect(content.formatVersion == 1)
        for item in content.teachItBack + content.explain {
            #expect(!item.keyIdeas.isEmpty, "\(item.id) has no key ideas")
        }
        for goal in content.promptDuel {
            #expect(!goal.requirements.isEmpty, "\(goal.id) has no requirements")
        }
    }

    @Test func appBundleHasTheLiveContent() {
        #expect(LiveContent.bundled() != .empty, "live-content.json is missing from the app bundle")
    }
}

struct LiveResponseTests {
    @Test func rubricResponseDecodes() throws {
        let json = """
        { "result": "partial", "missingIdea": "only has the prompt", "correction": "Say where its knowledge comes from.",
          "referenceExplanation": "Because the model only has the prompt.", "promptVersion": "teach-back.v1", "sparksRemaining": 4 }
        """
        let response = try JSONDecoder().decode(RubricResponse.self, from: Data(json.utf8))
        #expect(response.result == .partial)
        #expect(response.missingIdea == "only has the prompt")
        #expect(response.sparksRemaining == 4)
    }

    @Test func passHasNoMissingIdeaOrReference() throws {
        let json = #"{ "result": "pass", "missingIdea": null, "correction": "Clear.", "referenceExplanation": null, "promptVersion": "v", "sparksRemaining": 0 }"#
        let response = try JSONDecoder().decode(RubricResponse.self, from: Data(json.utf8))
        #expect(response.result == .pass)
        #expect(response.missingIdea == nil)
        #expect(response.referenceExplanation == nil)
    }

    @Test func requestEncodesTheBackendFieldNames() throws {
        let data = try JSONEncoder().encode(TeachItBackRequest(exerciseId: "tib_u01_0001", answer: "It only has the prompt."))
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
        #expect(object == ["exerciseId": "tib_u01_0001", "answer": "It only has the prompt."])
    }

    @Test func rubricResultNeverCostsAHeart() {
        for outcome in [XPRules.ExplainOutcome.pass, .partial, .fail] {
            let result = rubricResult(stepId: "s", outcome: outcome, correction: "c", reference: "r")
            #expect(result.isCorrect == (outcome == .pass))
            #expect(result.tier == .rubric)
            #expect(!result.tier.wrongAnswerCostsHeart)
            #expect(result.correctAnswer == .text("r"))
        }
        #expect(XPRules.explain(.pass) == 15)
        #expect(XPRules.explain(.partial) == 5)
        #expect(XPRules.explain(.fail) == 0)
    }
}

struct LiveRulesTests {
    @Test func startModes() {
        #expect(LiveRules.start(isConfigured: false, isOnline: true, balance: 10, cost: 1) == .fallback(.unavailable))
        #expect(LiveRules.start(isConfigured: true, isOnline: false, balance: 10, cost: 1) == .fallback(.offline))
        #expect(LiveRules.start(isConfigured: true, isOnline: true, balance: 0, cost: 1) == .outOfSparks)
        #expect(LiveRules.start(isConfigured: true, isOnline: true, balance: 1, cost: 1) == .live)
        // An unknown balance lets the server's gate decide.
        #expect(LiveRules.start(isConfigured: true, isOnline: true, balance: nil, cost: 1) == .live)
    }

    @Test(arguments: [
        ("OUT_OF_SPARKS", LiveFailureOutcome.outOfSparks),
        ("DAILY_CAP_REACHED", .fallback(.resting)),
        ("AI_UNAVAILABLE", .fallback(.tripped)),
        ("AI_INVALID_OUTPUT", .fallback(.tripped)),
        ("RATE_LIMITED", .fallback(.tripped)),
        ("NOT_FOUND", .fallback(.tripped)),
        ("UNAUTHORIZED", .fallback(.unavailable)),
    ])
    func errorCodes(code: String, outcome: LiveFailureOutcome) {
        #expect(LiveRules.outcome(forErrorCode: code) == outcome)
    }

    @Test func transportFailures() {
        #expect(LiveAIFailure(APIError.network).outcome == .fallback(.offline))
        #expect(LiveAIFailure(APIError.timeout).outcome == .fallback(.tripped))
        #expect(LiveAIFailure(APIError.invalidResponse).outcome == .fallback(.tripped))
        #expect(LiveAIFailure(APIError.server(status: 402, code: "OUT_OF_SPARKS")).outcome == .outOfSparks)
        #expect(LiveAIFailure(URLError(.notConnectedToInternet)).outcome == .fallback(.offline))
    }

    @MainActor
    @Test func serviceReportsFailures() async {
        let service = LiveAIService(api: StubLiveAIAPI(failure: .server(status: 429, code: "DAILY_CAP_REACHED")))
        do {
            _ = try await service.teachBack(exerciseId: "tib", answer: "a")
            Issue.record("Expected a failure")
        } catch {
            #expect(error.outcome == .fallback(.resting))
        }
        let unconfigured = LiveAIService()
        #expect(!unconfigured.isConfigured)
        do {
            _ = try await unconfigured.teachBack(exerciseId: "tib", answer: "a")
            Issue.record("Expected a failure")
        } catch {
            #expect(error.outcome == .fallback(.unavailable))
        }
    }

    @MainActor
    @Test func serviceReturnsTheGradedAnswer() async throws {
        let service = LiveAIService(api: StubLiveAIAPI())
        let response = try await service.teachBack(exerciseId: "tib", answer: "a")
        #expect(response.result == .pass)
    }
}

struct LiveLessonItemTests {
    private func library() -> ContentLibrary {
        var library = ContentLibrary.load(from: repoRoot.appending(path: "content"))
        library.liveContent = LiveContent(teachItBack: [rubricItem])
        return library
    }

    private func lesson(_ ref: LessonExerciseRef) -> Lesson {
        Lesson(id: "u01-test", unitId: "u01", title: "Test", step: .learnIdea, estimatedMinutes: 3, exercises: [ref])
    }

    @Test func teachItBackRefBecomesALiveStepWithItsFallback() {
        let items = library().playableItems(in: lesson(.live(.init(type: "teachItBack", exerciseId: "tib_test", fallbackId: "mc_s01_0001"))))
        guard case .live(let step) = items.first else {
            Issue.record("Expected a live step, got \(items)")
            return
        }
        #expect(step.kind == .teachItBack(rubricItem))
        #expect(step.fallback?.id == "mc_s01_0001")
        #expect(step.sparkCost == 1)
        #expect(items.first?.isGraded == true)
    }

    @Test func unknownDefinitionPlaysTheFallback() {
        let items = library().playableItems(in: lesson(.live(.init(type: "teachItBack", exerciseId: "tib_missing", fallbackId: "mc_s01_0001"))))
        #expect(items.map(\.id) == ["mc_s01_0001"])
        #expect(items.first?.exercise != nil)
    }

    @Test func missingFallbackSkipsTheStep() {
        let items = library().playableItems(in: lesson(.live(.init(type: "teachItBack", exerciseId: "tib_test", fallbackId: "mc_missing"))))
        #expect(items.isEmpty)
    }

    @Test func liveRefDecodesItsIdField() throws {
        let json = #"{ "kind": "live", "type": "teachItBack", "exerciseId": "tib_u01_0001", "fallbackId": "mc_s01_0001" }"#
        let ref = try JSONDecoder().decode(LessonExerciseRef.self, from: Data(json.utf8))
        #expect(ref == .live(.init(type: "teachItBack", exerciseId: "tib_u01_0001", fallbackId: "mc_s01_0001")))
    }
}

@MainActor
struct LiveSessionTests {
    private func makeSession(hearts: Int = 1) -> (LessonSession, LiveStep) {
        let step = LiveStep(kind: .teachItBack(rubricItem), fallback: multipleChoice("mc_test"))
        let lesson = Lesson(id: "u01-test", unitId: "u01", title: "Test", step: .learnIdea, estimatedMinutes: 3, exercises: [])
        return (LessonSession(lesson: lesson, items: [.live(step), .exercise(multipleChoice("mc_next"))], hearts: hearts), step)
    }

    @Test func liveResultRecordsItsXPAndKeepsHearts() {
        let (session, step) = makeSession()
        #expect(session.questionCount == 2)
        session.record(rubricResult(stepId: step.id, outcome: .partial, correction: "c", reference: "r"), xp: XPRules.explain(.partial))
        #expect(session.hearts == 1)
        #expect(session.exerciseXP == [5])
        #expect(session.currentResult?.tier == .rubric)
        session.advance()
        #expect(session.currentStep?.exercise?.id == "mc_next")
    }

    @Test func savedVersionFollowsItsFixedKey() {
        let (session, _) = makeSession()
        guard case .multipleChoice(let fallback) = multipleChoice("mc_test") else { return }
        session.record(grade(fallback, answerIndex: 1), xp: 0)
        #expect(session.hearts == 0)
        #expect(session.currentResult?.tier == .fixedKey)
    }

    @Test func answersForOtherStepsAreIgnored() {
        let (session, _) = makeSession()
        session.record(rubricResult(stepId: "live.teachItBack.other", outcome: .pass, correction: "c", reference: "r"), xp: 15)
        #expect(session.answers.isEmpty)
        #expect(session.phase == .answering)
    }
}

struct ExplainStepTests {
    private let explainItem = RubricItem(
        id: "sth_s05_0001",
        question: "Why is that claim a hallucination?",
        referenceExplanation: "The source never says it.",
        keyIdeas: ["the source never says it"],
        misconceptions: ["it is rounded wrong", "it misread the date", "a third one"],
        fallbackId: "unused"
    )

    private func lesson(explain: Bool) -> Lesson {
        Lesson(id: "s05-test", unitId: "s05", title: "Test", step: .checkAI, estimatedMinutes: 3,
               exercises: [.staticExercise(id: "sth_s05_0001", explain: explain)])
    }

    private func library() -> ContentLibrary {
        var library = ContentLibrary.load(from: repoRoot.appending(path: "content"))
        library.liveContent = LiveContent(explain: [explainItem])
        return library
    }

    @Test func explainRefAddsTheLiveStepAfterTheItem() {
        let items = library().playableItems(in: lesson(explain: true))
        #expect(items.count == 2)
        #expect(items.first?.exercise?.id == "sth_s05_0001")
        guard case .live(let step) = items.last else {
            Issue.record("Expected the Explain step")
            return
        }
        #expect(step.isExplain)
        #expect(step.id == "live.explain.sth_s05_0001")
        #expect(step.fallback?.type == .multipleChoice)
    }

    @Test func authoredSavedVersionWinsWhenTheBuildHasIt() {
        var library = library()
        let authored = RubricItem(
            id: explainItem.id, question: explainItem.question, referenceExplanation: explainItem.referenceExplanation,
            keyIdeas: explainItem.keyIdeas, misconceptions: explainItem.misconceptions, fallbackId: "mc_s05_0001"
        )
        library.liveContent = LiveContent(explain: [authored])
        guard case .live(let step) = library.playableItems(in: lesson(explain: true)).last else {
            Issue.record("Expected the Explain step")
            return
        }
        #expect(step.fallback?.id == "mc_s05_0001")
    }

    @Test func noExplainWithoutTheFlagOrADefinition() {
        #expect(library().playableItems(in: lesson(explain: false)).count == 1)
        var bare = library()
        bare.liveContent = .empty
        #expect(bare.playableItems(in: lesson(explain: true)).count == 1)
    }

    @Test func savedVersionIsPickTheBestExplanation() throws {
        guard case .multipleChoice(let mc) = ExplainFallback.exercise(for: explainItem, unitId: "s05") else {
            Issue.record("Expected a multiple choice fallback")
            return
        }
        #expect(mc.payload.options.count == 3)
        #expect(mc.payload.options[mc.payload.answerIndex] == explainItem.referenceExplanation)
        #expect(Set(mc.payload.options).isSuperset(of: ["It is rounded wrong.", "It misread the date."]))
        // Every option is written the same way, so style never gives the answer away.
        let looksAlike = mc.payload.options.allSatisfy { $0.first?.isUppercase == true && $0.hasSuffix(".") }
        #expect(looksAlike)
        #expect(grade(mc, answerIndex: mc.payload.answerIndex).isCorrect)
        // Stable across calls.
        #expect(ExplainFallback.exercise(for: explainItem, unitId: "s05") == ExplainFallback.exercise(for: explainItem, unitId: "s05"))
    }

    @MainActor
    @Test func explainNeverCostsAHeartOrXP() {
        let fallback = ExplainFallback.exercise(for: explainItem, unitId: "s05")
        let step = LiveStep(kind: .explain(explainItem), fallback: fallback)
        let lesson = Lesson(id: "s05-test", unitId: "s05", title: "Test", step: .checkAI, estimatedMinutes: 3, exercises: [])
        let session = LessonSession(lesson: lesson, items: [.live(step)], hearts: 1)
        guard case .multipleChoice(let mc) = fallback else { return }
        let wrong = grade(mc, answerIndex: (mc.payload.answerIndex + 1) % 3)
        session.record(wrong.withTier(.rubric), xp: 0)
        #expect(session.hearts == 1)
        #expect(session.exerciseXP == [0])
    }

    @Test func requestEncodesTheBackendFieldNames() throws {
        let data = try JSONEncoder().encode(ExplainRequest(itemId: "sth_s05_0001", answer: "The source never says it."))
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
        #expect(object == ["itemId": "sth_s05_0001", "answer": "The source never says it."])
    }
}

@MainActor
struct PromptDuelRetryTests {
    @Test func aFailedRetrySaysWhyTheLastResultIsBack() {
        let notes = [LiveAIFailure.offline, .server(code: "OUT_OF_SPARKS"), .server(code: "AI_UNAVAILABLE")]
            .map(PromptDuelAttempt.retryNote(for:))
        #expect(Set(notes).count == 3)
        let namesTheLastResult = notes.allSatisfy { $0.hasSuffix("here's your last result.") }
        #expect(namesTheLastResult)
    }
}
