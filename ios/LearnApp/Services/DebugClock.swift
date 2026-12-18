import Foundation

/// The app's clock. In Debug builds a tester can move it forward whole days from
/// Profile > Tester tools, to check streaks, freezes and heart refills without waiting.
/// Release builds always read the real time.
nonisolated enum DebugClock {
    static let offsetKey = "debug.clockOffsetDays"

    /// Now, plus the tester's offset in Debug builds.
    static func now() -> Date {
        #if DEBUG
        let days = UserDefaults.standard.integer(forKey: offsetKey)
        return Date().addingTimeInterval(TimeInterval(days) * 24 * 60 * 60)
        #else
        return Date()
        #endif
    }

    #if DEBUG
    /// Days the clock is moved forward.
    static var offsetDays: Int {
        get { UserDefaults.standard.integer(forKey: offsetKey) }
        set { UserDefaults.standard.set(newValue, forKey: offsetKey) }
    }
    #endif
}
