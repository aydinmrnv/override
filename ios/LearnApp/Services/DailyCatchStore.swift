import Foundation
import Models
import Observation
import WidgetKit

/// The two `/daily-bug` calls the store needs. Tests pass a stub.
nonisolated protocol DailyCatchAPI: Sendable {
    func fetchToday() async throws -> DailyBugToday
    func postResult(_ body: DailyBugResultRequest) async throws -> DailyBugResultResponse
}

/// `DailyCatchAPI` through `APIClient`, with a fresh access token for every call.
nonisolated struct SessionDailyCatchAPI: DailyCatchAPI {
    let api: APIClient
    let token: @Sendable () async throws -> String

    func fetchToday() async throws -> DailyBugToday {
        try await api.getDailyBug(accessToken: token())
    }

    func postResult(_ body: DailyBugResultRequest) async throws -> DailyBugResultResponse {
        try await api.postDailyBugResult(body, accessToken: token())
    }
}

/// The Daily Catch on this device (docs/14-gamification.md; docs/19-screens.md, S34 to S37).
/// Injected through `@Environment(DailyCatchStore.self)`.
///
/// Today's puzzle comes from the bundled schedule, so it works offline and matches what the
/// backend computes. When the backend answers, its day wins (it can override a day). Results
/// are kept on the device and posted when online; the percentile arrives with the post.
@Observable
final class DailyCatchStore {
    static let resultsKey = "dailyCatch.results"
    static let attemptKey = "dailyCatch.attempt"
    /// Days of results kept on the device (the archive shows at most this many).
    static let resultsKept = 400

    /// Today's puzzle in the learner's time zone, or `nil` when there is none.
    var today: DailyCatchSlot? {
        let day = LocalDay(now(), in: timeZone())
        if let serverToday, serverToday.day == day { return serverToday }
        return schedule?.slot(for: day)
    }

    /// Results by day ("2026-12-18").
    private(set) var results: [String: DailyCatchResult] = [:]
    /// The run in progress, if the learner started one and it has no result yet.
    private(set) var attempt: DailyCatchAttempt?
    /// The backend's answer for today, once fetched.
    private(set) var serverToday: DailyCatchSlot?
    /// True after the last backend call failed (or there is no backend in this build).
    private(set) var isOffline = false
    /// Set by a `learn://daily/play` link; the Daily tab opens today's run and clears it.
    var playRequested = false

    @ObservationIgnored var api: (any DailyCatchAPI)?
    @ObservationIgnored private let schedule: DailyCatchSchedule?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let sharedDefaults: UserDefaults?
    @ObservationIgnored private let teaser: (DailyCatchSlot) -> String?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let timeZone: () -> TimeZone
    @ObservationIgnored private var isRefreshing = false
    /// The last post queued. Posts run one at a time so a result is never sent twice.
    @ObservationIgnored private var postTask: Task<Void, Never>?

    init(
        schedule: DailyCatchSchedule? = .bundled(),
        defaults: UserDefaults = .standard,
        sharedDefaults: UserDefaults? = nil,
        teaser: @escaping (DailyCatchSlot) -> String? = { _ in nil },
        api: (any DailyCatchAPI)? = nil,
        now: @escaping () -> Date = Date.init,
        timeZone: @escaping () -> TimeZone = { TimeZone.current }
    ) {
        self.schedule = schedule
        self.defaults = defaults
        self.sharedDefaults = sharedDefaults
        self.teaser = teaser
        self.api = api
        self.now = now
        self.timeZone = timeZone
        if let data = defaults.data(forKey: Self.resultsKey),
           let saved = try? JSONDecoder().decode([String: DailyCatchResult].self, from: data) {
            results = saved
        }
        attempt = defaults.data(forKey: Self.attemptKey).flatMap { try? JSONDecoder().decode(DailyCatchAttempt.self, from: $0) }
        publishToWidget()
    }

    /// The app's store: results in standard defaults, the widget's copy in the App Group.
    static func live(now: @escaping () -> Date = Date.init) -> DailyCatchStore {
        DailyCatchStore(
            sharedDefaults: SharedContainer.sharedDefaults(),
            teaser: { DailyCatchPuzzle(slot: $0)?.teaser },
            now: now
        )
    }

    // MARK: - Reads

    func result(for day: LocalDay) -> DailyCatchResult? {
        results[day.description]
    }

    var todayResult: DailyCatchResult? {
        today.flatMap { result(for: $0.day) }
    }

    /// Past puzzles, newest first, from the bundled schedule.
    func pastSlots(limit: Int = 365) -> [DailyCatchSlot] {
        schedule?.pastSlots(before: LocalDay(now(), in: timeZone()), limit: limit) ?? []
    }

