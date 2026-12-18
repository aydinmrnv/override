#if DEBUG
import DesignSystem
import SwiftUI

/// Debug-only shortcuts for hands-on testing before launch (docs/tester/test-plan.md).
/// Never in Release builds, so the strings stay out of the String Catalog.
struct TesterToolsSection: View {
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @Environment(HeartsStore.self) private var hearts: HeartsStore?
    @Environment(ProgressStore.self) private var progress: ProgressStore?
    @Environment(ProgressSyncQueue.self) private var progressSync: ProgressSyncQueue?
    @Environment(DailyCatchStore.self) private var dailyCatch: DailyCatchStore?
    @Environment(\.openURL) private var openURL
    @State private var offsetDays = DebugClock.offsetDays
    @State private var confirmingReset = false

    /// New GitHub issue with the tester feedback form.
    static let feedbackURL = URL(
        string: "https://github.com/aydinmrnv/override/issues/new?template=tester-feedback.yml"
    )!

    var body: some View {
        Section {
            Button { openURL(Self.feedbackURL) } label: {
                Label { Text(verbatim: "Log feedback") } icon: { Image(systemName: "square.and.pencil") }
            }
            Button { onboarding?.reset() } label: { Text(verbatim: "Replay onboarding") }
            Button { hearts?.reset() } label: {
                Text(verbatim: "Refill hearts (now \(heartsText))")
            }
            Button {
                for _ in 0..<5 { hearts?.loseOne() }
            } label: { Text(verbatim: "Use up all hearts") }
            Button { moveClock(by: 1) } label: {
                Text(verbatim: "Skip ahead 1 day (clock +\(offsetDays)d)")
            }
            if offsetDays != 0 {
                Button { moveClock(by: -offsetDays) } label: { Text(verbatim: "Back to real time") }
            }
            Button(role: .destructive) { confirmingReset = true } label: {
                Text(verbatim: "Start over (wipe progress, hearts, onboarding)")
            }
        } header: {
            Text(verbatim: "Tester tools (Debug only)")
        } footer: {
            Text(verbatim: "Streak now: \(progress?.streakDays ?? 0) days. Skipping ahead without a lesson breaks the streak unless a freeze covers it.")
        }
        .listRowBackground(LearnColor.surface)
        .confirmationDialog(Text(verbatim: "Start over?"), isPresented: $confirmingReset) {
            Button(role: .destructive) {
                DebugClock.offsetDays = 0
                offsetDays = 0
                LocalData.wipe(onboarding: onboarding, hearts: hearts, progress: progress, sync: progressSync, dailyCatch: dailyCatch)
            } label: { Text(verbatim: "Wipe and restart") }
        }
    }

    private var heartsText: String {
        guard let hearts else { return "?" }
        return hearts.available.map(String.init) ?? "unlimited"
    }

    private func moveClock(by days: Int) {
        DebugClock.offsetDays += days
        offsetDays = DebugClock.offsetDays
        hearts?.refresh()
        progress?.refresh()
    }
}
#endif
