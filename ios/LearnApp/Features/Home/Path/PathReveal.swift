import Foundation

/// Keeps the path as the learner left it while a lesson covers it, so what the lesson changed can
/// play out in front of them once it closes (docs/19-screens.md, S8, "After a lesson").
nonisolated struct PathReveal: Hashable, Sendable {
    /// The completed lessons when the lesson opened. Nil when nothing covers the path.
    private(set) var heldIds: Set<String>?

    /// The completed lessons the path shows now.
    func shown(completed: Set<String>) -> Set<String> { heldIds ?? completed }

    /// A lesson opened over the path. A second call before `release` keeps the first state.
    mutating func hold(completed: Set<String>) {
        if heldIds == nil { heldIds = completed }
    }

    /// The path is on screen again and shows the real progress.
    mutating func release() { heldIds = nil }

    /// Whether `release` would change anything on the path.
    func hasNews(completed: Set<String>) -> Bool {
        heldIds.map { $0 != completed } ?? false
    }
}