    /// The start of tomorrow in the learner's time zone, for the "Next one in" countdown.
    var nextPuzzleDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone()
        let start = calendar.startOfDay(for: now())
        return calendar.date(byAdding: .day, value: 1, to: start) ?? now().addingTimeInterval(86_400)
    }

    // MARK: - Writes

    /// Asks the Daily tab to open today's puzzle (from a widget or notification).
    func requestPlay() {
        playRequested = true
    }

    /// The run in progress for `slot`, or `nil` when it was not started or is over.
    func attempt(for slot: DailyCatchSlot) -> DailyCatchAttempt? {
        guard let attempt, attempt.day == slot.day, attempt.itemId == slot.itemId, result(for: slot.day) == nil else { return nil }
        return attempt
    }

    /// Starts the clock for `slot` the first time its puzzle shows. Opening it again returns
    /// the same run, with its first start time and wrong taps.
    @discardableResult
    func beginAttempt(_ slot: DailyCatchSlot, at date: Date = Date()) -> DailyCatchAttempt {
        if let running = attempt(for: slot) { return running }
        let started = DailyCatchAttempt(day: slot.day, itemId: slot.itemId, startedAt: date)
        saveAttempt(started)
        return started
    }

    /// Keeps the wrong taps of the run in progress.
    func saveWrongTaps(_ wrongTaps: [String], for slot: DailyCatchSlot) {
        guard var running = attempt(for: slot) else { return }
        running.wrongTaps = wrongTaps
        saveAttempt(running)
    }

    /// Saves a timed run for `slot` once (the first result for a day stands) and posts it.
    /// Returns the stored result.
    @discardableResult
    func record(_ slot: DailyCatchSlot, solved: Bool, timeMs: Int?) -> DailyCatchResult {
        if let existing = results[slot.day.description] { return existing }
        let result = DailyCatchResult(day: slot.day, number: slot.number, kind: slot.kind, solved: solved, timeMs: timeMs)
        save(result)
        saveAttempt(nil)
        schedulePost()
        return result
    }

    /// Fetches today's puzzle and posts results that have not reached the backend yet.
    func refresh() async {
        guard !isRefreshing else { return }
        guard let api else {
            isOffline = true
            publishToWidget()
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fetched = try await api.fetchToday()
            serverToday = fetched.slot
            isOffline = false
            // A result saved on another device (or before a reinstall) comes back from the server.
            if let slot = fetched.slot, let remote = fetched.result, results[slot.day.description] == nil {
                save(DailyCatchResult(day: slot.day, number: slot.number, kind: slot.kind, solved: remote.solved,
                                      timeMs: remote.timeMs, topPercent: remote.topPercent, posted: true))
            }
        } catch {
            isOffline = true
        }
        await postPending()
        publishToWidget()
    }

    /// Deletes every result on this device (account deletion and guest reset).
    func reset() {
        results = [:]
        serverToday = nil
        defaults.removeObject(forKey: Self.resultsKey)
        saveAttempt(nil)
        publishToWidget()
    }

    /// Writes today's puzzle and result for the widget (`WidgetKeys`), reloading it on change.
    func publishToWidget() {
        guard let sharedDefaults else { return }
        let slot = today
        let result = slot.flatMap { self.result(for: $0.day) }
        let state = result.map { $0.solved ? "solved" : "missed" } ?? "unplayed"
        let values: [String: Any?] = [
            WidgetKeys.dailyDay: slot?.day.description,
            WidgetKeys.dailyNumber: slot?.number,
            WidgetKeys.dailyState: slot == nil ? nil : state,
            WidgetKeys.dailyTimeMs: result?.timeMs,
            WidgetKeys.dailyTopPercent: result?.topPercent,
            WidgetKeys.dailyTeaser: slot.flatMap(teaser),
        ]
        var changed = false
        for (key, value) in values {
            let old = sharedDefaults.object(forKey: key) as? NSObject
            let new = value as? NSObject
            if old == nil, new == nil { continue }
            if let old, let new, old.isEqual(new) { continue }
            changed = true
            if let new { sharedDefaults.set(new, forKey: key) } else { sharedDefaults.removeObject(forKey: key) }
        }
        if changed { WidgetCenter.shared.reloadAllTimelines() }
    }

    // MARK: - Private

    /// Posts results that have not reached the backend, after any post already in flight.
    private func postPending() async {
        await schedulePost().value
    }

    /// Queues a post behind the one in flight, right away, so a later `refresh()` always
    /// waits for it (and a result is never sent twice).
    @discardableResult
    private func schedulePost() -> Task<Void, Never> {
        let previous = postTask
        let task = Task {
            await previous?.value
            await self.postPendingNow()
        }
        postTask = task
        return task
    }

    private func postPendingNow() async {
        guard let api else { return }
        let today = LocalDay(now(), in: timeZone())
        for pending in results.values.filter({ !$0.posted }).sorted(by: { $0.day < $1.day }) {
            // The backend only takes yesterday to tomorrow: an older result stays local.
            guard abs(pending.day.days(to: today)) <= 1 else {
                var dropped = pending
                dropped.posted = true
                save(dropped)
                continue
            }
            do {
                let response = try await api.postResult(DailyBugResultRequest(
                    date: pending.day.description, solved: pending.solved, timeMs: pending.timeMs
                ))
                var updated = pending
                updated.posted = true
                updated.topPercent = response.topPercent
                save(updated)
                isOffline = false
            } catch APIError.server(let status, _) where (400..<500).contains(status) {
                // Refused for good (closed day, invalid): keep it local and stop retrying.
                var dropped = pending
                dropped.posted = true
                save(dropped)
            } catch {
                isOffline = true
                return
            }
        }
    }

    private func saveAttempt(_ value: DailyCatchAttempt?) {
        attempt = value
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.attemptKey)
        } else {
            defaults.removeObject(forKey: Self.attemptKey)
        }
    }

    private func save(_ result: DailyCatchResult) {
        defer { publishToWidget() }
        results[result.day.description] = result
        if results.count > Self.resultsKept {
            let keep = results.keys.sorted().suffix(Self.resultsKept)
            results = results.filter { keep.contains($0.key) }
        }
        if let data = try? JSONEncoder().encode(results) {
            defaults.set(data, forKey: Self.resultsKey)
        }
    }
}
