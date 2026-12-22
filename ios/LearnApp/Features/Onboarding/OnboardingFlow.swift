import Foundation
import Observation

/// One screen of onboarding, in order (docs/19-screens.md, S1 to S6).
///
/// Every step through S6 is listed; flags skip the ones a learner does not see.
enum OnboardingStep: Hashable, Sendable {
    case welcome
    case firstPuzzle
    /// S3: the questions the plan is built from.
    case question(PlanQuestion)
    case dailyGoal
    /// S3b: the plan made from the answers.
    case plan
    case notifications
    /// S5. Sign in with Apple or continue as guest.
    case saveProgress
    /// S6: the paywall with "Continue for free". Skipped for learners who are already paid.
    case paywall
}

extension OnboardingStep {
    /// Every step in order.
    static let all: [OnboardingStep] = [.welcome, .firstPuzzle]
        + PlanQuestion.allCases.map { .question($0) }
        + [.dailyGoal, .plan, .notifications, .saveProgress, .paywall]

    /// The `step` value of `onboarding_step` (docs/17-operations.md).
    var analyticsName: String {
        switch self {
        case .welcome: "welcome"
        case .firstPuzzle: "first_puzzle"
        case .question(.experience): "built_so_far"
        case .question(.aiUse): "ai_coding"
        case .question(.goal): "plan_goal"
        case .question(.knownTopics): "known_topics"
        case .dailyGoal: "daily_goal"
        case .plan: "plan"
        case .notifications: "notifications"
        case .saveProgress: "sign_in"
        case .paywall: "paywall"
        }
    }
}

/// Which step is showing and what comes next. `OnboardingFlowView` binds its
/// `NavigationStack` to `path`; the welcome screen is the root.
@Observable
final class OnboardingFlow {
    /// Pushed steps after welcome.
    var path: [OnboardingStep] = []
    /// False only if the bundled puzzle failed to load, so onboarding never gets stuck.
    let includesFirstPuzzle: Bool
    /// False when no plan could be made (the lesson tags are missing from this build).
    var includesPlan = true
    /// False when notification permission was already decided (a reinstall): S4 is skipped.
    var includesNotifications = true
    /// False when accounts are unavailable in this build or the learner already signed in
    /// (from Welcome): S5 is skipped.
    var includesSignIn = true
    /// False when the learner is already paid (restored a purchase): S6 is skipped.
    var includesPaywall = true

    init(includesFirstPuzzle: Bool = true) {
        self.includesFirstPuzzle = includesFirstPuzzle
    }

    /// The steps this learner sees, in order.
    var steps: [OnboardingStep] { OnboardingStep.all.filter(includes) }

    private func includes(_ step: OnboardingStep) -> Bool {
        switch step {
        case .firstPuzzle: includesFirstPuzzle
        case .plan: includesPlan
        case .notifications: includesNotifications
        case .saveProgress: includesSignIn
        case .paywall: includesPaywall
        default: true
        }
    }

    var currentStep: OnboardingStep { path.last ?? .welcome }

    /// The step after `step`, or `nil` when `step` is the last one.
    func next(after step: OnboardingStep) -> OnboardingStep? {
        // `step` itself can be skipped by now: signing in on S5 removes S5, and S6 still comes next.
        OnboardingStep.all.drop { $0 != step }.dropFirst().first(where: includes)
    }

    /// Pushes the step after `step`. Returns true when there is none: onboarding is done.
    @discardableResult
    func advance(from step: OnboardingStep) -> Bool {
        guard let next = next(after: step) else { return true }
        // A late second call (sign in finishing after Start) never pushes the same step twice.
        guard !path.contains(next) else { return false }
        path.append(next)
        return false
    }

    /// Share of onboarding reached on `step`, from 0 to 1, for the thin progress bar.
    func progress(at step: OnboardingStep) -> Double {
        let steps = steps
        guard let index = steps.firstIndex(of: step), steps.count > 1 else { return 0 }
        return Double(index) / Double(steps.count - 1)
    }

    /// Progress on the step before `step`, where the bar starts filling from.
    func progress(before step: OnboardingStep) -> Double {
        guard let index = steps.firstIndex(of: step), index > 0 else { return 0 }
        return progress(at: steps[index - 1])
    }

    /// You can't un-solve a puzzle (S2): no way back onto it or past it to welcome.
    static func hidesBackButton(on step: OnboardingStep) -> Bool {
        step == .firstPuzzle || step == .question(.experience) || step == .paywall
    }
}
