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

    // MARK: - Streak end

    private func day(_ string: String) -> LocalDay { LocalDay(string)! }

    /// Noon on `day` where the test runs: the widget reads the device time zone.
    private func localNoon(_ day: LocalDay) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))!
    }

    @Test func aStreakIsAliveForOneDayPlusItsFreezes() {
        #expect(Streak().aliveThrough == nil)
        for freezes in 0...2 {
            let streak = Streak(current: 5, lastActiveDay: day("2026-12-30"), freezes: freezes)
            let last = streak.aliveThrough!
            #expect(last == day("2026-12-31").adding(days: freezes))
            #expect(streak.length(on: last) == 5)
            #expect(streak.length(on: last.adding(days: 1)) == 0)
        }
    }

    @Test func theAppPublishesTheLastDayOfTheStreak() throws {
        let widget = shared()
        let container = try ProgressSchema.container(inMemory: true)
        let store = ProgressStore(container: container, defaults: shared(), sharedDefaults: widget,
                                  now: { self.noon }, timeZone: { TimeZone(identifier: "UTC")! })
        #expect(widget.string(forKey: WidgetKeys.streakAliveThrough) == nil)
        store.recordLessonCompletion(lessonId: "l1", xp: 10, accuracyPercent: 100, isReplay: false)
        #expect(widget.string(forKey: WidgetKeys.streakAliveThrough) == "2026-12-19")
    }

    @Test func theWidgetDropsAStreakThatEndedAndKeepsAFrozenOne() {
        let widget = shared()
        let streak = Streak(current: 12, lastActiveDay: day("2026-12-18"), freezes: 1)
        widget.set(12, forKey: WidgetKeys.streak)
        widget.set(streak.aliveThrough!.description, forKey: WidgetKeys.streakAliveThrough)
        #expect(WidgetData.load(on: localNoon(day("2026-12-19")), from: widget).streak == 12)
        // The 19th was missed: the freeze covers it.
        #expect(WidgetData.load(on: localNoon(day("2026-12-20")), from: widget).streak == 12)
        #expect(WidgetData.load(on: localNoon(day("2026-12-21")), from: widget).streak == 0)
    }

    @Test func theTimelineChangesWhenTheStreakEnds() {
        let widget = shared()
        let start = localNoon(day("2026-12-18"))
        #expect(WidgetData.entryDates(from: start, defaults: widget).count == 2)
        widget.set(12, forKey: WidgetKeys.streak)
        widget.set("2026-12-20", forKey: WidgetKeys.streakAliveThrough)
        let dates = WidgetData.entryDates(from: start, defaults: widget)
        #expect(dates.map(WidgetData.dayString) == ["2026-12-18", "2026-12-19", "2026-12-21"])
        #expect(dates.map { WidgetData.load(on: $0, from: widget).streak } == [12, 12, 0])
    }

    // MARK: - Teaser

    @Test func theTeaserPutsEachSourceLineOnItsOwnLine() throws {
        let item = PromptingPreviewData.spotHallucination
        let payload = item.payload
        let source = [
            TextSpan(id: "s1", text: "First line", role: .source),
            TextSpan(id: "s2", text: "Second line ", role: .source, startsParagraph: true),
            TextSpan(id: "s3", text: " Third line", role: .source),
        ]
        #expect(DailyCatchPuzzle.teaser(source: source) == "First line\nSecond line\nThird line")
        // In a run the text stays as written, only without blank lines.
        #expect(DailyCatchPuzzle.sourceText(source) == "First line\nSecond line  Third line")
        #expect(DailyCatchPuzzle.hallucination(item).teaser == DailyCatchPuzzle.teaser(source: payload.source))

        // Every item in the pool: as many lines as the source has.
        let bundled = try #require(DailyCatchSchedule.bundled())
        for id in bundled.pools[.hallucination] ?? [] {
            let slot = DailyCatchSlot(day: day("2026-12-18"), number: 18, kind: .hallucination, itemId: id)
            guard case .hallucination(let item)? = DailyCatchPuzzle(slot: slot) else {
                Issue.record("\(id) is not playable")
                continue
            }
            let lines = DailyCatchPuzzle.hallucination(item).teaser.split(separator: "\n")
            #expect(lines.count == item.payload.source.count, "\(id)")
        }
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
