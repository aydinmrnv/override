import Foundation
import Models
import Testing
@testable import LearnApp

private func day(_ string: String) -> LocalDay { LocalDay(string)! }

private let pool = DailyCatchSchedule(
    epoch: LocalDay(year: 2026, month: 12, day: 1),
    pools: [.hallucination: ["h1", "h2", "h3"], .prompt: ["p1", "p2"]]
)

private func freshDefaults() -> UserDefaults {
    let name = "dailycatch.tests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

/// A scripted `/daily-bug` backend.
nonisolated private final class StubDailyAPI: DailyCatchAPI, @unchecked Sendable {
    var today: DailyBugToday?
    var failPosts = false
    var postStatus: Int?
    private(set) var posts: [DailyBugResultRequest] = []

    init(today: DailyBugToday? = nil) { self.today = today }

    func fetchToday() async throws -> DailyBugToday {
        guard let today else { throw APIError.network }
        return today
    }

    func postResult(_ body: DailyBugResultRequest) async throws -> DailyBugResultResponse {
        if failPosts { throw APIError.network }
        if let postStatus { throw APIError.server(status: postStatus, code: "VALIDATION_ERROR") }
        posts.append(body)
        return DailyBugResultResponse(date: body.date, number: 18, kind: .hallucination, solved: body.solved,
                                      timeMs: body.timeMs, topPercent: body.solved ? 12 : nil, alreadySubmitted: false)
    }
}

@MainActor
struct DailyCatchScheduleTests {
    @Test func dayOneIsTheEpochAndKindsAlternate() {
        let ids = (0..<8).map { pool.slot(for: day("2026-12-01").adding(days: $0))?.itemId }
        #expect(ids == ["h1", "p1", "h2", "p2", "h3", "p1", "h1", "p2"])
        #expect(pool.slot(for: day("2026-12-01"))?.number == 1)
        #expect(pool.slot(for: day("2027-01-01"))?.number == 32)
    }

    @Test func rolloverAcrossMonthAndYearEndsCountsOneDay() {
        for (a, b) in [("2026-12-31", "2027-01-01"), ("2028-02-28", "2028-02-29")] {
            #expect(pool.slot(for: day(b))!.number - pool.slot(for: day(a))!.number == 1)
        }
    }

    @Test func emptyPoolIsSkippedAndEarlyDaysHaveNoPuzzle() {
        let only = DailyCatchSchedule(epoch: day("2026-12-01"), pools: [.hallucination: ["h1", "h2"], .prompt: []])
        #expect((0..<3).map { only.slot(for: day("2026-12-01").adding(days: $0))?.kind } == [.hallucination, .hallucination, .hallucination])
        #expect(only.slot(for: day("2026-11-30")) == nil)
        #expect(DailyCatchSchedule(epoch: day("2026-12-01"), pools: [:]).slot(for: day("2026-12-05")) == nil)
    }

    @Test func pastSlotsStopAtDayOne() {
        let past = pool.pastSlots(before: day("2026-12-04"))
        #expect(past.map(\.number) == [3, 2, 1])
        #expect(pool.pastSlots(before: day("2026-12-01")).isEmpty)
        #expect(pool.pastSlots(before: day("2027-12-31"), limit: 7).count == 7)
    }

    /// The bundled pool is a copy of the backend's, and every item in it plays.
    @Test func bundledScheduleMatchesTheRepoAndEveryItemIsPlayable() throws {
        let bundled = try #require(DailyCatchSchedule.bundled())
        let repo = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../backend/supabase/functions/_shared/content/daily-catch.json")
        if let data = try? Data(contentsOf: repo) {
            #expect(try JSONDecoder().decode(DailyCatchSchedule.self, from: data) == bundled)
        }
        let library = DailyCatchPuzzle.library
        for id in bundled.pools[.hallucination] ?? [] {
            let slot = DailyCatchSlot(day: day("2026-12-18"), number: 18, kind: .hallucination, itemId: id)
            #expect(DailyCatchPuzzle(slot: slot, library: library) != nil, "\(id) is not playable")
        }
        #expect(bundled.slot(for: day("2026-12-18"))?.number == 18)
    }
}

@MainActor
struct DailyCatchRoundTests {
    @Test func wrongTapsAddFiveSecondsAndTheThirdMisses() {
        var round = DailyCatchRound(kind: .hallucination, answers: ["a3"])
        #expect(round.tap("a1", elapsedMs: 1_000) == .wrong)
        #expect(round.displayedMs(elapsedMs: 2_000) == 7_000)
        #expect(round.tap("a1", elapsedMs: 2_000) == .ignored)
        #expect(round.tap("a2", elapsedMs: 3_000) == .wrong)
        #expect(round.tap("a4", elapsedMs: 4_000) == .missed)
        #expect(round.outcome == .missed)
        #expect(round.tap("a3", elapsedMs: 5_000) == .ignored)
    }

    @Test func aCatchCountsPenalties() {
        var round = DailyCatchRound(kind: .hallucination, answers: ["a3"])
        _ = round.tap("a1", elapsedMs: 1_000)
        #expect(round.tap("a3", elapsedMs: 9_000) == .solved(timeMs: 14_000))
        #expect(round.outcome == .solved(timeMs: 14_000))
    }

    @Test func promptDaysAreOneTry() {
        var round = DailyCatchRound(kind: .prompt, answers: ["1"])
        #expect(round.tap("0", elapsedMs: 1_000) == .missed)
        var right = DailyCatchRound(kind: .prompt, answers: ["1"])
        #expect(right.tap("1", elapsedMs: 3_200) == .solved(timeMs: 3_200))
    }

    @Test func triesLeftCountsDown() {
        var claims = DailyCatchRound(kind: .hallucination, answers: ["a3"])
        #expect(claims.triesLeft == 3)
        _ = claims.tap("a1", elapsedMs: 0)
        _ = claims.tap("a1", elapsedMs: 0)
        #expect(claims.triesLeft == 2)
        _ = claims.tap("a2", elapsedMs: 0)
        #expect(claims.triesLeft == 1)
        _ = claims.tap("a4", elapsedMs: 0)
        #expect(claims.triesLeft == 0)
        #expect(DailyCatchRound(kind: .prompt, answers: ["1"]).triesLeft == 1)
    }

    @Test func formatting() {
        #expect(DailyCatchFormat.time(ms: 14_999) == "14s")
        #expect(DailyCatchFormat.time(ms: 65_000) == "1:05")
        #expect(DailyCatchFormat.clock(ms: 14_000) == "0:14")
    }

    @Test func countdownNamesItsUnits() {
        let en = Locale(identifier: "en_US")
        #expect(DailyCatchFormat.countdown(minutes: 502, locale: en) == "8h 22m")
        #expect(DailyCatchFormat.countdown(minutes: 22, locale: en) == "22m")
        #expect(DailyCatchFormat.countdown(minutes: 0, locale: en) == "1m")
        #expect(DailyCatchFormat.countdown(minutes: 502, width: .wide, locale: en) == "8 hours, 22 minutes")
    }

    @Test func shareTextHasNoSpoilers() {
        let text = DailyCatchShare.text(number: 42, timeMs: 14_000, topPercent: 12, url: nil)
        #expect(text.contains("#42: caught in 14s. Top 12%. Can you beat it?"))
        #expect(!DailyCatchShare.text(number: 42, timeMs: 14_000, topPercent: nil, url: nil).contains("Top"))
        #expect(!text.contains("\u{2014}"))
    }

    @Test func resultRequestAlwaysSendsTimeMs() throws {
        let data = try JSONEncoder().encode(DailyBugResultRequest(date: "2026-12-18", solved: false, timeMs: nil))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json.keys.sorted() == ["date", "solved", "timeMs"])
        #expect(json["timeMs"] is NSNull)
    }
}

