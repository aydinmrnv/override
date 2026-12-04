import Foundation
import Models
import Testing
@testable import LearnApp

private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
private let interval = Hearts.refillInterval

private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

/// A full set that lost `n` hearts at `start`.
private func lost(_ n: Int) -> Hearts {
    var hearts = Hearts.full
    for _ in 0..<n { hearts.loseOne(at: start) }
    return hearts
}

struct HeartsRefillTests {
    @Test func startsFullWithNoTimer() {
        #expect(Hearts.full.count == 5)
        #expect(Hearts.maximum == 5)
        #expect(Hearts.refillInterval == 4 * 60 * 60)
        #expect(Hearts.full.refillStartedAt == nil)
        #expect(Hearts.full.nextRefill(at: start) == nil)
        #expect(Hearts.full.timeUntilNextRefill(at: start) == nil)
    }

    @Test func losingFromFullStartsTimer() {
        let hearts = lost(1)
        #expect(hearts.count == 4)
        #expect(hearts.refillStartedAt == start)
        #expect(hearts.nextRefill(at: start) == at(interval))
        #expect(hearts.timeUntilNextRefill(at: at(60)) == interval - 60)
    }

    @Test func losingMoreKeepsTheRunningTimer() {
        var hearts = lost(1)
        hearts.loseOne(at: at(3600))
        #expect(hearts.count == 3)
        #expect(hearts.refillStartedAt == start)
        #expect(hearts.nextRefill(at: at(3600)) == at(interval))
    }

    @Test func noHeartOneSecondBeforeTheInterval() {
        #expect(lost(2).count(at: at(interval - 1)) == 3)
    }

    @Test func oneHeartExactlyAtTheInterval() {
        let refilled = lost(2).refilled(at: at(interval))
        #expect(refilled.count == 4)
        #expect(refilled.refillStartedAt == at(interval))
        #expect(refilled.nextRefill(at: at(interval)) == at(2 * interval))
    }

    @Test func partialProgressCarriesOver() {
        // 1.5 intervals: one heart back, the next one is half way.
        let now = at(interval * 1.5)
        let hearts = lost(3)
        #expect(hearts.count(at: now) == 3)
        #expect(hearts.timeUntilNextRefill(at: now) == interval / 2)
    }

    @Test func severalIntervalsGiveSeveralHearts() {
        let hearts = lost(5)
        #expect(hearts.count(at: start) == 0)
        #expect(hearts.count(at: at(3 * interval)) == 3)
        #expect(hearts.count(at: at(5 * interval - 1)) == 4)
    }

    @Test func neverRefillsPastMaximum() {
        let refilled = lost(5).refilled(at: at(100 * interval))
        #expect(refilled.count == Hearts.maximum)
        #expect(refilled.isFull)
        #expect(refilled.refillStartedAt == nil)
        #expect(refilled.nextRefill(at: at(100 * interval)) == nil)
    }

    @Test func fullAgainThenLosingRestartsTimerAtThatTime() {
        var hearts = lost(1)
        let later = at(10 * interval + 120)
        hearts.loseOne(at: later)
        #expect(hearts.count == 4)
        #expect(hearts.refillStartedAt == later)
        #expect(hearts.nextRefill(at: later) == later.addingTimeInterval(interval))
    }

    @Test func losingAtZeroStaysAtZero() {
        var hearts = lost(5)
        hearts.loseOne(at: at(60))
        #expect(hearts.count == 0)
        #expect(hearts.refillStartedAt == start)
        #expect(hearts.nextRefill(at: at(60)) == at(interval))
    }

    @Test func losingAppliesRefillFirst() {
        var hearts = lost(5)
        hearts.loseOne(at: at(2 * interval + 60))
        // 2 back, then 1 lost. The timer keeps its progress.
        #expect(hearts.count == 1)
        #expect(hearts.refillStartedAt == at(2 * interval))
    }

    @Test func clockMovedBackRestartsTimerAtNewTime() {
        let hearts = lost(2)
        let earlier = at(-3 * interval)
        let refilled = hearts.refilled(at: earlier)
        #expect(refilled.count == 3)
        #expect(refilled.refillStartedAt == earlier)
        // Never more than one interval to wait.
        #expect(hearts.timeUntilNextRefill(at: earlier) == interval)
    }

