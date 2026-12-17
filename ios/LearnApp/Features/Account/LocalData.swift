import Foundation

/// Clears what this device keeps about the learner, so the app returns to Welcome
/// (sign out, account deletion, guest reset; docs/19-screens.md, S45 and Settings).
enum LocalData {
    static func wipe(onboarding: OnboardingStore?, hearts: HeartsStore?, progress: ProgressStore?) {
        hearts?.reset()
        progress?.reset()
        onboarding?.reset()
    }
}
