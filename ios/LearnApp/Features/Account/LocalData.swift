import Foundation

/// Clears what this device keeps about the learner, so the app returns to Welcome
/// (sign out, account deletion, guest reset; docs/19-screens.md, S45 and Settings).
enum LocalData {
    /// - Parameters:
    ///   - progress: Lessons, XP and the streak on this device.
    ///   - sync: The upload queue and the totals mirrored from the server. Sign out flushes it
    ///     first, so what was queued is on the account before the device copy goes.
    ///   - dailyCatch: Daily Catch results kept on this device (account deletion and reset).
    static func wipe(
        onboarding: OnboardingStore?,
        hearts: HeartsStore?,
        progress: ProgressStore?,
        sync: ProgressSyncQueue?,
        dailyCatch: DailyCatchStore? = nil
    ) {
        hearts?.reset()
        dailyCatch?.reset()
        onboarding?.reset()
        progress?.reset()
        // Unfinished boss runs belong to the device progress, so they go with it.
        if progress != nil { BossRunStore().reset() }
        sync?.reset()
    }
}
