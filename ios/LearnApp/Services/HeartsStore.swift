import Foundation
import Models
import Observation

/// The learner's hearts on this device (docs/14-gamification.md, Hearts). Injected through
/// `@Environment(HeartsStore.self)`.
///
/// Wraps the pure `Hearts` value with a clock and local persistence. Paid learners have
/// unlimited hearts: `hasUnlimitedHearts` is the entitlement hook that M6 sets from the
/// RevenueCat entitlement. Until then it stays `false`.
@Observable
final class HeartsStore {
    static let storageKey = "hearts.state"

    /// Hearts as last stored. Time-based reads go through the clock below.
    private(set) var hearts: Hearts
    /// Paid entitlement: unlimited hearts, nothing is lost.
    var hasUnlimitedHearts: Bool

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    /// - Parameters:
    ///   - defaults: Where the state is saved. Shared App Group defaults when available.
    ///   - hasUnlimitedHearts: Paid entitlement.
    ///   - now: The clock. Tests pass a fixed or moving date.
    init(
        defaults: UserDefaults = SharedContainer.sharedDefaults() ?? .standard,
        hasUnlimitedHearts: Bool = false,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.hasUnlimitedHearts = hasUnlimitedHearts
        self.now = now
        self.hearts = defaults.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(Hearts.self, from: $0) } ?? .full
        refresh()
    }

    /// Hearts available now, or `nil` when unlimited (paid).
    var available: Int? {
        hasUnlimitedHearts ? nil : hearts.count(at: now())
    }

    /// True when a free learner has no hearts left now. Never true for paid learners.
    var isOutOfHearts: Bool { available == 0 }

    /// When the next heart comes back, or `nil` when full or unlimited.
    var nextRefill: Date? {
        hasUnlimitedHearts ? nil : hearts.nextRefill(at: now())
    }

    /// Removes one heart for a wrong answer. Does nothing for paid learners.
    func loseOne() {
        guard !hasUnlimitedHearts else { return }
        hearts.loseOne(at: now())
        save()
    }

    /// Stores the refilled state so the count and timer survive a relaunch.
    ///
    /// Reads (`available`, `nextRefill`) never write, so a timer restarted because the clock
    /// moved back only sticks once it is stored here. Called at launch, when the app becomes
    /// active, and before any hearts decision (Start, out of hearts, Keep going), so the
    /// learner never waits more than one interval for the next heart.
    func refresh() {
        let current = hearts.refilled(at: now())
        guard current != hearts else { return }
        hearts = current
        save()
    }

    /// Back to full hearts (sign out, account deletion, guest reset).
    func reset() {
        hearts = .full
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(hearts) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
