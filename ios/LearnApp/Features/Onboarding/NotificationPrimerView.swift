import Brand
import DesignSystem
import SwiftUI

/// S4. Explains reminders before the system prompt (docs/19-screens.md).
/// Either button ends this step; "Turn on reminders" shows the system prompt first.
struct NotificationPrimerView: View {
    let progress: Double
    let onTurnOn: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        OnboardingScaffold(progress: progress) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                OnboardingTitle(title: Text("Want a nudge?", comment: "Notification primer title."), systemImage: "bell.badge.fill")
                Text(
                    "We'll remind you once a day if your streak is at risk, and when a new \(Brand.dailyPuzzleName) drops.",
                    comment: "Notification primer body. The argument is Brand.dailyPuzzleName."
                )
                .font(LearnFont.body)
                .fixedSize(horizontal: false, vertical: true)
            }
        } content: {
            EmptyView()
        } footer: {
            PrimaryButton("Turn on reminders", action: onTurnOn)
        } secondary: {
            Button(action: onNotNow) {
                Text("Not now", comment: "Skips the notification permission in onboarding.")
                    .font(LearnFont.button)
                    .frame(maxWidth: .infinity, minHeight: Size.minTouchTarget)
            }
            .foregroundStyle(LearnColor.accent)
        }
    }
}

#Preview("Light") { NavigationStack { NotificationPrimerView(progress: 1, onTurnOn: {}, onNotNow: {}) } }

#Preview("Dark") {
    NavigationStack { NotificationPrimerView(progress: 1, onTurnOn: {}, onNotNow: {}) }
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    NavigationStack { NotificationPrimerView(progress: 1, onTurnOn: {}, onNotNow: {}) }
        .dynamicTypeSize(.accessibility5)
}
