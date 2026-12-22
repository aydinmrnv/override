import Brand
import DesignSystem
import Models
import SwiftUI
import UIKit

/// Reminders in Settings (docs/19-screens.md, S39): streak reminder, its time, and the
/// Daily Catch reminder. Changes reschedule through `Notifications`.
struct ReminderSettingsSection: View {
    @Environment(Notifications.self) private var notifications: Notifications?
    @Environment(ProgressStore.self) private var progress: ProgressStore?

    var body: some View {
        if let notifications {
            content(notifications)
        }
    }

    @ViewBuilder
    private func content(_ notifications: Notifications) -> some View {
        @Bindable var notifications = notifications
        Section {
            Toggle("Streak reminder", isOn: askingFirst($notifications.settings.streakEnabled, notifications))
            if notifications.settings.streakEnabled {
                Toggle(isOn: automatic(notifications)) {
                    VStack(alignment: .leading, spacing: Spacing.xxs) {
                        Text("Automatic time")
                        Text("Around \(timeText(learnedMinutes))")
                            .font(LearnFont.footnote)
                            .foregroundStyle(LearnColor.textSecondary)
                    }
                }
                if notifications.settings.customStreakMinutes != nil {
                    DatePicker("Reminder time", selection: customTime(notifications), displayedComponents: .hourAndMinute)
                }
            }
            Toggle(isOn: askingFirst($notifications.settings.dailyCatchEnabled, notifications)) {
                Text(verbatim: Brand.dailyPuzzleName)
            }
        } header: {
            Text("Reminders")
        } footer: {
            if !notifications.isAuthorized {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Notifications are off, so reminders won't arrive.")
                    turnOnButton(notifications)
                        .buttonStyle(.learnText(alignment: .leading))
                }
            } else {
                Text("At most one streak reminder a day, only if today's goal isn't done.")
            }
        }
        .listRowBackground(LearnColor.surface)
    }

    /// The system prompt if it was never shown, otherwise iOS Settings.
    @ViewBuilder
    private func turnOnButton(_ notifications: Notifications) -> some View {
        if notifications.isUndetermined {
            Button("Turn on notifications") {
                Task { await notifications.requestPermissionIfNeeded() }
            }
        } else {
            Button("Turn on notifications in Settings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
        }
    }

    /// Switching a reminder on also shows the system prompt if the learner never saw it.
    private func askingFirst(_ setting: Binding<Bool>, _ notifications: Notifications) -> Binding<Bool> {
        Binding(
            get: { setting.wrappedValue },
            set: { isOn in
                setting.wrappedValue = isOn
                if isOn { Task { await notifications.requestPermissionIfNeeded() } }
            }
        )
    }

    private var learnedMinutes: Int {
        ReminderPlanner.learnedMinutes(from: progress?.recentPracticeMinutes ?? [])
    }

    private func automatic(_ notifications: Notifications) -> Binding<Bool> {
        Binding(
            get: { notifications.settings.customStreakMinutes == nil },
            set: { notifications.settings.customStreakMinutes = $0 ? nil : learnedMinutes }
        )
    }

    private func customTime(_ notifications: Notifications) -> Binding<Date> {
        Binding(
            get: { date(minutes: notifications.settings.customStreakMinutes ?? learnedMinutes) },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                notifications.settings.customStreakMinutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }

    private func date(minutes: Int) -> Date {
        Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
    }

    private func timeText(_ minutes: Int) -> String {
        date(minutes: minutes).formatted(date: .omitted, time: .shortened)
    }
}

#Preview("Light") {
    List { ReminderSettingsSection() }
        .environment(Notifications(defaults: UserDefaults()))
}

#Preview("Dark, largest type") {
    List { ReminderSettingsSection() }
        .environment(Notifications(defaults: UserDefaults()))
        .preferredColorScheme(.dark)
        .dynamicTypeSize(.accessibility5)
}
