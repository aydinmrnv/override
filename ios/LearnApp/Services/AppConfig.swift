import Foundation

/// Build-time configuration injected from the xcconfig files through Info.plist.
/// Values come from `ios/Config/{Debug,Release}.xcconfig` (placeholders) and the
/// gitignored `Secrets.*.xcconfig` overrides.
nonisolated struct AppConfig: Equatable, Sendable {
    let apiBaseURL: URL
    let supabaseAnonKey: String

    enum Key {
        static let apiBaseURL = "APIBaseURL"
        static let supabaseAnonKey = "SupabaseAnonKey"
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
