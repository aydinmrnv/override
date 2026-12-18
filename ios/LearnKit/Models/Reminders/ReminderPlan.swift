import Foundation

/// Reminder settings (docs/19-screens.md, S39 Reminders).
public struct ReminderSettings: Codable, Hashable, Sendable {
    public var streakEnabled: Bool
    /// Minutes after local midnight, or `nil` for Automatic (the learned time).
    public var customStreakMinutes: Int?
    public var dailyCatchEnabled: Bool

    public init(streakEnabled: Bool = true, customStreakMinutes: Int? = nil, dailyCatchEnabled: Bool = true) {
        self.streakEnabled = streakEnabled
        self.customStreakMinutes = customStreakMinutes
        self.dailyCatchEnabled = dailyCatchEnabled
    }

    public static let `default` = ReminderSettings()
}

/// What the reminder planner needs to know about the learner right now.
public struct ReminderState: Hashable, Sendable {
    public var streak: Int
    public var freezes: Int
    public var goalMetToday: Bool
    public var dailyCatchPlayedToday: Bool
    /// Local practice times (minutes after midnight) on the last active days, newest first.
    public var recentPracticeMinutes: [Int]
    /// When the free trial ends, if the learner is in one.
    public var trialEndsAt: Date?
    /// The annual plan's localized price ("$39.99"), when known.
    public var annualPrice: String?

    public init(
        streak: Int,
        freezes: Int = 0,
        goalMetToday: Bool,
        dailyCatchPlayedToday: Bool,
        recentPracticeMinutes: [Int] = [],
        trialEndsAt: Date? = nil,
        annualPrice: String? = nil
    ) {
        self.streak = streak
        self.freezes = freezes
        self.goalMetToday = goalMetToday
        self.dailyCatchPlayedToday = dailyCatchPlayedToday
        self.recentPracticeMinutes = recentPracticeMinutes
        self.trialEndsAt = trialEndsAt
        self.annualPrice = annualPrice
    }
}

/// One local notification to schedule. Copy never includes the app name (the system shows it).
public struct PlannedReminder: Hashable, Sendable {
    public enum Kind: String, Hashable, Sendable {
        case streak
        case dailyBug = "daily_bug"
        case trialEnd = "trial_end"
    }

    /// Stable per kind and day, so rescheduling replaces instead of duplicating.
    public let id: String
    public let kind: Kind
    public let fireDate: Date
    public let title: String
    public let body: String
    /// `learn://...`
    public let link: String
}

/// Plans local notifications (docs/14-gamification.md, Notifications; docs/19-screens.md,
/// Notifications copy). Pure: the app passes the clock, time zone, and state, and replaces every
/// pending reminder with the result on launch, lesson complete, a Daily Catch result, and a
/// settings change.
///
/// Rules:
/// - At most one streak reminder per day, only on days whose goal is not met yet (today when not
///   met; the next days assume nothing was done). Time: the custom time, else the learned time
///   (median of the last 7 practice times minus 30 minutes, rounded to 15), else 7:00 PM.
/// - Daily Catch at 9:00 AM when enabled and that day's puzzle is unplayed.
/// - Trial ending: once, 2 days before the trial ends.
public enum ReminderPlanner {
    public static let fallbackStreakMinutes = 19 * 60
    public static let dailyCatchMinutes = 9 * 60
    /// Days planned ahead, so reminders still come if the app is not opened.
    public static let daysAhead = 7

    /// The automatic reminder time: median of the last 7 practice times, 30 minutes earlier,
    /// rounded to the nearest 15 minutes. 7:00 PM with no history.
    public static func learnedMinutes(from recent: [Int]) -> Int {
        let times = Array(recent.prefix(7)).sorted()
        guard !times.isEmpty else { return fallbackStreakMinutes }
        let median = times.count.isMultiple(of: 2)
            ? (times[times.count / 2 - 1] + times[times.count / 2]) / 2
            : times[times.count / 2]
        let shifted = median - 30
        let rounded = Int((Double(shifted) / 15).rounded()) * 15
        return min(max(rounded, 0), 24 * 60 - 15)
    }

    public static func plan(
        now: Date,
        timeZone: TimeZone,
        settings: ReminderSettings,
        state: ReminderState,
        dailyName: String
    ) -> [PlannedReminder] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let startOfToday = calendar.startOfDay(for: now)
        var plan: [PlannedReminder] = []
        let streakMinutes = settings.customStreakMinutes ?? learnedMinutes(from: state.recentPracticeMinutes)

        for offset in 0..<daysAhead {
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: startOfToday) else { continue }
            let dayKey = LocalDay(dayStart, in: timeZone).description

            if settings.streakEnabled, !(offset == 0 && state.goalMetToday),
               let fire = calendar.date(byAdding: .minute, value: streakMinutes, to: dayStart), fire > now {
                let (title, body) = streakCopy(offset: offset, state: state)
                plan.append(PlannedReminder(id: "streak-\(dayKey)", kind: .streak, fireDate: fire, title: title, body: body, link: "learn://path"))
            }

            if settings.dailyCatchEnabled, !(offset == 0 && state.dailyCatchPlayedToday),
               let fire = calendar.date(byAdding: .minute, value: dailyCatchMinutes, to: dayStart), fire > now {
                plan.append(PlannedReminder(
                    id: "daily-\(dayKey)", kind: .dailyBug, fireDate: fire,
                    title: "Today's \(dailyName) is live.",
                    body: "Can you catch it faster than everyone else?",
                    link: "learn://daily/play"
                ))
            }
        }

        if let trialEnd = state.trialEndsAt,
           let fire = calendar.date(byAdding: .day, value: -2, to: trialEnd), fire > now {
            let price = state.annualPrice.map { "After that it's \($0)/year. " } ?? ""
            plan.append(PlannedReminder(
                id: "trial-end", kind: .trialEnd, fireDate: fire,
                title: "Your free trial ends in 2 days.",
                body: "\(price)Manage it any time in Settings.",
                link: "learn://path"
            ))
        }
        return plan.sorted { $0.fireDate < $1.fireDate }
    }

    /// Copy for the streak reminder `offset` days from today. Today and tomorrow know the streak;
    /// past tomorrow it has likely ended, so later days invite a fresh start.
    static func streakCopy(offset: Int, state: ReminderState) -> (String, String) {
        let alive: Int
        switch offset {
        case 0: alive = state.streak
        // Tomorrow: the streak lives if today is done, or a freeze covers today.
        case 1: alive = state.goalMetToday || state.freezes > 0 ? state.streak : 0
        default: alive = 0
        }
        guard alive > 0 else { return ("Got 5 minutes?", "One short lesson starts a new streak.") }
        if offset == 0, state.freezes > 0 {
            return ("Your streak misses you.", "You have a freeze, but a lesson is better.")
        }
        return ("Your streak misses you.", "One lesson keeps your \(alive) day streak going.")
    }
}
