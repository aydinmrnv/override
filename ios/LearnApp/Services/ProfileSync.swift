import Foundation
import Models

/// The one profile call the sync needs (`PATCH /me`). Tests pass a stub.
nonisolated protocol ProfileAPI: Sendable {
    func patchMe(_ patch: ProfilePatch) async throws
}

/// Keeps the account's profile in step with the onboarding answers on this device (issue #211).
///
/// The answers are local first: onboarding works offline and as a guest. After onboarding, and
/// whenever the answers, the account, or the time zone change, the latest patch is sent once.
/// A failed send is retried on the next app open; a patch the server already has is skipped.
@MainActor
final class ProfileSync {
    static let lastSentKey = "profile.lastSentPatch"
    static let lastSentPlanKey = "profile.lastSentPlan"

    /// Nil until the learner has a session.
    var api: (any ProfileAPI)?
    private let defaults: UserDefaults
    private var inFlight: ProfilePatch?
    private var planInFlight: LearningPlan?

    init(defaults: UserDefaults = .standard, api: (any ProfileAPI)? = nil) {
        self.defaults = defaults
        self.api = api
    }

    /// The patch the server last confirmed for this account, or `nil`.
    var lastSent: ProfilePatch? {
        defaults.data(forKey: Self.lastSentKey).flatMap { try? JSONDecoder().decode(ProfilePatch.self, from: $0) }
    }

    /// Sends the patch for `answers` unless onboarding is unfinished or the server has it.
    /// - Returns: Whether a request succeeded.
    @discardableResult
    func sync(answers: OnboardingAnswers, hasOnboarded: Bool, timeZone: TimeZone = .current) async -> Bool {
        guard hasOnboarded, let api else { return false }
        let patch = ProfilePatch(answers: answers, timeZone: timeZone)
        guard patch != lastSent, patch != inFlight else { return false }
        inFlight = patch
        defer { inFlight = nil }
        do {
            try await api.patchMe(patch)
            if let data = try? JSONEncoder().encode(patch) {
                defaults.set(data, forKey: Self.lastSentKey)
            }
            return true
        } catch {
            return false
        }
    }

    /// Sends the learner's plan unless the server has it. A request of its own, so a server that
    /// doesn't know plans yet still gets the daily goal and the time zone.
    /// - Returns: Whether a request succeeded.
    @discardableResult
    func sync(plan: LearningPlan?, hasOnboarded: Bool) async -> Bool {
        guard hasOnboarded, let plan, let api, plan != lastSentPlan, plan != planInFlight else { return false }
        planInFlight = plan
        defer { planInFlight = nil }
        do {
            try await api.patchMe(ProfilePatch(learningPlan: plan))
            if let data = try? JSONEncoder().encode(plan) {
                defaults.set(data, forKey: Self.lastSentPlanKey)
            }
            return true
        } catch {
            return false
        }
    }

    private var lastSentPlan: LearningPlan? {
        defaults.data(forKey: Self.lastSentPlanKey).flatMap { try? JSONDecoder().decode(LearningPlan.self, from: $0) }
    }

    /// Forgets what was sent (the account changed, so the new one needs the answers too).
    func reset() {
        defaults.removeObject(forKey: Self.lastSentKey)
        defaults.removeObject(forKey: Self.lastSentPlanKey)
    }
}

/// `ProfileAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionProfileAPI: ProfileAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func patchMe(_ patch: ProfilePatch) async throws {
        _ = try await api.patchMe(patch, accessToken: token())
    }
}
