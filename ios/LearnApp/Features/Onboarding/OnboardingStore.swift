import Foundation
import Models
import Observation

/// Whether the learner finished onboarding, and what they answered (docs/19-screens.md, S1 to S7).
/// Injected through `@Environment(OnboardingStore.self)`.
///
/// Answers live on the device first; `ProfileSync` sends them to the account with `PATCH /me`
/// (issue #211). The plan questions decide the learner's plan (`PlanStore`).
@Observable
final class OnboardingStore {
    static let storageKey = "onboarding.state"

    private struct Stored: Codable {
        var hasOnboarded: Bool
        var answers: OnboardingAnswers
        var completedAt: Date?
    }

    /// `RootView` shows tabs when true, onboarding when false.
    private(set) var hasOnboarded: Bool
    /// When onboarding finished, or `nil` before that.
    private(set) var completedAt: Date?
    /// Saved on every change, so a learner who quits mid-way keeps their answers.
    var answers: OnboardingAnswers {
        didSet { save() }
    }

    /// Shows "Your account was deleted." on Welcome. Not stored, so it never comes back later.
    var accountWasDeleted = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        let stored = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) }
        hasOnboarded = stored?.hasOnboarded ?? false
        completedAt = stored?.completedAt
        answers = stored?.answers ?? OnboardingAnswers()
    }

    /// Ends onboarding: the app switches to the tabs (S7).
    func complete() {
        hasOnboarded = true
        accountWasDeleted = false
        completedAt = now()
        save()
    }

    /// Starts onboarding again (sign out, guest "Reset progress", debug replay).
    func reset() {
        hasOnboarded = false
        completedAt = nil
        answers = OnboardingAnswers()
        save()
    }

    private func save() {
        let stored = Stored(hasOnboarded: hasOnboarded, answers: answers, completedAt: completedAt)
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
