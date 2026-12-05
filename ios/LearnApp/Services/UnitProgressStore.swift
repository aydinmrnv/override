import Foundation
import Models
import Observation

/// Unit progress on this device: which units are completed or skipped (docs/12-data-models.md,
/// "Unit progress status"), and the `unitSkips` events waiting for `POST /progress/sync`
/// (docs/13-backend-api.md). Injected through `@Environment(UnitProgressStore.self)`.
///
/// Saved locally first, so a skip shows on the path right away, offline too (S55). Status only
/// moves forward: a unit that is completed or skipped stays that way.
@Observable
final class UnitProgressStore {
    static let storageKey = "progress.units"

    /// One unit's saved status.
    struct Record: Codable, Equatable {
        var status: UnitProgressStatus
        /// How a skipped unit was skipped. Nil unless `status` is `skipped`.
        var skipMethod: SkipMethod?
        var skippedAt: Date?
    }

    /// A skip waiting to be sent as a `unitSkips` event. Mirrors the event in docs/13-backend-api.md.
    struct UnitSkipEvent: Codable, Equatable, Identifiable {
        var clientEventId: UUID
        var unitId: String
        var method: SkipMethod
        var correct: Int
        var total: Int
        var at: Date

        var id: UUID { clientEventId }
    }

    private struct State: Codable, Equatable {
        var units: [String: Record] = [:]
        var pendingSkips: [UnitSkipEvent] = []
    }

    private var state: State

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    init(
        defaults: UserDefaults = SharedContainer.sharedDefaults() ?? .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.now = now
        self.state = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State()
    }

    // MARK: - Reading

    /// Saved records by unit id. Units with no status are absent.
    var units: [String: Record] { state.units }

    /// Skips not yet sent to the server, oldest first.
    var pendingSkips: [UnitSkipEvent] { state.pendingSkips }

    func status(of unitId: String) -> UnitProgressStatus? {
        state.units[unitId]?.status
    }

    func isSkipped(_ unitId: String) -> Bool {
        status(of: unitId) == .skipped
    }

    /// What the path planner needs. Lesson progress arrives with the progress store; until then no
    /// lesson counts as completed.
    var pathProgress: PathProgress {
        PathProgress(unitStatus: state.units.mapValues(\.status))
    }

    // MARK: - Writing

    /// Saves a finished quick check (S55). A pass marks the unit skipped with `quickCheck` and
    /// queues a `unitSkips` event. A fail saves nothing. A unit that is already completed or skipped
    /// keeps its status and queues nothing.
    ///
    /// - Returns: True when the unit was newly marked skipped.
    @discardableResult
    func recordQuickCheck(_ outcome: QuickCheckOutcome) -> Bool {
        guard outcome.passed, status(of: outcome.unitId) == nil else { return false }
        let at = now()
        state.units[outcome.unitId] = Record(status: .skipped, skipMethod: .quickCheck, skippedAt: at)
        state.pendingSkips.append(UnitSkipEvent(
            clientEventId: UUID(),
            unitId: outcome.unitId,
            method: .quickCheck,
            correct: outcome.correct,
            total: outcome.total,
            at: at
        ))
        save()
        return true
    }

    /// Removes events the server accepted or rejected (`rejectedUnitSkips`). A rejected skip stays
    /// skipped on the device and is never retried (S55).
    func removePendingSkips(_ ids: Set<UUID>) {
        state.pendingSkips.removeAll { ids.contains($0.clientEventId) }
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

extension UnitProgressStore {
    /// A store backed by its own in-memory defaults, for previews.
    static func preview() -> UnitProgressStore {
        UnitProgressStore(defaults: UserDefaults(suiteName: "preview.units.\(UUID().uuidString)") ?? .standard)
    }
}
