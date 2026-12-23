import Brand
import Foundation
import Models
import Observation
import StoreKit
import UIKit
import UserNotifications

/// The notification center calls the service needs, behind a protocol for tests.
nonisolated protocol NotificationCenterClient: Sendable {
    func isAuthorized() async -> Bool
    func pendingIds() async -> [String]
    func remove(ids: [String])
    func add(_ reminder: PlannedReminder) async
}

/// The real center.
nonisolated struct SystemNotificationCenter: NotificationCenterClient {
    func isAuthorized() async -> Bool {
        let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    func pendingIds() async -> [String] {
        await UNUserNotificationCenter.current().pendingNotificationRequests().map(\.identifier)
    }

    func remove(ids: [String]) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    func add(_ reminder: PlannedReminder) async {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        content.userInfo = [Notifications.linkKey: reminder.link, Notifications.kindKey: reminder.kind.rawValue]
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: Notifications.idPrefix + reminder.id, content: content, trigger: trigger)
        )
    }
}

/// Local reminders (docs/19-screens.md, Notifications copy): plans with `ReminderPlanner` and
/// replaces every pending reminder of ours. Settings live in `UserDefaults`.
@Observable
final class Notifications {
    nonisolated static let idPrefix = "reminder."
    nonisolated static let linkKey = "link"
    nonisolated static let kindKey = "kind"
    static let settingsKey = "reminders.settings"

    var settings: ReminderSettings {
        didSet {
            if let data = try? JSONEncoder().encode(settings) { defaults.set(data, forKey: Self.settingsKey) }
        }
    }
    /// Whether the system allows notifications, as of the last reschedule.
    private(set) var isAuthorized = false
    /// True while the system prompt was never shown ("Not now" in onboarding). iOS Settings has
    /// no notification switch for the app until then, so Profile asks instead of linking there.
    private(set) var isUndetermined = false

    @ObservationIgnored private let permission: any NotificationPermission
    @ObservationIgnored private var lastState: ReminderState?
    @ObservationIgnored private let center: any NotificationCenterClient
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var annualPrice: String?

    init(
        center: any NotificationCenterClient = SystemNotificationCenter(),
        permission: any NotificationPermission = SystemNotificationPermission(),
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.center = center
        self.permission = permission
        self.defaults = defaults
        self.now = now
        settings = defaults.data(forKey: Self.settingsKey)
            .flatMap { try? JSONDecoder().decode(ReminderSettings.self, from: $0) } ?? .default
    }

    /// Replaces our pending reminders with a fresh plan. Without permission it only clears.
    func reschedule(state: ReminderState) async {
        lastState = state
        let ours = await center.pendingIds().filter { $0.hasPrefix(Self.idPrefix) }
        center.remove(ids: ours)
        isAuthorized = await center.isAuthorized()
        isUndetermined = isAuthorized ? false : await permission.isUndetermined()
        guard isAuthorized else { return }
        var state = state
        if state.trialEndsAt != nil, state.annualPrice == nil {
            state.annualPrice = await loadAnnualPrice()
        }
        let plan = ReminderPlanner.plan(
            now: now(), timeZone: .current, settings: settings, state: state, dailyName: Brand.dailyPuzzleName
        )
        for reminder in plan { await center.add(reminder) }
    }

    /// Shows the system prompt if it was never shown, then schedules reminders if allowed. Does
    /// nothing once the learner answered: iOS shows the prompt only once.
    func requestPermissionIfNeeded() async {
        guard await permission.isUndetermined() else { return }
        isAuthorized = await permission.request()
        isUndetermined = false
        if let lastState { await reschedule(state: lastState) }
    }

    private func loadAnnualPrice() async -> String? {
        if let annualPrice { return annualPrice }
        let product = try? await Product.products(for: [StoreCatalog.Product.annual.rawValue]).first
        annualPrice = product?.displayPrice
        return annualPrice
    }
}

/// Opens a tapped reminder's `learn://` link, which the tabs handle like a widget tap, and
/// shows reminders while the app is open.
///
/// Uses the completion handler methods on purpose. With the `async` ones, Swift calls iOS's
/// handler on a background thread, and UIKit crashes the app because it needs the main thread.
nonisolated final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationDelegate()

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping @Sendable () -> Void
    ) {
        let link = response.notification.request.content.userInfo[Notifications.linkKey] as? String
        Self.handleTap(link: link, completion: completionHandler)
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping @Sendable (UNNotificationPresentationOptions) -> Void
    ) {
        Task { @MainActor in completionHandler([.banner, .sound]) }
    }

    /// Opens the link, if there is one, then calls `completion`, both on the main thread.
    static func handleTap(
        link: String?,
        open: @escaping @MainActor @Sendable (URL) -> Void = {
            UIApplication.shared.open($0, options: [:], completionHandler: nil)
        },
        completion: @escaping @Sendable () -> Void
    ) {
        Task { @MainActor in
            if let url = link.flatMap({ URL(string: $0) }) { open(url) }
            completion()
        }
    }
}
