import DesignSystem
import Models
import SwiftUI

/// Onboarding (docs/19-screens.md, S1 to S7): welcome, the first puzzle, the plan questions, the
/// daily goal, the learner's plan, the notification primer, and the paywall, in one
/// `NavigationStack`. Shown by `RootView` in place of the tabs until `OnboardingStore.hasOnboarded` is true.
struct OnboardingFlowView: View {
    @Environment(OnboardingStore.self) private var store
    /// Optional so previews run without it; the plan page is then skipped.
    @Environment(PlanStore.self) private var planStore: PlanStore?
    @Environment(AuthService.self) private var auth: AuthService?
    /// Optional so previews run without purchases; without it the paywall step is skipped.
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @Environment(\.analytics) private var analytics
    @State private var startedAt = Date.now
    @State private var flow: OnboardingFlow
    private let puzzle: FirstPuzzle?
    private let permission: any NotificationPermission

    init(
        puzzle: FirstPuzzle? = FirstPuzzle.bundled(),
        permission: any NotificationPermission = SystemNotificationPermission()
    ) {
        self.puzzle = puzzle
        self.permission = permission
        _flow = State(initialValue: OnboardingFlow(includesFirstPuzzle: puzzle != nil))
    }

    var body: some View {
        @Bindable var flow = flow
        NavigationStack(path: $flow.path) {
            WelcomeView(onStart: { advance(from: .welcome) }, onSignedIn: {
                if try await restoreProgress() { finish(from: .welcome) } else { advance(from: .welcome) }
            })
                .navigationDestination(for: OnboardingStep.self) { step in
                    destination(for: step)
                        .environment(\.onboardingProgressStart, flow.progress(before: step))
                        .navigationBarBackButtonHidden(OnboardingFlow.hidesBackButton(on: step))
                }
        }
        // Outside the stack: with a navigation bar on screen the system doesn't ask the pages, and
        // its own guess can stay black after a push. Only the paywall has a light top.
        .overlay {
            if flow.currentStep != .paywall { LightStatusBar().allowsHitTesting(false) }
        }
        .task {
            // Skip S4 when the system prompt was already answered (a reinstall).
            flow.includesNotifications = await permission.isUndetermined()
        }
        .onChange(of: auth?.status, initial: true) { _, _ in
            flow.includesSignIn = auth?.isAvailable == true && auth?.isSignedIn != true
        }
        // S6 is never shown to paid learners.
        .onChange(of: purchases?.isPaid ?? true, initial: true) { _, isPaid in
            flow.includesPaywall = !isPaid
        }
    }

    @ViewBuilder
    private func destination(for step: OnboardingStep) -> some View {
        @Bindable var store = store
        switch step {
        case .welcome:
            EmptyView()
        case .firstPuzzle:
            if let puzzle {
                FirstPuzzleView(puzzle: puzzle, progress: flow.progress(at: step)) { solved in
                    store.answers.solvedFirstPuzzle = solved
                    advance(from: step)
                }
            }
        case .question(let question):
            PlanQuestionView(question: question, draft: $store.answers.plan, progress: flow.progress(at: step)) {
                advance(from: step)
            }
        case .dailyGoal:
            OnboardingQuestionView(
                question: "Pick a daily goal.",
                options: OnboardingQuestions.dailyGoal,
                selection: dailyGoalSelection,
                progress: flow.progress(at: step)
            ) { advance(from: step) }
        case .plan:
            PlanPageView(progress: flow.progress(at: step), lessonsPerDay: store.answers.dailyGoal.lessons) {
                PrimaryButton("Continue") { advance(from: step) }
            }
        case .notifications:
            NotificationPrimerView(
                progress: flow.progress(at: step),
                onTurnOn: {
                    Task {
                        _ = await permission.request()
                        advance(from: step)
                    }
                },
                onNotNow: { advance(from: step) }
            )
        case .saveProgress:
            OnboardingSignInView(progress: flow.progress(at: step)) {
                Task {
                    // Signing in to an account with progress brings it here; onboarding is nearly
                    // done, so it goes on either way.
                    if auth?.isSignedIn == true { _ = try? await restoreProgress() }
                    advance(from: step)
                }
            }
        case .paywall:
            // Any exit (purchase or "Continue for free") finishes onboarding (S6).
            PaywallScreen(trigger: .onboarding) { advance(from: step) }
        }
    }

    /// The daily goal always has a value (default 1 lesson), so Continue starts enabled.
    private var dailyGoalSelection: Binding<DailyGoal?> {
        Binding(
            get: { store.answers.dailyGoal },
            set: { if let goal = $0 { store.answers.dailyGoal = goal } }
        )
    }

    /// Brings the signed-in account's progress and plan to this device. The account's plan replaces
    /// one just made here, like its daily goal. A plan that can't be read never stops the restore.
    /// - Returns: False when the account has none.
    private func restoreProgress() async throws -> Bool {
        guard let snapshot = try await auth?.fetchProgress() else { return false }
        if let plan = await auth?.fetchPlan() { planStore?.save(plan) }
        let path = PathOrder(
            units: Array(AppContent.library.units.values), plan: planStore?.plan, topics: planStore?.topics ?? [:]
        )
        progressStore?.restore(snapshot, path: path.entries)
        if let goal = snapshot.dailyGoal { store.answers.dailyGoal = goal }
        return true
    }

    /// Ends onboarding early for a returning learner (S1).
    private func finish(from step: OnboardingStep) {
        analytics.track(.onboardingStep(step: step.analyticsName, answer: "restored"))
        store.complete()
    }

    private func advance(from step: OnboardingStep) {
        analytics.track(.onboardingStep(step: step.analyticsName, answer: answerKey(for: step)))
        if step == .dailyGoal {
            flow.includesPlan = store.answers.plan.answers.map { planStore?.makePlan(for: $0) == true } ?? false
        }
        if flow.advance(from: step) {
            analytics.track(.onboardingComplete(durationSeconds: Int(Date.now.timeIntervalSince(startedAt))))
            store.complete()
        }
    }

    /// The option key the learner picked, for choice steps (never typed text).
    private func answerKey(for step: OnboardingStep) -> String? {
        switch step {
        case .firstPuzzle: store.answers.solvedFirstPuzzle.map { $0 ? "solved" : "missed" }
        case .question(let question): question.answerKey(in: store.answers.plan)
        case .dailyGoal: String(store.answers.dailyGoal.lessons)
        default: nil
        }
    }
}

/// Grants nothing and shows no prompt, for previews.
nonisolated private struct PreviewPermission: NotificationPermission {
    func isUndetermined() async -> Bool { true }
    func request() async -> Bool { false }
}

#Preview("Light") {
    OnboardingFlowView(permission: PreviewPermission())
        .environment(OnboardingStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard))
}

#Preview("Dark") {
    OnboardingFlowView(permission: PreviewPermission())
        .environment(OnboardingStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard))
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    OnboardingFlowView(permission: PreviewPermission())
        .environment(OnboardingStore(defaults: UserDefaults(suiteName: "preview.onboarding") ?? .standard))
        .dynamicTypeSize(.accessibility5)
}
