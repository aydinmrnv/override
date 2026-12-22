import Foundation

/// The numbers the Home Screen widgets show, shared through the App Group
/// (`SharedContainer.sharedDefaults()`). The widget extension links only `Brand` and
/// `DesignSystem`, so it reads these plain keys itself (`LearnWidgets/WidgetData.swift`);
/// keep both sides in step.
public enum WidgetKeys {
    /// Int: the streak length today.
    public static let streak = "widget.streak"
    /// String "YYYY-MM-DD": the last day the streak still shows if no lesson is done, counting
    /// freezes. Missing when there is no streak.
    public static let streakAliveThrough = "widget.streakAliveThrough"
    /// Bool: today's daily goal is met.
    public static let goalMetToday = "widget.goalMetToday"
    /// String "YYYY-MM-DD": the day `goalMetToday` is about.
    public static let goalDay = "widget.goalDay"
    /// String "YYYY-MM-DD": the day of the Daily Catch below.
    public static let dailyDay = "widget.daily.day"
    /// Int: the Daily Catch number.
    public static let dailyNumber = "widget.daily.number"
    /// String: `unplayed`, `solved`, or `missed`.
    public static let dailyState = "widget.daily.state"
    /// Int: solve time in ms (solved only).
    public static let dailyTimeMs = "widget.daily.timeMs"
    /// Int: "Top N%" (solved and ranked only).
    public static let dailyTopPercent = "widget.daily.topPercent"
    /// String: the first lines of today's source or goal, never the answer.
    public static let dailyTeaser = "widget.daily.teaser"
}
