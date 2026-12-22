import Foundation
import Testing
@testable import LearnApp

/// One request `Analytics` sent, reduced to what the tests check.
private struct SentBatch: Sendable {
    let apiKey: String?
    let events: [String]
    let url: URL?
}

/// Collects the requests `Analytics` would send.
private actor SentRequests {
    private(set) var batches: [SentBatch] = []
    var fails = false

    func record(_ request: URLRequest) throws {
        if fails { throw URLError(.notConnectedToInternet) }
        let body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        let batch = body?["batch"] as? [[String: Any]] ?? []
        batches.append(SentBatch(apiKey: body?["api_key"] as? String, events: batch.compactMap { $0["event"] as? String }, url: request.url))
    }

    func setFails(_ value: Bool) { fails = value }
    var count: Int { batches.count }
}

private func freshDefaults() -> UserDefaults {
    let name = "analytics-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

private let config = Analytics.Config(apiKey: "phc_test", host: URL(string: "https://us.i.posthog.com")!)

@MainActor
struct AnalyticsTests {
    /// Every event in docs/17-operations.md, with realistic values.
    static let everyEvent: [AnalyticsEvent] = [
        .appOpen(isFirstOpen: true),
        .onboardingStep(step: "built_so_far", answer: "somethingSmall"),
        .onboardingComplete(durationSeconds: 95),
        .lessonStart(lessonId: "u01-l01", isReplay: false),
        .lessonComplete(lessonId: "u01-l01", isReplay: false, accuracy: 80, durationSeconds: 240, xp: 25),
        .lessonQuit(lessonId: "u01-l01", exerciseIndex: 3),
        .exerciseAnswer(type: "fillBlank", lessonId: "u01-l01", correct: true, durationMs: 4200, isFallback: false),
        .teachCardView(lessonId: "u01-l01", cardId: "tc_u01_0001"),
        .checkpointResult(unitId: "u02", score: 86, passed: true, isTestOut: false),
        .bossStepResult(unitId: "u02", step: 1, passed: true),
        .aiRequest(kind: "prompt_duel", result: "ok", latencyMs: 900),
        .heartsEmpty(lessonId: "u01-l02"),
        .sparksEmpty(context: "prompt_duel"),
        .paywallView(trigger: "hearts"),
        .purchase(productId: "one.nullstack.learn.pro.annual", isTrial: true),
        .sparkPackPurchase(productId: "one.nullstack.learn.sparks.small"),
        .streakExtended(length: 4),
        .streakLost(length: 9),
        .streakFreezeUsed(source: "paid"),
        .streakMilestone(length: 7),
        .dailyBugComplete(solved: true, timeMs: 30_000, percentile: 12, kind: "hallucination"),
        .shareTap(kind: "milestone"),
        .notificationOpen(kind: "streak"),
        .signIn(method: "apple"),
        .accountDeleted,
    ]

    @Test func eventNamesAreSnakeCase() {
        for event in Self.everyEvent {
            #expect(event.name.allSatisfy { $0.isLowercase || $0 == "_" }, "\(event.name)")
        }
        #expect(Set(Self.everyEvent.map(\.name)).count == Self.everyEvent.count)
    }

    @Test func noEventPropertyCarriesFreeText() {
        for event in Self.everyEvent {
            for (key, value) in event.properties {
                if case .id(let text) = value {
                    #expect(AnalyticsValue.isIdentifier(text), "\(event.name).\(key) is not an identifier: \(text)")
                }
            }
        }
    }

    @Test func learnerTypedTextIsDropped() {
        // Anything a person could type (spaces, punctuation, long text) never leaves the device.
        let typed = ["Summarize this for my boss", "my email is a@b.com", "héllo", String(repeating: "a", count: 65), ""]
        for text in typed {
            #expect(AnalyticsValue.id(text).jsonValue == nil, "\(text)")
            let record = Analytics.record(.sparksEmpty(context: text), distinctId: "id", at: .now)
            let properties = record["properties"] as? [String: Any]
            #expect(properties?["context"] == nil)
        }
        #expect(AnalyticsValue.id("u01-l01").jsonValue as? String == "u01-l01")
    }

    @Test func recordIsAnonymous() throws {
        let record = Analytics.record(.lessonStart(lessonId: "u01-l01", isReplay: true), distinctId: "install-1", at: .now)
        #expect(record["event"] as? String == "lesson_start")
        let properties = try #require(record["properties"] as? [String: Any])
        #expect(properties["distinct_id"] as? String == "install-1")
        #expect(properties["$process_person_profile"] as? Bool == false)
        #expect(properties["$geoip_disable"] as? Bool == true)
        #expect(properties["lesson_id"] as? String == "u01-l01")
        #expect(properties["is_replay"] as? Bool == true)
        #expect(properties["$ip"] == nil)
    }

    @Test func offWithoutAKey() {
        let analytics = Analytics(config: nil, defaults: freshDefaults())
        analytics.track(.appOpen(isFirstOpen: true))
        #expect(!analytics.isEnabled)
        #expect(analytics.queue.isEmpty)
    }

    @Test func optOutStopsTracking() {
        let defaults = freshDefaults()
        let analytics = Analytics(config: config, defaults: defaults)
        defaults.set(false, forKey: Analytics.enabledKey)
        analytics.track(.appOpen(isFirstOpen: true))
        #expect(analytics.queue.isEmpty)
        defaults.set(true, forKey: Analytics.enabledKey)
        analytics.track(.appOpen(isFirstOpen: false))
        #expect(analytics.queue.count == 1)
        analytics.optOutChanged(enabled: false)
        #expect(analytics.queue.isEmpty)
    }

    @Test func installIdIsRandomAndResettable() {
        let analytics = Analytics(config: config, defaults: freshDefaults())
        let first = analytics.installId
        #expect(UUID(uuidString: first) != nil)
        #expect(analytics.installId == first)
        analytics.resetInstallId()
        #expect(analytics.installId != first)
    }

    @Test func flushSendsABatchAndKeepsEventsWhenOffline() async throws {
        let sent = SentRequests()
        let analytics = Analytics(config: config, defaults: freshDefaults(), transport: { request in
            try await sent.record(request)
        })
        await sent.setFails(true)
        analytics.track(.appOpen(isFirstOpen: true))
        analytics.track(.paywallView(trigger: "hearts"))
        await analytics.flush()
        #expect(analytics.queue.count == 2)
        #expect(await sent.count == 0)

        await sent.setFails(false)
        await analytics.flush()
        #expect(analytics.queue.isEmpty)
        let batch = try #require(await sent.batches.first)
        #expect(batch.apiKey == "phc_test")
        #expect(batch.events == ["app_open", "paywall_view"])
        #expect(batch.url?.absoluteString == "https://us.i.posthog.com/batch/")
    }

    @Test func queueIsCapped() {
        let analytics = Analytics(config: config, defaults: freshDefaults(), transport: { _ in throw URLError(.notConnectedToInternet) })
        for index in 0..<(Analytics.maxQueued + 30) {
            analytics.track(.streakExtended(length: index))
        }
        #expect(analytics.queue.count <= Analytics.maxQueued)
    }

    @Test func configReadsThePostHogKey() throws {
        var info: [String: Any] = [AppConfig.Key.apiBaseURL: "https://example.supabase.co"]
        #expect(try #require(AppConfig(infoDictionary: info)).postHogAPIKey == nil)
        info[AppConfig.Key.postHogAPIKey] = "$(POSTHOG_API_KEY)"
        #expect(try #require(AppConfig(infoDictionary: info)).postHogAPIKey == nil)
        info[AppConfig.Key.postHogAPIKey] = "phc_abc"
        info[AppConfig.Key.postHogHost] = "https://eu.i.posthog.com"
        let loaded = try #require(AppConfig(infoDictionary: info))
        #expect(loaded.postHogAPIKey == "phc_abc")
        #expect(loaded.postHogHost?.host() == "eu.i.posthog.com")
        #expect(Analytics.live(config: loaded).isConfigured)
        #expect(!Analytics.live(config: nil).isConfigured)
    }
}
