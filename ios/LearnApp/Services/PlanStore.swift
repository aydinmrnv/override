import Foundation
import Models
import Observation

/// The learner's own plan on this device (docs/04-curriculum.md, Tailored plans). Injected
/// through `@Environment(PlanStore.self)`. No plan means the normal path.
@Observable
final class PlanStore {
    static let storageKey = "learning.plan"
    /// The longest note `POST /ai/plan` takes.
    static let maxNoteCharacters = 300

    private(set) var plan: LearningPlan?
    /// Topic by unit id, for the groups under "More to learn".
    let topics: [String: PlanTopic]
    /// Nil until the learner has a session, and in builds without a backend.
    @ObservationIgnored var api: (any PlanAPI)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let content: PlanContent?
    @ObservationIgnored private let loadUnits: () -> [Models.Unit]
    /// Reads every unit, so only on first use.
    @ObservationIgnored private lazy var builder = content.map { PlanBuilder(content: $0, units: loadUnits()) }

    init(
        defaults: UserDefaults = .standard,
        content: PlanContent? = .bundled(),
        api: (any PlanAPI)? = nil,
        units: @escaping () -> [Models.Unit] = { Array(AppContent.library.units.values) }
    ) {
        self.defaults = defaults
        self.content = content
        self.api = api
        loadUnits = units
        topics = content?.units.mapValues(\.topic) ?? [:]
        // A plan this build can't read counts as no plan.
        plan = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(LearningPlan.self, from: $0) }
    }

    func save(_ plan: LearningPlan) {
        self.plan = plan
        if let data = try? JSONEncoder().encode(plan) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    /// Makes and saves the plan for `answers`. A plan already made from the same answers stays,
    /// with the changes made to it since.
    /// - Returns: Whether there is a plan for these answers now.
    @discardableResult
    func makePlan(for answers: PlanAnswers) -> Bool {
        if plan?.answers == answers { return true }
        guard let new = builder?.plan(for: answers), !new.units.isEmpty else { return false }
        save(new)
        return true
    }

    /// Lets the plan AI adjust the new plan to what the learner wrote. The app checks every
    /// change again, within the small limits for onboarding.
    /// - Returns: What changed. Empty when nothing did.
    func adjust(note: String) async throws -> PlanChanges {
        guard let plan, let builder else { return PlanChanges() }
        guard let api else { throw APIError.network }
        let message = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNoteCharacters))
        let response = try await api.plan(PlanAIRequest(mode: .onboarding, plan: plan, message: message))
        // The learner made another plan while waiting: these changes no longer fit.
        guard self.plan == plan else { return PlanChanges() }
        let result = builder.apply(response.changes, to: plan, limits: .onboarding)
        if !result.applied.isEmpty { save(result.plan) }
        return result.applied
    }

    /// Asks the plan AI in the chat. Nothing changes yet.
    /// - Returns: Its answer, and the changes that `apply` would really make.
    func propose(message: String, history: [PlanAIRequest.Turn]) async throws -> (reply: String?, changes: PlanChanges) {
        guard let plan, let builder else { return (nil, PlanChanges()) }
        guard let api else { throw APIError.network }
        let response = try await api.plan(PlanAIRequest(
            mode: .chat, plan: plan, message: String(message.prefix(Self.maxNoteCharacters)), history: history
        ))
        return (response.reply, builder.apply(response.changes, to: plan, limits: .chat).applied)
    }

    /// Makes the learner's own edits, or a proposal from `propose` (already cut to the chat's
    /// limits, and with the units it needs, so it is not cut again).
    /// - Returns: What really changed.
    @discardableResult
    func apply(_ changes: PlanChanges) -> PlanChanges {
        guard let plan, let builder else { return PlanChanges() }
        let result = builder.apply(changes, to: plan, limits: .learner)
        if !result.applied.isEmpty { save(result.plan) }
        return result.applied
    }

    /// Drops every change and builds the plan from its answers again.
    func startOver() {
        guard let answers = plan?.answers, let new = builder?.plan(for: answers), !new.units.isEmpty else { return }
        save(new)
    }

    /// Back to the normal path (onboarding starts again).
    func reset() {
        plan = nil
        defaults.removeObject(forKey: Self.storageKey)
    }
}
