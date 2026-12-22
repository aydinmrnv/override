import Foundation
import Models
import Testing
@testable import LearnApp

private func freshDefaults() -> UserDefaults {
    let name = "progress.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

private func response(streak: Int = 1, xp: Int = 60, sparks: Int = 10) -> ProgressSyncResponse {
    ProgressSyncResponse(
        streak: StreakSummary(current: streak, longest: streak, lastActiveDate: "2026-12-17", freezes: 0),
        xp: .init(total: xp),
        sparks: .init(balance: sparks)
    )
}

private func lesson(_ id: String = "u01-l01", xp: Int = 60) -> ProgressEvent {
    ProgressEvent(kind: .lessonComplete(lessonId: id, xp: xp, accuracy: 1, isReplay: false))
}

/// A scripted `/progress/sync` backend: each call takes the next outcome.
nonisolated private final class StubProgressAPI: ProgressAPI, @unchecked Sendable {
    enum Outcome {
        case ok(ProgressSyncResponse)
        case fail(any Error)
    }

    private let lock = NSLock()
    private var outcomes: [Outcome]
    private var _batches: [[ProgressEvent]] = []
    /// Every batch sent, in order (failed ones included).
    var batches: [[ProgressEvent]] { lock.withLock { _batches } }

    init(_ outcomes: [Outcome]) {
        self.outcomes = outcomes
    }

    func sync(_ events: [ProgressEvent]) async throws -> ProgressSyncResponse {
        let outcome: Outcome = lock.withLock {
            _batches.append(events)
            return outcomes.isEmpty ? .fail(APIError.network) : outcomes.removeFirst()
        }
        switch outcome {
        case .ok(let value): return value
        case .fail(let error): throw error
        }
    }
}

struct ProgressEventCodingTests {
    @Test func eventsEncodeTheServerShape() throws {
        let id = try #require(UUID(uuidString: "0B6F1B7E-0D4E-4B0A-9A51-2F8F6F4B8C11"))
        let event = ProgressEvent(
            clientEventId: id,
            occurredAt: Date(timeIntervalSince1970: 1_797_494_400),
            kind: .lessonComplete(lessonId: "u01-l01", xp: 60, accuracy: 0.5, isReplay: true)
        )
        let json = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(ProgressSyncRequest(events: [event]))) as? [String: Any]
        )
        let first = try #require((json["events"] as? [[String: Any]])?.first)
        #expect(first["kind"] as? String == "lesson_complete")
        #expect(first["clientEventId"] as? String == id.uuidString)
        #expect(first["lessonId"] as? String == "u01-l01")
        #expect(first["xp"] as? Int == 60)
        #expect(first["isReplay"] as? Bool == true)
        #expect((first["occurredAt"] as? String)?.hasSuffix("Z") == true)
    }

    @Test func everyKindRoundTrips() throws {
        let events = [
            lesson(),
            ProgressEvent(kind: .exerciseAttempt(exerciseId: "e1", type: "pickTheBetterPrompt", correct: false, timeMs: nil)),
            ProgressEvent(kind: .seenItem(itemId: "h-1")),
            ProgressEvent(kind: .xp(amount: 5, reason: "daily_catch")),
        ]
        let decoded = try JSONDecoder().decode([ProgressEvent].self, from: JSONEncoder().encode(events))
        #expect(decoded.map(\.kind) == events.map(\.kind))
        #expect(decoded.map(\.clientEventId) == events.map(\.clientEventId))
        for (a, b) in zip(decoded, events) {
            #expect(abs(a.occurredAt.timeIntervalSince(b.occurredAt)) < 0.001)
        }
    }

    @Test func syncResponseDecodes() throws {
        let body = #"{"streak":{"current":3,"longest":5,"lastActiveDate":"2026-12-17","freezes":1},"xp":{"total":240},"sparks":{"balance":12}}"#
        let decoded = try JSONDecoder().decode(ProgressSyncResponse.self, from: Data(body.utf8))
        #expect(decoded.streak.current == 3)
        #expect(decoded.xp.total == 240)
        #expect(decoded.sparks.balance == 12)
    }
}

@MainActor
struct ProgressSyncQueueTests {
    @Test func eventsQueueWithoutASessionAndUploadLater() async {
        let defaults = freshDefaults()
        let store = ProgressSyncQueue(defaults: defaults)
        store.record([lesson()])
        #expect(store.pending.count == 1)

        let api = StubProgressAPI([.ok(response(sparks: 30))])
        store.api = api
        var balance: Int?
        store.onSparkBalance = { balance = $0 }
        await store.flush()

        #expect(store.pending.isEmpty)
        #expect(store.streak?.current == 1)
        #expect(store.xpTotal == 60)
        #expect(balance == 30)
        #expect(api.batches.count == 1)
    }

