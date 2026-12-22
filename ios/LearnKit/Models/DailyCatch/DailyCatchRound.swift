import Foundation

/// The rules of one timed Daily Catch run (docs/19-screens.md, S35). A pure value: the view
/// passes in elapsed time, so tests never wait on a clock.
///
/// - Spot the Hallucination: tap the made-up claim. A wrong tap adds 5 seconds. The third wrong
///   tap ends the run as not solved (the claim is revealed).
/// - Pick the Better Prompt: one try. A wrong pick ends the run as not solved.
public struct DailyCatchRound: Hashable, Sendable {
    public static let wrongTapPenaltyMs = 5_000
    public static let maxWrongTaps = 3
    /// The clock stops at one hour, the longest time the backend takes (`MAX_TIME_MS`).
    public static let maxTimeMs = 3_600_000

    public enum Outcome: Hashable, Sendable {
        case playing
        case solved(timeMs: Int)
        case missed
    }

    public enum TapResult: Hashable, Sendable {
        /// Wrong, keep going (+5s).
        case wrong
        case solved(timeMs: Int)
        case missed
        /// The run already ended or the tap was repeated: nothing changes.
        case ignored
    }

    public let kind: DailyCatchKind
    /// The correct claim span ids (hallucination) or the answer index as a string (prompt).
    public let answers: Set<String>
    public private(set) var wrongTaps: [String] = []
    public private(set) var outcome: Outcome = .playing

    /// - Parameter wrongTaps: Wrong taps from before the learner left, when a run resumes.
    public init(kind: DailyCatchKind, answers: Set<String>, wrongTaps: [String] = []) {
        self.kind = kind
        self.answers = answers
        for id in wrongTaps where !answers.contains(id) { _ = tap(id, elapsedMs: 0) }
    }

    /// Wrong taps that end the run: one for prompts, three for claims.
    public var wrongTapsAllowed: Int { kind == .prompt ? 1 : Self.maxWrongTaps }

    /// Wrong taps left before the run ends as not solved.
    public var triesLeft: Int { max(0, wrongTapsAllowed - wrongTaps.count) }

    /// Time added by wrong taps so far.
    public var penaltyMs: Int { wrongTaps.count * Self.wrongTapPenaltyMs }

    /// The time shown on the clock: elapsed plus penalties, at most `maxTimeMs`.
    public func displayedMs(elapsedMs: Int) -> Int { min(max(0, elapsedMs) + penaltyMs, Self.maxTimeMs) }

    /// Taps a claim (span id) or a prompt (its index as a string).
    public mutating func tap(_ id: String, elapsedMs: Int) -> TapResult {
        guard outcome == .playing, !wrongTaps.contains(id) else { return .ignored }
        if answers.contains(id) {
            let time = displayedMs(elapsedMs: elapsedMs)
            outcome = .solved(timeMs: time)
            return .solved(timeMs: time)
        }
        wrongTaps.append(id)
        if triesLeft == 0 {
            outcome = .missed
            return .missed
        }
        return .wrong
    }
}

/// A timed run that has started and not ended. Kept on the device, so leaving the puzzle (or
/// quitting the app) resets neither the clock nor the penalties.
public struct DailyCatchAttempt: Codable, Hashable, Sendable {
    public let day: LocalDay
    public let itemId: String
    /// When the puzzle was first seen.
    public let startedAt: Date
    public var wrongTaps: [String]

    public init(day: LocalDay, itemId: String, startedAt: Date, wrongTaps: [String] = []) {
        self.day = day
        self.itemId = itemId
        self.startedAt = startedAt
        self.wrongTaps = wrongTaps
    }
}

/// A learner's Daily Catch result for one day, kept on the device and posted to the backend.
public struct DailyCatchResult: Codable, Hashable, Sendable {
    public let day: LocalDay
    public let number: Int
    public let kind: DailyCatchKind
    public let solved: Bool
    /// Nil for a miss.
    public let timeMs: Int?
    /// "Top N%", once the backend answered.
    public var topPercent: Int?
    /// True once `POST /daily-bug/result` succeeded.
    public var posted: Bool

    public init(day: LocalDay, number: Int, kind: DailyCatchKind, solved: Bool, timeMs: Int?, topPercent: Int? = nil, posted: Bool = false) {
        self.day = day
        self.number = number
        self.kind = kind
        self.solved = solved
        self.timeMs = solved ? timeMs : nil
        self.topPercent = topPercent
        self.posted = posted
    }
}

public enum DailyCatchFormat {
    /// "14s" under a minute, "1:05" after.
    public static func time(ms: Int) -> String {
        let seconds = max(0, ms) / 1_000
        if seconds < 60 { return "\(seconds)s" }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// "8h 22m", or "22m" under an hour, so it never reads as minutes and seconds. `.wide`
    /// gives "8 hours, 22 minutes" for VoiceOver.
    public static func countdown(minutes: Int, width: Duration.UnitsFormatStyle.UnitWidth = .narrow, locale: Locale = .autoupdatingCurrent) -> String {
        Duration.seconds(max(1, minutes) * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: width).locale(locale))
    }

    /// The clock in the play header: "0:14".
    public static func clock(ms: Int) -> String {
        let seconds = max(0, ms) / 1_000
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