    @Test func clockMovedForwardRefillsByElapsedTime() {
        #expect(lost(4).count(at: at(2 * interval + 5)) == 3)
    }

    @Test func initClampsCountAndDropsTimerWhenFull() {
        #expect(Hearts(count: 9, refillStartedAt: start) == .full)
        #expect(Hearts(count: -2, refillStartedAt: start).count == 0)
    }

    @Test func notFullWithoutTimerStartsTimerOnRead() {
        let hearts = Hearts(count: 2, refillStartedAt: nil)
        #expect(hearts.count(at: start) == 2)
        #expect(hearts.nextRefill(at: start) == at(interval))
    }

    @Test func roundTripsThroughJSON() throws {
        let hearts = lost(3)
        let data = try JSONEncoder().encode(hearts)
        #expect(try JSONDecoder().decode(Hearts.self, from: data) == hearts)
    }

    @Test func decodingClampsBadValues() throws {
        let data = Data(#"{"count": 12}"#.utf8)
        #expect(try JSONDecoder().decode(Hearts.self, from: data) == .full)
    }
}

/// A clock the tests move by hand.
private final class TestClock {
    var now = start
}

@MainActor
struct HeartsStoreTests {
    private func makeDefaults() -> UserDefaults {
        let name = "HeartsStoreTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    @Test func startsFull() {
        let store = HeartsStore(defaults: makeDefaults(), now: { start })
        #expect(store.available == 5)
        #expect(store.nextRefill == nil)
        #expect(!store.isOutOfHearts)
    }

    @Test func losesAndRefillsWithTheClock() {
        let clock = TestClock()
        let store = HeartsStore(defaults: makeDefaults(), now: { clock.now })
        for _ in 0..<5 { store.loseOne() }
        #expect(store.available == 0)
        #expect(store.isOutOfHearts)
        #expect(store.nextRefill == at(interval))
        clock.now = at(interval)
        #expect(store.available == 1)
        #expect(!store.isOutOfHearts)
    }

    @Test func persistsAcrossLaunches() {
        let defaults = makeDefaults()
        let clock = TestClock()
        let first = HeartsStore(defaults: defaults, now: { clock.now })
        first.loseOne()
        first.loseOne()
        let second = HeartsStore(defaults: defaults, now: { clock.now })
        #expect(second.available == 3)
        #expect(second.nextRefill == at(interval))
    }

    @Test func clockMovedBackRestartIsStoredSoTheWaitStaysOneInterval() {
        let defaults = makeDefaults()
        let clock = TestClock()
        let store = HeartsStore(defaults: defaults, now: { clock.now })
        store.loseOne()
        store.loseOne()
        // Clock set back 10 hours, then the app becomes active.
        let movedBack = at(-10 * 3600)
        clock.now = movedBack
        store.refresh()
        #expect(store.available == 3)
        #expect(store.nextRefill == movedBack.addingTimeInterval(interval))
        // Later reads keep the stored restart instead of restarting again.
        clock.now = movedBack.addingTimeInterval(interval - 1)
        #expect(store.available == 3)
        clock.now = movedBack.addingTimeInterval(interval)
        #expect(store.available == 4)
        // The restart survives a relaunch.
        clock.now = movedBack.addingTimeInterval(1)
        let relaunched = HeartsStore(defaults: defaults, now: { clock.now })
        #expect(relaunched.nextRefill == movedBack.addingTimeInterval(interval))
    }

    @Test func launchStoresClockMovedBackRestart() {
        let defaults = makeDefaults()
        let clock = TestClock()
        HeartsStore(defaults: defaults, now: { clock.now }).loseOne()
        let movedBack = at(-10 * 3600)
        clock.now = movedBack
        _ = HeartsStore(defaults: defaults, now: { clock.now })
        clock.now = movedBack.addingTimeInterval(interval)
        let later = HeartsStore(defaults: defaults, now: { clock.now })
        #expect(later.available == 5)
    }

    @Test func unlimitedHeartsNeverLoseOrCount() {
        let store = HeartsStore(defaults: makeDefaults(), hasUnlimitedHearts: true, now: { start })
        store.loseOne()
        #expect(store.available == nil)
        #expect(store.nextRefill == nil)
        #expect(!store.isOutOfHearts)
        store.hasUnlimitedHearts = false
        #expect(store.available == 5)
    }
}
