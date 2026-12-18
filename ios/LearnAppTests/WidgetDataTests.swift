import Foundation
import Models
import Testing
@testable import LearnApp

@MainActor
struct WidgetDataTests {
    private func shared() -> UserDefaults {
        let name = "widget.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private let schedule = DailyCatchSchedule(epoch: LocalDay(year: 2026, month: 12, day: 1), pools: [.hallucination: ["h1"]])
    private let noon = try! Date("2026-12-18T12:00:00Z", strategy: .iso8601)

    @Test func dailyCatchPublishesTodayForTheWidget() throws {
        let widget = shared()
        let store = DailyCatchStore(
            schedule: schedule, defaults: shared(), sharedDefaults: widget, teaser: { _ in "Source line" },
            now: { self.noon }, timeZone: { TimeZone(identifier: "UTC")! }
        )
        #expect(widget.string(forKey: WidgetKeys.dailyDay) == "2026-12-18")
        #expect(widget.integer(forKey: WidgetKeys.dailyNumber) == 18)
        #expect(widget.string(forKey: WidgetKeys.dailyState) == "unplayed")
        #expect(widget.string(forKey: WidgetKeys.dailyTeaser) == "Source line")

        store.record(try #require(store.today), solved: true, timeMs: 14_000)
        #expect(widget.string(forKey: WidgetKeys.dailyState) == "solved")
        #expect(widget.integer(forKey: WidgetKeys.dailyTimeMs) == 14_000)
        #expect(widget.object(forKey: WidgetKeys.dailyTopPercent) == nil)
    }

    @Test func aLessonUpdatesTheStreakWidget() throws {
        let widget = shared()
        let container = try ProgressSchema.container(inMemory: true)
        let store = ProgressStore(container: container, defaults: shared(), sharedDefaults: widget,
                                  now: { self.noon }, timeZone: { TimeZone(identifier: "UTC")! })
        #expect(widget.bool(forKey: WidgetKeys.goalMetToday) == false)
        store.recordLessonCompletion(lessonId: "l1", xp: 10, accuracyPercent: 100, isReplay: false)
        #expect(widget.integer(forKey: WidgetKeys.streak) == 1)
        #expect(widget.bool(forKey: WidgetKeys.goalMetToday))
        #expect(widget.string(forKey: WidgetKeys.goalDay) == "2026-12-18")
    }

    @Test func deepLinksParse() {
        #expect(DeepLink(url: URL(string: "learn://path")!) == .path)
        #expect(DeepLink(url: URL(string: "learn://daily")!) == .daily)
        #expect(DeepLink(url: URL(string: "learn://daily/play")!) == .dailyPlay)
        #expect(DeepLink(url: URL(string: "learn://nope")!) == nil)
        #expect(DeepLink(url: URL(string: "https://daily/play")!) == nil)
        for link in [DeepLink.path, .daily, .dailyPlay] {
            #expect(DeepLink(url: link.url) == link)
        }
    }

    @Test func playRequestIsConsumedOnce() {
        let store = DailyCatchStore(schedule: schedule, defaults: shared())
        store.requestPlay()
        #expect(store.playRequested)
    }
}
