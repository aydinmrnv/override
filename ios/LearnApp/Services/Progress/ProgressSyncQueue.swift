import Foundation
import Models
import Observation

/// The one progress call the store needs (docs/13-backend-api.md, `POST /progress/sync`). The
/// live implementation goes through `APIClient` with the session's token; tests pass a stub.
nonisolated protocol ProgressAPI: Sendable {
    func sync(_ events: [ProgressEvent]) async throws -> ProgressSyncResponse
}

/// Local-first progress (docs/09-architecture.md): every completion is queued on the device
/// right away and uploaded to `/progress/sync` when there is a session and a connection.
/// Injected through `@Environment(ProgressSyncQueue.self)`. The on-device record (lessons, XP, streak, daily goal) is `ProgressStore`; this queue only uploads it.
///
/// Rules (docs/decisions/open/2026-12-17-progress-sync-rules.md):
/// - The queue survives app restarts. A batch leaves it only after the server stored it, so
///   going offline loses nothing; a batch sent twice counts once (client event ids).
/// - The server owns the streak, XP total, and Spark balance; the store mirrors the last
///   answer so Home has numbers offline.
/// - A batch the server rejects as invalid (`VALIDATION_ERROR`) is dropped, so one bad event
///   can never block the queue forever.
@Observable
final class ProgressSyncQueue {
    static let queueKey = "progress.queue"
    static let streakKey = "progress.streak"
    static let xpKey = "progress.xpTotal"

    /// Events not yet stored by the server, oldest first.
    private(set) var pending: [ProgressEvent] = []
    /// The streak from the last sync, or `nil` before the first one on this device.
    private(set) var streak: StreakSummary?
    /// The XP total from the last sync.
    private(set) var xpTotal: Int?
    private(set) var isSyncing = false

    /// Nil until the learner has a session. Events still queue; uploads wait.
    @ObservationIgnored var api: (any ProgressAPI)?
    /// Called with the Spark balance after each sync (streak milestones grant Sparks).
    @ObservationIgnored var onSparkBalance: ((Int) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var flushTask: Task<Void, Never>?

    init(defaults: UserDefaults = SharedContainer.sharedDefaults() ?? .standard, api: (any ProgressAPI)? = nil) {
        self.defaults = defaults
        self.api = api
        let decoder = JSONDecoder()
        if let data = defaults.data(forKey: Self.queueKey),
           let queue = try? decoder.decode([ProgressEvent].self, from: data) {
            pending = queue
        }
        if let data = defaults.data(forKey: Self.streakKey) {
            streak = try? decoder.decode(StreakSummary.self, from: data)
        }
        xpTotal = defaults.object(forKey: Self.xpKey) as? Int
    }

    /// Queues events and starts an upload.
    func record(_ events: [ProgressEvent]) {
        guard !events.isEmpty else { return }
        pending.append(contentsOf: events)
        saveQueue()
        Task { await flush() }
    }

    /// Uploads the queue in batches. Stops at the first network or server error and keeps
    /// what is left for the next try (app open, next lesson, sign in). A call during an upload
    /// waits for that upload, so `pending` is settled when this returns.
    func flush() async {
        if let flushTask {
            await flushTask.value
            return
        }
        guard let api else { return }
        let task = Task {
            await upload(to: api)
            flushTask = nil
        }
        flushTask = task
        await task.value
    }

    /// Uploads what is queued and returns whether everything reached the account. False means
    /// that signing out now would lose progress.
    func uploadEverything() async -> Bool {
        await flush()
        return pending.isEmpty
    }

    private func upload(to api: any ProgressAPI) async {
        isSyncing = true
        defer { isSyncing = false }
        while !pending.isEmpty {
            let batch = Array(pending.prefix(ProgressSyncRequest.maxEvents))
            do {
                let result = try await api.sync(batch)
                remove(batch)
                apply(result)
            } catch APIError.server(status: 400, code: "VALIDATION_ERROR") {
                remove(batch)
            } catch {
                return
            }
        }
    }

    /// Forgets the queue and the mirrored totals (sign out, account deletion, guest reset).
    func reset() {
        pending = []
        streak = nil
        xpTotal = nil
        for key in [Self.queueKey, Self.streakKey, Self.xpKey] {
            defaults.removeObject(forKey: key)
        }
    }

    /// Forgets only the mirrored totals, keeping the queue (the account changed: queued
    /// events belong to the learner on this device and go to the new account).
    func clearTotals() {
        streak = nil
        xpTotal = nil
        defaults.removeObject(forKey: Self.streakKey)
        defaults.removeObject(forKey: Self.xpKey)
    }

    private func remove(_ batch: [ProgressEvent]) {
        let sent = Set(batch.map(\.clientEventId))
        pending.removeAll { sent.contains($0.clientEventId) }
        saveQueue()
    }

    private func apply(_ result: ProgressSyncResponse) {
        streak = result.streak
        xpTotal = result.xp.total
        if let data = try? JSONEncoder().encode(result.streak) {
            defaults.set(data, forKey: Self.streakKey)
        }
        defaults.set(result.xp.total, forKey: Self.xpKey)
        onSparkBalance?(result.sparks.balance)
    }

    private func saveQueue() {
        if let data = try? JSONEncoder().encode(pending) {
            defaults.set(data, forKey: Self.queueKey)
        }
    }
}

extension ProgressSyncQueue {
    /// The events for a finished lesson: one attempt per graded answer, then the completion
    /// with its XP. Nothing is recorded for a lesson that ended out of hearts.
    static func events(
        lessonId: String,
        answers: [(exerciseId: String, type: String, correct: Bool)],
        xp: Int,
        isReplay: Bool,
        at date: Date = .now
    ) -> [ProgressEvent] {
        let attempts = answers.map { answer in
            ProgressEvent(occurredAt: date, kind: .exerciseAttempt(
                exerciseId: answer.exerciseId, type: answer.type, correct: answer.correct, timeMs: nil
            ))
        }
        let correct = answers.count(where: { $0.correct })
        let accuracy = answers.isEmpty ? 1 : Double(correct) / Double(answers.count)
        let completion = ProgressEvent(occurredAt: date, kind: .lessonComplete(
            lessonId: lessonId, xp: max(0, xp), accuracy: accuracy, isReplay: isReplay
        ))
        return attempts + [completion]
    }
}
