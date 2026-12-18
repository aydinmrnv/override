import Foundation

/// A live AI step in a lesson (docs/19-screens.md, "Live AI rules"), with the definition the app
/// shows and the saved version it plays when live AI is not available.
public struct LiveStep: Hashable, Sendable, Identifiable {
    public enum Kind: Hashable, Sendable {
        /// Teach It Back: one sentence, graded against a stored rubric (tier C).
        case teachItBack(RubricItem)
    }

    public let kind: Kind
    /// The static, verified item played offline, out of Sparks, or at the daily cap.
    public let fallback: Exercise?

    public init(kind: Kind, fallback: Exercise?) {
        self.kind = kind
        self.fallback = fallback
    }

    /// Unique within a lesson, and never equal to a static exercise id.
    public var id: String {
        switch kind {
        case .teachItBack(let item): "live.teachItBack.\(item.id)"
        }
    }

    public var exerciseType: ExerciseType {
        switch kind {
        case .teachItBack: .teachItBack
        }
    }

    /// Sparks one live attempt costs (docs/05-exercise-types.md, Summary).
    public var sparkCost: Int { 1 }
}

/// Why a live step plays its saved version (docs/19-screens.md, "Live AI rules").
public enum LiveFallbackReason: Hashable, Sendable {
    /// No connection.
    case offline
    /// The free or paid daily AI cap is reached (`DAILY_CAP_REACHED`).
    case resting
    /// The learner chose "Use the saved version" when out of Sparks.
    case noSparks
    /// The live call failed (`AI_UNAVAILABLE`, `AI_INVALID_OUTPUT`, `RATE_LIMITED`, timeout).
    /// The backend never charges for a failed call.
    case tripped
    /// This build has no backend configured, or no session yet.
    case unavailable
}

/// How a live step starts when it appears.
public enum LiveStart: Hashable, Sendable {
    case live
    /// Show the out of Sparks sheet first (S43).
    case outOfSparks
    case fallback(LiveFallbackReason)
}

/// What a failed live call leads to.
public enum LiveFailureOutcome: Hashable, Sendable {
    case outOfSparks
    case fallback(LiveFallbackReason)
}

/// The pure rules for live steps (docs/19-screens.md, "Live AI rules").
public enum LiveRules {
    /// The mode a live step starts in. An unknown balance lets the call through, so the
    /// backend's gate decides.
    public static func start(isConfigured: Bool, isOnline: Bool, balance: Int?, cost: Int) -> LiveStart {
        guard isConfigured else { return .fallback(.unavailable) }
        guard isOnline else { return .fallback(.offline) }
        return SparkCheck.canAfford(balance: balance, cost: cost) ? .live : .outOfSparks
    }

    /// Maps a backend error code (`OUT_OF_SPARKS`, ...) to what the step does next.
    /// Anything unexpected is treated as the AI tripping: the learner always gets a way forward.
    public static func outcome(forErrorCode code: String) -> LiveFailureOutcome {
        switch code {
        case "OUT_OF_SPARKS": .outOfSparks
        case "DAILY_CAP_REACHED": .fallback(.resting)
        case "UNAUTHORIZED": .fallback(.unavailable)
        default: .fallback(.tripped)
        }
    }
}
