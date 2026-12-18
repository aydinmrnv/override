import Foundation

/// Every analytics event the app sends (docs/17-operations.md, Event list). Names are snake_case.
///
/// Properties are typed, and strings are identifiers only (ids, option keys, product ids).
/// `AnalyticsValue.id` drops anything that looks like text a person typed, so learner text can
/// never reach analytics, even by mistake.
nonisolated enum AnalyticsEvent: Equatable, Sendable {
    case appOpen(isFirstOpen: Bool)
    case onboardingStep(step: String, answer: String?)
    case onboardingComplete(durationSeconds: Int)
    case lessonStart(lessonId: String, isReplay: Bool)
    case lessonComplete(lessonId: String, isReplay: Bool, accuracy: Int, durationSeconds: Int, xp: Int)
    case lessonQuit(lessonId: String, exerciseIndex: Int)
    case exerciseAnswer(type: String, lessonId: String, correct: Bool, durationMs: Int, isFallback: Bool)
    case teachCardView(lessonId: String, cardId: String)
    case checkpointResult(unitId: String, score: Int, passed: Bool, isTestOut: Bool)
    case bossStepResult(unitId: String, step: Int, passed: Bool)
    case aiRequest(kind: String, result: String, latencyMs: Int)
    case heartsEmpty(lessonId: String)
    case sparksEmpty(context: String)
    case paywallView(trigger: String)
    case purchase(productId: String, isTrial: Bool)
    case sparkPackPurchase(productId: String)
    case streakExtended(length: Int)
    case streakLost(length: Int)
    case streakFreezeUsed(source: String)
    case streakMilestone(length: Int)
    case dailyBugComplete(solved: Bool, timeMs: Int, percentile: Int?, kind: String)
    case shareTap(kind: String)
    case notificationOpen(kind: String)
    case signIn(method: String)
    case accountDeleted

    var name: String {
        switch self {
        case .appOpen: "app_open"
        case .onboardingStep: "onboarding_step"
        case .onboardingComplete: "onboarding_complete"
        case .lessonStart: "lesson_start"
        case .lessonComplete: "lesson_complete"
        case .lessonQuit: "lesson_quit"
        case .exerciseAnswer: "exercise_answer"
        case .teachCardView: "teach_card_view"
        case .checkpointResult: "checkpoint_result"
        case .bossStepResult: "boss_step_result"
        case .aiRequest: "ai_request"
        case .heartsEmpty: "hearts_empty"
        case .sparksEmpty: "sparks_empty"
        case .paywallView: "paywall_view"
        case .purchase: "purchase"
        case .sparkPackPurchase: "spark_pack_purchase"
        case .streakExtended: "streak_extended"
        case .streakLost: "streak_lost"
        case .streakFreezeUsed: "streak_freeze_used"
        case .streakMilestone: "streak_milestone"
        case .dailyBugComplete: "daily_bug_complete"
        case .shareTap: "share_tap"
        case .notificationOpen: "notification_open"
        case .signIn: "sign_in"
        case .accountDeleted: "account_deleted"
        }
    }

    var properties: [String: AnalyticsValue] {
        switch self {
        case .appOpen(let isFirstOpen):
            ["is_first_open": .bool(isFirstOpen)]
        case .onboardingStep(let step, let answer):
            compact(["step": .id(step), "answer": answer.map(AnalyticsValue.id)])
        case .onboardingComplete(let duration):
            ["duration_s": .int(duration)]
        case .lessonStart(let lessonId, let isReplay):
            ["lesson_id": .id(lessonId), "is_replay": .bool(isReplay)]
        case .lessonComplete(let lessonId, let isReplay, let accuracy, let duration, let xp):
            ["lesson_id": .id(lessonId), "is_replay": .bool(isReplay), "accuracy": .int(accuracy), "duration_s": .int(duration), "xp": .int(xp)]
        case .lessonQuit(let lessonId, let index):
            ["lesson_id": .id(lessonId), "exercise_index": .int(index)]
        case .exerciseAnswer(let type, let lessonId, let correct, let durationMs, let isFallback):
            ["type": .id(type), "lesson_id": .id(lessonId), "correct": .bool(correct), "duration_ms": .int(durationMs), "is_fallback": .bool(isFallback)]
        case .teachCardView(let lessonId, let cardId):
            ["lesson_id": .id(lessonId), "card_id": .id(cardId)]
        case .checkpointResult(let unitId, let score, let passed, let isTestOut):
            ["unit_id": .id(unitId), "score": .int(score), "passed": .bool(passed), "is_test_out": .bool(isTestOut)]
        case .bossStepResult(let unitId, let step, let passed):
            ["unit_id": .id(unitId), "step": .int(step), "passed": .bool(passed)]
        case .aiRequest(let kind, let result, let latencyMs):
            ["kind": .id(kind), "result": .id(result), "latency_ms": .int(latencyMs)]
        case .heartsEmpty(let lessonId):
            ["lesson_id": .id(lessonId)]
        case .sparksEmpty(let context):
            ["context": .id(context)]
        case .paywallView(let trigger):
            ["trigger": .id(trigger)]
        case .purchase(let productId, let isTrial):
            ["product_id": .id(productId), "is_trial": .bool(isTrial)]
        case .sparkPackPurchase(let productId):
            ["product_id": .id(productId)]
        case .streakExtended(let length), .streakLost(let length), .streakMilestone(let length):
            ["length": .int(length)]
        case .streakFreezeUsed(let source):
            ["source": .id(source)]
        case .dailyBugComplete(let solved, let timeMs, let percentile, let kind):
            compact(["solved": .bool(solved), "time_ms": .int(timeMs), "percentile": percentile.map(AnalyticsValue.int), "kind": .id(kind)])
        case .shareTap(let kind), .notificationOpen(let kind):
            ["kind": .id(kind)]
        case .signIn(let method):
            ["method": .id(method)]
        case .accountDeleted:
            [:]
        }
    }
}

private nonisolated func compact(_ values: [String: AnalyticsValue?]) -> [String: AnalyticsValue] {
    values.compactMapValues { $0 }
}

/// An event property value. There is no free-text case on purpose.
nonisolated enum AnalyticsValue: Equatable, Sendable {
    case bool(Bool)
    case int(Int)
    /// An identifier: letters, digits, `_`, `-`, `.`, at most 64 characters, no spaces.
    case id(String)

    /// The JSON value to send, or nil when an `id` is not an identifier (it is dropped).
    var jsonValue: Any? {
        switch self {
        case .bool(let value): value
        case .int(let value): value
        case .id(let value): Self.isIdentifier(value) ? value : nil
        }
    }

    static func isIdentifier(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 64 && value.unicodeScalars.allSatisfy { scalar in
            scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar) || "_-.".unicodeScalars.contains(scalar))
        }
    }
}
