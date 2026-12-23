import Foundation
import Models
import Testing
@testable import LearnApp

private let utc = TimeZone(identifier: "UTC")!
private func at(_ iso: String) -> Date { try! Date(iso, strategy: .iso8601) }

private func plan(
    now: String = "2026-12-18T08:00:00Z",
    settings: ReminderSettings = .default,
    state: ReminderState = ReminderState(streak: 4, goalMetToday: false, dailyCatchPlayedToday: false)
) -> [PlannedReminder] {
    ReminderPlanner.plan(now: at(now), timeZone: utc, settings: settings, state: state, dailyName: "Daily Catch")
}

struct ReminderPlannerTests {
    @Test func neverMoreThanOneStreakReminderADay() {
        let streak = plan().filter { $0.kind == .streak }
        let days = streak.map { LocalDay($0.fireDate, in: utc) }
        #expect(Set(days).count == days.count)
        #expect(streak.count == ReminderPlanner.daysAhead)
    }

    @Test func goalMetTodaySkipsTodaysStreakReminder() {
        let state = ReminderState(streak: 4, goalMetToday: true, dailyCatchPlayedToday: false)
        let first = plan(state: state).first { $0.kind == .streak }
        #expect(first?.id == "streak-2026-12-19")
        #expect(first?.body == "One lesson keeps your 4 day streak going.")
    }

