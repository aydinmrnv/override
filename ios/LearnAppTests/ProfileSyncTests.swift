import Foundation
import Models
import Testing
@testable import LearnApp

private func freshDefaults() -> UserDefaults {
    let name = "profile.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

/// A scripted `PATCH /me`.
nonisolated private final class StubProfileAPI: ProfileAPI, @unchecked Sendable {
    var fails = false
    private(set) var sent: [ProfilePatch] = []

    func patchMe(_ patch: ProfilePatch) async throws {
        if fails { throw URLError(.notConnectedToInternet) }
        sent.append(patch)
    }
}

private let answers = OnboardingAnswers(dailyGoal: .two)
private let plan = LearningPlan(
    answers: PlanAnswers(experience: .somethingSmall, aiUse: .chat, goal: .buildApp),
    units: [.init(unitId: "s05", optionalLessonIds: ["s05-l01"])]
)
private let pacific = TimeZone(identifier: "America/Los_Angeles")!

@Suite("PATCH /me body")
struct ProfilePatchTests {
    @Test func mapsAnswersToTheDocumentedValues() throws {
        let patch = ProfilePatch(answers: answers, timeZone: pacific)
        #expect(patch == ProfilePatch(dailyGoalMinutes: 10, timezone: "America/Los_Angeles"))
    }

    @Test func leavesOutUnansweredFields() throws {
        let patch = ProfilePatch(answers: OnboardingAnswers(), timeZone: pacific)
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(patch)) as? [String: Any]
        #expect(json?.keys.sorted() == ["dailyGoalMinutes", "timezone"])
    }
}

@Suite("Profile sync")
@MainActor
struct ProfileSyncTests {
    @Test func waitsForOnboardingAndASession() async {
        let api = StubProfileAPI()
        let sync = ProfileSync(defaults: freshDefaults())
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific) == false)
        sync.api = api
        #expect(await sync.sync(answers: answers, hasOnboarded: false, timeZone: pacific) == false)
        #expect(api.sent.isEmpty)
    }

    @Test func sendsOnceAndAgainOnlyWhenSomethingChanged() async {
        let api = StubProfileAPI()
        let sync = ProfileSync(defaults: freshDefaults(), api: api)
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific))
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific) == false)
        var changed = answers
        changed.dailyGoal = .three
        #expect(await sync.sync(answers: changed, hasOnboarded: true, timeZone: pacific))
        #expect(api.sent.map(\.dailyGoalMinutes) == [10, 15])
    }

    @Test func thePlanIsSentOnceInItsOwnRequest() async {
        let api = StubProfileAPI()
        let sync = ProfileSync(defaults: freshDefaults(), api: api)
        #expect(await sync.sync(plan: nil, hasOnboarded: true) == false)
        #expect(await sync.sync(plan: plan, hasOnboarded: false) == false)
        #expect(await sync.sync(plan: plan, hasOnboarded: true))
        #expect(await sync.sync(plan: plan, hasOnboarded: true) == false)
        #expect(api.sent == [ProfilePatch(learningPlan: plan)])
        sync.reset()
        #expect(await sync.sync(plan: plan, hasOnboarded: true))
    }

    @Test func aFailedSendIsRetriedAndANewAccountGetsTheAnswers() async {
        let api = StubProfileAPI()
        api.fails = true
        let defaults = freshDefaults()
        let sync = ProfileSync(defaults: defaults, api: api)
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific) == false)
        api.fails = false
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific))
        #expect(ProfileSync(defaults: defaults).lastSent == ProfilePatch(answers: answers, timeZone: pacific))
        sync.reset()
        #expect(await sync.sync(answers: answers, hasOnboarded: true, timeZone: pacific))
        #expect(api.sent.count == 2)
    }
}
