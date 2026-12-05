import Foundation
import Models
import Observation

/// The learner's setup answers, learner profile, tool family, and daily goal on this device
/// (docs/19-screens.md, S3 and S57; docs/12-data-models.md, "Setup answers and learner profile").
/// Injected through `@Environment(SetupStore.self)`.
///
/// Saved locally first (guest-first, works offline). Sending the set with `PATCH /me` comes with
/// accounts: `needsSync` marks a saved set the server hasn't received yet.
@Observable
final class SetupStore {
    static let storageKey = "setup.state"
    static let dailyGoalKey = "settings.dailyGoalLessons"

    /// The daily goal choices in lessons a day (S3 page 5, Settings).
    static let dailyGoalOptions = [1, 2, 3]
    /// The daily goal selected by default (S3 page 5).
    static let defaultDailyGoal = 1

    /// What is saved after S3 or Redo setup.
    struct Setup: Codable, Equatable {
        var answers: SetupAnswers
        /// Derived from `answers` when saved, stored as sent to the server.
        var learnerProfile: LearnerProfile
        var toolFamily: ToolFamily
        /// When the answers were last saved on this device.
        var completedAt: Date
        /// True until the answers reach the server with `PATCH /me`.
        var needsSync: Bool
    }

    /// Nil until S3 is saved.
    private(set) var setup: Setup?
    /// Lessons a day: 1, 2, or 3.
    private(set) var dailyGoalLessons: Int

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    init(
        defaults: UserDefaults = SharedContainer.sharedDefaults() ?? .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.now = now
        self.setup = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Setup.self, from: $0) }
        let storedGoal = defaults.integer(forKey: Self.dailyGoalKey)
        self.dailyGoalLessons = Self.dailyGoalOptions.contains(storedGoal) ? storedGoal : Self.defaultDailyGoal
    }

    /// True once the setup questions were answered on this device.
    var hasCompletedSetup: Bool { setup != nil }

    /// The saved answers, used to preselect Redo setup.
    var answers: SetupAnswers? { setup?.answers }

    /// The learner profile for the path. Starter until setup is saved (S3, "No learner profile yet").
    var learnerProfile: LearnerProfile { LearnerProfile.resolved(setup?.learnerProfile) }

    /// The tool family for examples. App builder until setup is saved.
    var toolFamily: ToolFamily { ToolFamily.resolved(setup?.toolFamily) }

    /// S3 page 5 Continue: saves the answers, profile, tool family, and daily goal.
    func completeSetup(_ answers: SetupAnswers, dailyGoalLessons: Int) {
        save(answers)
        setDailyGoal(dailyGoalLessons)
    }

    /// S57 Save: saves new answers and recomputes the profile and tool family. The daily goal
    /// is not part of Redo setup.
    func redoSetup(_ answers: SetupAnswers) {
        save(answers)
    }

    /// Sets the daily goal in lessons a day. Values outside 1 to 3 are ignored.
    func setDailyGoal(_ lessons: Int) {
        guard Self.dailyGoalOptions.contains(lessons) else { return }
        dailyGoalLessons = lessons
        defaults.set(lessons, forKey: Self.dailyGoalKey)
    }

    private func save(_ answers: SetupAnswers) {
        let setup = Setup(
            answers: answers,
            learnerProfile: answers.learnerProfile,
            toolFamily: answers.toolFamily,
            completedAt: now(),
            needsSync: true
        )
        self.setup = setup
        if let data = try? JSONEncoder().encode(setup) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

extension SetupStore {
    /// A store backed by its own in-memory defaults, for previews.
    static func preview(answers: SetupAnswers? = nil) -> SetupStore {
        let suite = "preview.setup.\(UUID().uuidString)"
        let store = SetupStore(defaults: UserDefaults(suiteName: suite) ?? .standard)
        if let answers { store.completeSetup(answers, dailyGoalLessons: defaultDailyGoal) }
        return store
    }
}
