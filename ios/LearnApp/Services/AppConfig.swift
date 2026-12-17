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

    var termsURL: URL? { websiteURL?.appending(path: "terms/") }
    var privacyURL: URL? { websiteURL?.appending(path: "privacy/") }

    enum Key {
        static let apiBaseURL = "APIBaseURL"
        static let supabaseAnonKey = "SupabaseAnonKey"
        static let revenueCatAPIKey = "RevenueCatAPIKey"
        static let websiteURL = "WebsiteBaseURL"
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
        let revenueCatKey = (infoDictionary[Key.revenueCatAPIKey] as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        // An unexpanded "$(REVENUECAT_API_KEY)" means the build setting is missing.
        revenueCatAPIKey = revenueCatKey.isEmpty || revenueCatKey.contains("$(") ? nil : revenueCatKey
        websiteURL = (infoDictionary[Key.websiteURL] as? String)
            .flatMap(URL.init(string:))
            .flatMap { $0.scheme == "https" && $0.host() != nil ? $0 : nil }
    }

    static func load(from bundle: Bundle = .main) -> AppConfig? {
        AppConfig(infoDictionary: bundle.infoDictionary ?? [:])
    }
}
