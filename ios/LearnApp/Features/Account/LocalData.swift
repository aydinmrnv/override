import Foundation

/// Clears what this device keeps about the learner, so the app returns to Welcome
/// (sign out, account deletion, guest reset; docs/19-screens.md, S45 and Settings).
enum LocalData {
    /// - Parameter progress: Pass it for account deletion and guest reset, which also delete
    ///   lessons, XP and the streak on this device. Sign out leaves it `nil` for now: until
    ///   progress sync (#31) is on main, the device copy is the only copy.
    static func wipe(onboarding: OnboardingStore?, hearts: HeartsStore?, progress: ProgressStore? = nil) {
        hearts?.reset()
        onboarding?.reset()
        progress?.reset()
    }
}
