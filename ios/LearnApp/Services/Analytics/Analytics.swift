import Foundation
import SwiftUI

/// Anonymous product analytics through PostHog Cloud (docs/17-operations.md, Analytics).
///
/// - Off until `POSTHOG_API_KEY` is set in the xcconfig secrets: with no key nothing is queued
///   or sent, so CI, previews, and tester builds without a key stay silent.
/// - Identity is a random install UUID, never the Supabase user id, email, or name.
/// - No autocapture, no session replay, no person profiles, GeoIP disabled. Turn on
///   "Discard client IP data" in the PostHog project settings so the IP is never stored.
/// - The learner can opt out in Profile > Settings ("Share anonymous usage data").
///
/// Events are batched in memory and sent to the `/batch/` endpoint, with no SDK. A failed
/// send keeps the events for the next try (up to `maxQueued`), so offline use loses nothing
/// until the app is closed.
@MainActor
final class Analytics {
    /// `@AppStorage` key for the opt-out toggle.
    static let enabledKey = "settings.shareAnalytics"
    static let enabledByDefault = true
    static let installIdKey = "analytics.installId"

    /// Sends when this many events are waiting.
    static let batchSize = 20
    /// The most events kept while offline. The oldest are dropped first.
    static let maxQueued = 200

    nonisolated struct Config: Equatable, Sendable {
        let apiKey: String
        let host: URL
    }

    /// Sends one batch body. Tests replace it.
    typealias Transport = @Sendable (URLRequest) async throws -> Void

    private let config: Config?
    private let defaults: UserDefaults
    private let transport: Transport
    private let now: () -> Date
    private(set) var queue: [[String: Any]] = []
    private var isSending = false

    /// A client that never records anything (previews, missing key).
    static let disabled = Analytics(config: nil)

    init(config: Config?, defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }, transport: Transport? = nil) {
        self.config = config
        self.defaults = defaults
        self.now = now
        self.transport = transport ?? { request in
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
        }
    }

    /// From the app's build configuration. Disabled when no key is set.
    static func live(config: AppConfig?) -> Analytics {
        guard let key = config?.postHogAPIKey, let host = config?.postHogHost else { return .disabled }
        return Analytics(config: Config(apiKey: key, host: host))
    }

    var isConfigured: Bool { config != nil }

    /// The learner's choice in Settings.
    var isEnabled: Bool {
        isConfigured && (defaults.object(forKey: Self.enabledKey) as? Bool ?? Self.enabledByDefault)
    }

    /// The random install id, created on first use. Reset with `resetInstallId()`.
    var installId: String {
        if let id = defaults.string(forKey: Self.installIdKey) { return id }
        let id = UUID().uuidString.lowercased()
        defaults.set(id, forKey: Self.installIdKey)
        return id
    }

    /// A new anonymous id, for "start over" and account deletion.
    func resetInstallId() {
        defaults.removeObject(forKey: Self.installIdKey)
        queue.removeAll()
    }

    /// Queues `event` and sends a batch when it is full. Does nothing when disabled.
    func track(_ event: AnalyticsEvent) {
        guard isEnabled else { return }
        queue.append(Self.record(event, distinctId: installId, at: now()))
        if queue.count > Self.maxQueued { queue.removeFirst(queue.count - Self.maxQueued) }
        if queue.count >= Self.batchSize { Task { await flush() } }
    }

    /// Sends everything queued. Call when the app goes to the background.
    func flush() async {
        guard let config, isEnabled, !queue.isEmpty, !isSending else { return }
        isSending = true
        defer { isSending = false }
        let batch = queue
        guard let request = Self.request(batch: batch, config: config) else { return }
        do {
            try await transport(request)
            queue.removeFirst(min(batch.count, queue.count))
        } catch {
            // Kept for the next flush.
        }
    }

    /// Opting out drops whatever is waiting.
    func optOutChanged(enabled: Bool) {
        if !enabled { queue.removeAll() }
    }

    // MARK: - Wire format

    nonisolated static func record(_ event: AnalyticsEvent, distinctId: String, at date: Date) -> [String: Any] {
        var properties: [String: Any] = event.properties.compactMapValues(\.jsonValue)
        properties["distinct_id"] = distinctId
        properties["$process_person_profile"] = false
        properties["$geoip_disable"] = true
        properties["$lib"] = "learn-ios"
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            properties["$app_version"] = version
        }
        return [
            "event": event.name,
            "properties": properties,
            "timestamp": date.formatted(.iso8601),
        ]
    }

    nonisolated static func request(batch: [[String: Any]], config: Config) -> URLRequest? {
        let body: [String: Any] = ["api_key": config.apiKey, "batch": batch]
        guard let data = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        var request = URLRequest(url: config.host.appending(path: "batch/"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = data
        request.timeoutInterval = 15
        return request
    }
}

nonisolated private struct AnalyticsKey: EnvironmentKey {
    // SwiftUI reads the environment on the main actor.
    static var defaultValue: Analytics { MainActor.assumeIsolated { Analytics.disabled } }
}

extension EnvironmentValues {
    /// The app's analytics client. Previews and tests get a disabled one.
    var analytics: Analytics {
        get { self[AnalyticsKey.self] }
        set { self[AnalyticsKey.self] = newValue }
    }
}