    @Test func offlineKeepsTheQueueAcrossLaunches() async {
        let defaults = freshDefaults()
        let first = ProgressSyncQueue(defaults: defaults)
        first.record([lesson("a"), lesson("b")])
        first.api = StubProgressAPI([.fail(APIError.network)])
        await first.flush()
        #expect(first.pending.count == 2)

        // Next launch, back online: the same events go up and leave the queue.
        let relaunched = ProgressSyncQueue(defaults: defaults)
        #expect(relaunched.pending.map(\.clientEventId) == first.pending.map(\.clientEventId))
        let api = StubProgressAPI([.ok(response())])
        relaunched.api = api
        await relaunched.flush()
        #expect(relaunched.pending.isEmpty)
        #expect(api.batches.first?.map(\.clientEventId) == first.pending.map(\.clientEventId))
        #expect(ProgressSyncQueue(defaults: defaults).pending.isEmpty)
        #expect(ProgressSyncQueue(defaults: defaults).streak?.current == 1, "the last streak is cached for offline Home")
    }

    @Test func aRetryResendsTheSameIdsSoTheServerCountsOnce() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record([lesson()])
        let api = StubProgressAPI([.fail(APIError.server(status: 500, code: "INTERNAL")), .ok(response())])
        store.api = api
        await store.flush()
        #expect(store.pending.count == 1)
        await store.flush()
        #expect(store.pending.isEmpty)
        #expect(api.batches.count == 2)
        #expect(api.batches[0].map(\.clientEventId) == api.batches[1].map(\.clientEventId))
    }

    @Test func largeQueuesGoUpInServerSizedBatches() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record((0..<450).map { ProgressEvent(kind: .seenItem(itemId: "h-\($0)")) })
        let api = StubProgressAPI([.ok(response()), .ok(response()), .ok(response())])
        store.api = api
        await store.flush()
        #expect(api.batches.map(\.count) == [200, 200, 50])
        #expect(store.pending.isEmpty)
    }

    @Test func anInvalidBatchIsDroppedSoTheQueueNeverJams() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record([lesson()])
        store.api = StubProgressAPI([.fail(APIError.server(status: 400, code: "VALIDATION_ERROR"))])
        await store.flush()
        #expect(store.pending.isEmpty)
    }

    @Test func offlineSignOutKnowsProgressWouldBeLost() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record([lesson()])
        store.api = StubProgressAPI([.fail(APIError.network), .ok(response())])
        #expect(await store.uploadEverything() == false)
        #expect(store.pending.count == 1, "cancelling the sign out keeps the queue")
        #expect(await store.uploadEverything())
        #expect(store.pending.isEmpty)
    }

    @Test func aSecondFlushWaitsForTheUploadInFlight() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record([lesson()])
        let api = StubProgressAPI([.ok(response())])
        store.api = api
        async let first: Void = store.flush()
        #expect(await store.uploadEverything())
        await first
        #expect(api.batches.count == 1)
    }

    @Test func signOutWarnsRightAwayOnlyWhenOfflineWithQueuedProgress() {
        #expect(SignOutPrompt.first(hasPending: true, isOnline: false) == .unsynced)
        #expect(SignOutPrompt.first(hasPending: true, isOnline: true) == .saved)
        #expect(SignOutPrompt.first(hasPending: false, isOnline: false) == .saved)
    }

    @Test func anExpiredSessionKeepsTheQueue() async {
        let store = ProgressSyncQueue(defaults: freshDefaults())
        store.record([lesson()])
        store.api = StubProgressAPI([.fail(AuthError.invalidSession)])
        await store.flush()
        #expect(store.pending.count == 1)
    }

    @Test func accountChangeKeepsQueuedEventsButClearsTotals() async {
        let defaults = freshDefaults()
        let store = ProgressSyncQueue(defaults: defaults)
        store.api = StubProgressAPI([.ok(response(streak: 4))])
        await store.flush()
        store.api = nil
        store.record([lesson()])
        await store.flush()
        store.clearTotals()
        #expect(store.pending.count == 1)
        #expect(store.streak == nil)
        store.reset()
        #expect(store.pending.isEmpty)
        #expect(ProgressSyncQueue(defaults: defaults).pending.isEmpty)
    }

    @Test func aFinishedLessonBecomesAttemptsThenTheCompletion() {
        let events = ProgressSyncQueue.events(
            lessonId: "u01-l01",
            answers: [("e1", "tapTheLine", true), ("e2", "predictOutput", false)],
            xp: 30,
            isReplay: true
        )
        #expect(events.count == 3)
        #expect(events[0].kind == .exerciseAttempt(exerciseId: "e1", type: "tapTheLine", correct: true, timeMs: nil))
        #expect(events[2].kind == .lessonComplete(lessonId: "u01-l01", xp: 30, accuracy: 0.5, isReplay: true))
        #expect(Set(events.map(\.clientEventId)).count == 3)
    }
}