    @Test func streakReminderDefaultsToSevenPmAndCopyFollowsTheStreak() {
        let today = plan().first { $0.kind == .streak }
        #expect(today?.fireDate == at("2026-12-18T19:00:00Z"))
        #expect(today?.title == "Your streak misses you.")
        #expect(today?.link == "learn://path")
        // Two days out the streak has ended unless a lesson happened: a fresh start.
        #expect(plan().filter { $0.kind == .streak }.last?.title == "Got 5 minutes?")
        let fresh = plan(state: ReminderState(streak: 0, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(fresh.first { $0.kind == .streak }?.body == "One short lesson starts a new streak.")
        let freeze = plan(state: ReminderState(streak: 4, freezes: 1, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(freeze.first { $0.kind == .streak }?.body == "You have a freeze, but a lesson is better.")
    }

    @Test func learnedTimeIsTheMedianMinusThirtyRoundedToFifteen() {
        #expect(ReminderPlanner.learnedMinutes(from: []) == 19 * 60)
        #expect(ReminderPlanner.learnedMinutes(from: [20 * 60, 21 * 60, 22 * 60]) == 20 * 60 + 30)
        #expect(ReminderPlanner.learnedMinutes(from: [8 * 60 + 7]) == 7 * 60 + 30)
        #expect(ReminderPlanner.learnedMinutes(from: [10, 20]) == 0)
        let state = ReminderState(streak: 1, goalMetToday: false, dailyCatchPlayedToday: false, recentPracticeMinutes: [21 * 60])
        #expect(plan(state: state).first { $0.kind == .streak }?.fireDate == at("2026-12-18T20:30:00Z"))
    }

    @Test func customTimeAndTogglesAreRespected() {
        var settings = ReminderSettings(customStreakMinutes: 7 * 60 + 15)
        #expect(plan(now: "2026-12-18T07:30:00Z", settings: settings).first { $0.kind == .streak }?.id == "streak-2026-12-19")
        settings = ReminderSettings(streakEnabled: false, dailyCatchEnabled: false)
        #expect(plan(settings: settings).isEmpty)
    }

    @Test func dailyCatchAtNineUnlessPlayed() {
        let daily = plan(now: "2026-12-18T06:00:00Z").filter { $0.kind == .dailyBug }
        #expect(daily.first?.fireDate == at("2026-12-18T09:00:00Z"))
        #expect(daily.first?.title == "Today's Daily Catch is live.")
        #expect(daily.first?.link == "learn://daily/play")
        let played = plan(now: "2026-12-18T06:00:00Z", state: ReminderState(streak: 0, goalMetToday: false, dailyCatchPlayedToday: true))
        #expect(played.first { $0.kind == .dailyBug }?.id == "daily-2026-12-19")
    }

    @Test func trialEndingTwoDaysBefore() {
        let state = ReminderState(streak: 0, goalMetToday: true, dailyCatchPlayedToday: true,
                                  trialEndsAt: at("2026-12-28T10:00:00Z"), annualPrice: "$39.99")
        let trial = plan(state: state).first { $0.kind == .trialEnd }
        #expect(trial?.fireDate == at("2026-12-26T10:00:00Z"))
        #expect(trial?.body == "After that it's $39.99/year. Manage it any time in Settings.")
        let soon = ReminderState(streak: 0, goalMetToday: true, dailyCatchPlayedToday: true, trialEndsAt: at("2026-12-19T10:00:00Z"))
        #expect(plan(state: soon).allSatisfy { $0.kind != .trialEnd })
    }

    @Test func copyHasNoAppNameOrEmDash() {
        let all = plan(state: ReminderState(streak: 3, goalMetToday: false, dailyCatchPlayedToday: false, trialEndsAt: at("2027-01-10T00:00:00Z")))
        for reminder in all {
            #expect(!(reminder.title + reminder.body).contains("\u{2014}"))
            #expect(!(reminder.title + reminder.body).contains("Override"))
        }
    }
}

/// A recording notification center.
nonisolated private final class StubCenter: NotificationCenterClient, @unchecked Sendable {
    var authorized = true
    var pending: [String] = ["reminder.old", "someone-else"]
    private(set) var removed: [String] = []
    private(set) var added: [PlannedReminder] = []

    func isAuthorized() async -> Bool { authorized }
    func pendingIds() async -> [String] { pending }
    func remove(ids: [String]) { removed += ids }
    func add(_ reminder: PlannedReminder) async { added.append(reminder) }
}

/// A scripted system prompt.
nonisolated private final class StubPermission: NotificationPermission, @unchecked Sendable {
    private let center: StubCenter
    private var undetermined: Bool
    private let allows: Bool
    private(set) var requests = 0

    init(center: StubCenter, undetermined: Bool, allows: Bool = true) {
        self.center = center
        self.undetermined = undetermined
        self.allows = allows
    }

    func isUndetermined() async -> Bool { undetermined }
    func request() async -> Bool {
        requests += 1
        undetermined = false
        center.authorized = allows
        return allows
    }
}

@MainActor
struct NotificationsServiceTests {
    private func defaults() -> UserDefaults {
        let name = "reminders.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    @Test func rescheduleReplacesOnlyOurReminders() async {
        let center = StubCenter()
        let service = Notifications(center: center, defaults: defaults(), now: { at("2026-12-18T08:00:00Z") })
        await service.reschedule(state: ReminderState(streak: 2, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(center.removed == ["reminder.old"])
        #expect(!center.added.isEmpty)
    }

    @Test func withoutPermissionNothingIsAdded() async {
        let center = StubCenter()
        center.authorized = false
        let permission = StubPermission(center: center, undetermined: false)
        let service = Notifications(center: center, permission: permission, defaults: defaults())
        await service.reschedule(state: ReminderState(streak: 2, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(center.added.isEmpty)
        #expect(!service.isAuthorized)
    }

    @Test(arguments: [true, false])
    func aLearnerWhoSkippedThePromptCanGetItFromProfile(allows: Bool) async {
        let center = StubCenter()
        center.authorized = false
        let permission = StubPermission(center: center, undetermined: true, allows: allows)
        let service = Notifications(
            center: center, permission: permission, defaults: defaults(), now: { at("2026-12-18T08:00:00Z") }
        )
        await service.reschedule(state: ReminderState(streak: 2, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(service.isUndetermined)

        await service.requestPermissionIfNeeded()
        #expect(permission.requests == 1)
        #expect(!service.isUndetermined)
        #expect(service.isAuthorized == allows)
        #expect(center.added.isEmpty == !allows)
    }

    @Test func aDeniedLearnerIsNotAskedAgain() async {
        let center = StubCenter()
        center.authorized = false
        let permission = StubPermission(center: center, undetermined: false)
        let service = Notifications(center: center, permission: permission, defaults: defaults())
        await service.reschedule(state: ReminderState(streak: 2, goalMetToday: false, dailyCatchPlayedToday: false))
        #expect(!service.isUndetermined)
        await service.requestPermissionIfNeeded()
        #expect(permission.requests == 0)
    }

    @Test func settingsSurviveRelaunch() {
        let store = defaults()
        let first = Notifications(center: StubCenter(), defaults: store)
        first.settings.dailyCatchEnabled = false
        first.settings.customStreakMinutes = 600
        let second = Notifications(center: StubCenter(), defaults: store)
        #expect(second.settings == ReminderSettings(streakEnabled: true, customStreakMinutes: 600, dailyCatchEnabled: false))
    }
}

struct NotificationDelegateTests {
    /// iOS crashes the app when its handler is called off the main thread.
    @Test(arguments: ["learn://daily/play", nil])
    @MainActor func aTapFinishesOnTheMainThread(link: String?) async {
        let opened = OpenedLinks()
        let finishedOnMain = await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                NotificationDelegate.handleTap(link: link, open: { opened.urls.append($0) }) {
                    continuation.resume(returning: Thread.isMainThread)
                }
            }
        }
        #expect(finishedOnMain)
        #expect(opened.urls.map(\.absoluteString) == [link].compactMap(\.self))
    }
}

@MainActor private final class OpenedLinks {
    var urls: [URL] = []
}