@MainActor
struct DailyCatchStoreTests {
    private let noon = try! Date("2026-12-18T12:00:00Z", strategy: .iso8601)

    private func makeStore(defaults: UserDefaults = freshDefaults(), api: StubDailyAPI? = nil, now: Date? = nil) -> DailyCatchStore {
        let clock = now ?? noon
        return DailyCatchStore(schedule: pool, defaults: defaults, api: api, now: { clock }, timeZone: { TimeZone(identifier: "UTC")! })
    }

    @Test func todayWorksOfflineFromTheSchedule() async {
        let store = makeStore()
        await store.refresh()
        #expect(store.today == pool.slot(for: day("2026-12-18")))
        #expect(store.isOffline)
    }

    @Test func theFirstResultOfTheDayStands() async throws {
        let api = StubDailyAPI()
        let store = makeStore(api: api)
        let slot = try #require(store.today)
        store.record(slot, solved: true, timeMs: 14_000)
        let second = store.record(slot, solved: false, timeMs: nil)
        #expect(second.solved && second.timeMs == 14_000)
        await store.refresh()
        #expect(api.posts.count == 1)
        #expect(store.todayResult?.topPercent == 12)
        #expect(store.todayResult?.posted == true)
    }

    @Test func offlineResultsPostLaterAndSurviveRelaunch() async throws {
        let defaults = freshDefaults()
        let api = StubDailyAPI()
        api.failPosts = true
        let first = makeStore(defaults: defaults, api: api)
        first.record(try #require(first.today), solved: true, timeMs: 9_000)
        await first.refresh()
        #expect(first.todayResult?.posted == false)

        api.failPosts = false
        let relaunched = makeStore(defaults: defaults, api: api)
        #expect(relaunched.todayResult?.timeMs == 9_000)
        await relaunched.refresh()
        #expect(api.posts.map(\.date) == ["2026-12-18"])
        #expect(relaunched.todayResult?.posted == true)
    }

    @Test func aResultTooOldForTheBackendStaysLocal() async throws {
        let defaults = freshDefaults()
        let api = StubDailyAPI()
        api.failPosts = true
        let earlier = makeStore(defaults: defaults, api: api)
        earlier.record(try #require(earlier.today), solved: true, timeMs: 9_000)
        await earlier.refresh()
        api.failPosts = false
        let later = makeStore(defaults: defaults, api: api, now: noon.addingTimeInterval(3 * 86_400))
        await later.refresh()
        #expect(api.posts.isEmpty)
        #expect(later.result(for: day("2026-12-18"))?.posted == true)
        #expect(later.result(for: day("2026-12-18"))?.timeMs == 9_000)
    }

    @Test func theServerDayWinsAndBringsBackAResult() async {
        let api = StubDailyAPI(today: DailyBugToday(
            date: "2026-12-18", number: 18, kind: .prompt, itemId: "override",
            result: DailyBugResult(solved: true, timeMs: 5_000, topPercent: 3)
        ))
        let store = makeStore(api: api)
        await store.refresh()
        #expect(store.today?.itemId == "override")
        #expect(store.todayResult?.topPercent == 3)
        #expect(!store.isOffline)
    }

    @Test func dayRolloverMovesToTheNextPuzzle() {
        let before = makeStore(now: try! Date("2026-12-18T23:59:00Z", strategy: .iso8601))
        let after = makeStore(now: try! Date("2026-12-19T00:01:00Z", strategy: .iso8601))
        #expect(after.today!.number == before.today!.number + 1)
    }

    @Test func leavingKeepsTheClockAndWrongTaps() throws {
        let defaults = freshDefaults()
        let store = makeStore(defaults: defaults)
        let slot = try #require(store.today)
        #expect(store.attempt(for: slot) == nil)
        store.beginAttempt(slot, at: noon)
        store.saveWrongTaps(["a1"], for: slot)

        // Reopened 20 seconds later, after a force quit.
        let relaunched = makeStore(defaults: defaults)
        let attempt = relaunched.beginAttempt(slot, at: noon.addingTimeInterval(20))
        #expect(attempt.startedAt == noon)
        let round = DailyCatchRound(kind: .hallucination, answers: ["a3"], wrongTaps: attempt.wrongTaps)
        #expect(round.wrongTaps == ["a1"])
        #expect(round.triesLeft == 2)
        #expect(round.displayedMs(elapsedMs: 20_000) == 25_000)
        #expect(round.outcome == .playing)
    }

    @Test func aRunEndsWithItsResultAndTheNextDayStartsFresh() throws {
        let store = makeStore()
        let slot = try #require(store.today)
        store.beginAttempt(slot, at: noon)
        let tomorrow = try #require(pool.slot(for: slot.day.adding(days: 1)))
        #expect(store.attempt(for: tomorrow) == nil)
        store.record(slot, solved: true, timeMs: 9_000)
        #expect(store.attempt == nil)
    }

    @Test func theClockStopsAtTheBackendLimit() {
        var round = DailyCatchRound(kind: .hallucination, answers: ["a3"])
        #expect(round.tap("a3", elapsedMs: 9 * 3_600_000) == .solved(timeMs: DailyCatchRound.maxTimeMs))
    }

    @Test func resetClearsResults() throws {
        let store = makeStore()
        store.beginAttempt(try #require(store.today))
        store.record(try #require(store.today), solved: true, timeMs: 1_000)
        store.beginAttempt(try #require(store.today))
        store.reset()
        #expect(store.todayResult == nil)
        #expect(store.attempt == nil)
    }
}
