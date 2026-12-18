import Foundation

/// Links into the app from widgets and notifications (`learn://...`, docs/19-screens.md).
enum DeepLink: Equatable {
    /// The Learn tab.
    case path
    /// The Daily tab.
    case daily
    /// The Daily tab, then today's Daily Catch.
    case dailyPlay

    init?(url: URL) {
        guard url.scheme == "learn" else { return nil }
        let parts = ([url.host()].compactMap { $0 } + url.pathComponents.filter { $0 != "/" })
        switch parts {
        case ["path"]: self = .path
        case ["daily"]: self = .daily
        case ["daily", "play"]: self = .dailyPlay
        default: return nil
        }
    }

    var url: URL {
        switch self {
        case .path: URL(string: "learn://path")!
        case .daily: URL(string: "learn://daily")!
        case .dailyPlay: URL(string: "learn://daily/play")!
        }
    }
}
