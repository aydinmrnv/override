import Models

/// A Daily Catch run to present: today's (timed) or a past one (archive mode).
struct DailyCatchRun: Identifiable, Hashable {
    let slot: DailyCatchSlot
    let isArchive: Bool

    var id: String { "\(slot.day)-\(isArchive)" }
}
