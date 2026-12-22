import Foundation

/// Build-time configuration injected from the xcconfig files through Info.plist.
/// Values come from `ios/Config/{Debug,Release}.xcconfig` (placeholders) and the
/// gitignored `Secrets.*.xcconfig` overrides.
nonisolated struct AppConfig: Equatable, Sendable {
    let apiBaseURL: URL
    let supabaseAnonKey: String
    /// RevenueCat's public Apple SDK key (`appl_...`). It is designed to ship in apps
    /// and grants no secret access. Nil when not set, so the app falls back to
    /// plain StoreKit (local StoreKit testing, CI, previews).
    let revenueCatAPIKey: String?
    /// The public website (`/terms/`, `/privacy/`, `/support/`). Nil until it is set.
    let websiteURL: URL?
    /// PostHog's public project key (`phc_...`), which is designed to ship in apps. Nil when not
    /// set, and analytics stays off.
    let postHogAPIKey: String?
    /// PostHog Cloud ingestion host (`https://us.i.posthog.com` or `https://eu.i.posthog.com`).
    let postHogHost: URL?

    var termsURL: URL? { websiteURL?.appending(path: "terms/") }
    var privacyURL: URL? { websiteURL?.appending(path: "privacy/") }
    var supportURL: URL? { websiteURL?.appending(path: "support/") }

    /// The version and build for Profile, for example "1.2 (34)". Nil when either is missing.
    static func versionText(infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:]) -> String? {
        guard let version = infoDictionary["CFBundleShortVersionString"] as? String,
              let build = infoDictionary["CFBundleVersion"] as? String
        else { return nil }
        return "\(version) (\(build))"
    }

    /// Terms of Use for the paywall and Profile: our own page when the website is set, otherwise
    /// Apple's standard EULA, so the paywall always carries a Terms link (App Review).
    var paywallTermsURL: URL { Self.paywallTermsURL(for: self) }

    /// Works without a config too (a build with no API base URL still shows Terms).
    static func paywallTermsURL(for config: AppConfig?) -> URL {
        config?.termsURL ?? appleStandardEULA
    }

    /// Apple's Licensed Application End User License Agreement.
    static let appleStandardEULA = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    enum Key {
        static let apiBaseURL = "APIBaseURL"
        static let supabaseAnonKey = "SupabaseAnonKey"
        static let revenueCatAPIKey = "RevenueCatAPIKey"
        static let websiteURL = "WebsiteBaseURL"
        static let postHogAPIKey = "PostHogAPIKey"
        static let postHogHost = "PostHogHost"
    }

    /// Returns nil if the base URL is missing or invalid.
    init?(infoDictionary: [String: Any]) {
        guard
            let urlString = infoDictionary[Key.apiBaseURL] as? String,
            let url = URL(string: urlString),
            url.scheme != nil,
            url.host() != nil
        else { return nil }
        apiBaseURL = url
        supabaseAnonKey = infoDictionary[Key.supabaseAnonKey] as? String ?? ""
        revenueCatAPIKey = Self.setting(infoDictionary[Key.revenueCatAPIKey])
        postHogAPIKey = Self.setting(infoDictionary[Key.postHogAPIKey])
        postHogHost = Self.setting(infoDictionary[Key.postHogHost])
            .flatMap(URL.init(string:))
            .flatMap { $0.scheme == "https" && $0.host() != nil ? $0 : nil }
        websiteURL = (infoDictionary[Key.websiteURL] as? String)
            .flatMap(URL.init(string:))
            .flatMap { $0.scheme == "https" && $0.host() != nil ? $0 : nil }
    }

    /// A trimmed build setting, or nil when it is empty or unexpanded ("$(NAME)" means the build
    /// setting is missing).
    private static func setting(_ value: Any?) -> String? {
        let text = (value as? String ?? "").trimmingCharacters(in: .whitespaces)
        return text.isEmpty || text.contains("$(") ? nil : text
    }

    /// The Supabase project root. `API_BASE_URL` may be the root or `<root>/functions/v1`.
    var supabaseURL: URL {
        let path = apiBaseURL.path()
        if path.hasSuffix("/functions/v1") || path.hasSuffix("/functions/v1/") {
            return apiBaseURL.deletingLastPathComponent().deletingLastPathComponent()
        }
        return apiBaseURL
    }

    /// `<root>/functions/v1`, for `APIClient`.
    var functionsURL: URL { supabaseURL.appending(path: "functions/v1") }

    /// `<root>/auth/v1`, for `AuthClient`.
    var authURL: URL { supabaseURL.appending(path: "auth/v1") }

    static func load(from bundle: Bundle = .main) -> AppConfig? {
        AppConfig(infoDictionary: bundle.infoDictionary ?? [:])
    }
}
