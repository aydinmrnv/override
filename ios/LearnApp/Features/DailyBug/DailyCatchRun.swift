import Models

/// A Daily Catch run to present: today's (timed), a past one (archive mode), or today's answer
/// again (review mode).
struct DailyCatchRun: Identifiable, Hashable {
    let slot: DailyCatchSlot
    let mode: DailyBugPlayView.Mode

    var id: String { "\(slot.day)-\(mode)" }
}
