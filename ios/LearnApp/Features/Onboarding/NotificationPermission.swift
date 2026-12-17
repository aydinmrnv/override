import UserNotifications

/// Notification permission, behind a protocol so the flow is testable (S4).
nonisolated protocol NotificationPermission: Sendable {
    /// True while the system prompt has never been shown.
    func isUndetermined() async -> Bool
    /// Shows the system prompt. Returns whether the learner allowed notifications.
    func request() async -> Bool
}

/// The real permission, through `UNUserNotificationCenter`.
nonisolated struct SystemNotificationPermission: NotificationPermission {
    func isUndetermined() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus == .notDetermined)
            }
        }
    }

    func request() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }
}
