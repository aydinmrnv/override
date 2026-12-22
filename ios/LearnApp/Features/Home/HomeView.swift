import DesignSystem
import Models
import SwiftUI

/// Learn tab: the learning path (docs/19-screens.md, S8).
struct HomeView: View {
    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @Environment(PlanStore.self) private var planStore: PlanStore?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(OnboardingStore.self) private var onboarding: OnboardingStore?
    @State private var launch: LessonLaunch?
    @State private var showsOutOfHearts = false
    /// Opened once `OutOfHeartsSheet` is gone, so a cover never opens over a sheet.
    @State private var launchAfterSheet: LessonLaunch?
    /// The lesson whose Start opened `OutOfHeartsSheet`, for "Keep going".
    @State private var blockedLessonId: String?
    @State private var hasScrolledToCurrent = false
    @State private var reveal = PathReveal()
    /// Goes up each time a lesson has closed and the path is on screen again.
    @State private var lessonsClosed = 0
    @State private var showsSparkStore = false
    @State private var statDetail: StatDetail?
    @State private var showsEarlyAccessPaywall = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        if dynamicTypeSize.isAccessibilitySize {
                            // Too tall to pin at these sizes (PathStatsBar pins a symbol).
                            OfflineBanner(message: Text(PathStatsBar.offlineMessage))
                        }
                        if let progressStore {
                            DailyGoalStrip(progress: progressStore.goalProgress)
                        }
                        PathView(model: path, scroll: proxy, onOpen: { node in
                            if node.kind == .checkpoint {
                                // No hearts needed (S30), so no out of hearts check.
                                launch = LessonLaunch(lessonId: node.id, mode: .checkpoint,
                                                      checkpoint: path.checkpointLaunch(for: node))
                            } else {
                                open(node.id, mode: node.state == .complete ? .replay : .lesson)
                            }
                        }, onEarlyAccess: { showsEarlyAccessPaywall = true },
                        opensCurrentCard: onboarding?.opensFirstLesson == true,
                        onOpenedCurrentCard: { onboarding?.didOpenFirstLesson() })
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.sm)
                }
                // Path text would show, half readable, behind the tab bar.
                .scrollEdgeEffectStyle(.hard, for: .bottom)
                // Scroll to the current lesson once, not on every tab switch (S8).
                .onAppear {
                    guard !hasScrolledToCurrent, let current = path.currentLessonId else { return }
                    hasScrolledToCurrent = true
                    // The first nodes need no scroll, or only a short one, so the top of the
                    // path stays in view.
                    proxy.scrollTo(current, anchor: path.isCurrentNearTop ? nil : .center)
                }
                .task(id: lessonsClosed) { await showProgress(proxy) }
            }
            .safeAreaBar(edge: .top, spacing: 0) {
                PathStatsBar(
                    onStreak: { statDetail = .streak },
                    onSparks: { showsSparkStore = true },
                    onHearts: { statDetail = .hearts }
                )
            }
            .background(LearnColor.background)
            .announcesOffline(PathStatsBar.offlineMessage)
            .navigationTitle("Learn")
            .navigationBarTitleDisplayMode(.inline)
            // A light tap when a lesson opens, and a buzz when hearts run out.
            .haptic(.impact, trigger: launch?.lessonId) { _, new in new != nil }
            .haptic(.error, trigger: showsOutOfHearts) { _, new in new }
            .onChange(of: launch?.id) { _, new in
                if new != nil { reveal.hold(completed: completedLessonIds) }
            }
            .fullScreenCover(item: $launch, onDismiss: { lessonsClosed += 1 }) { launch in
                LessonRunnerView(
                    lessonId: launch.lessonId,
                    library: AppContent.library,
                    mode: launch.mode,
                    heartsStore: heartsStore,
                    progressStore: progressStore,
                    reviewLessonId: progressStore?.mostRecentCompletedLessonId,
                    checkpoint: launch.checkpoint
                )
            }
            .sheet(item: $statDetail, onDismiss: openPendingLaunch) { detail in
                statSheet(detail)
            }
            .sheet(isPresented: $showsSparkStore) {
                SparkStoreView()
            }
            .fullScreenCover(isPresented: $showsEarlyAccessPaywall) {
                PaywallScreen(trigger: .earlyAccess)
            }
            .sheet(isPresented: $showsOutOfHearts, onDismiss: openPendingLaunch) {
                OutOfHeartsSheet(
                    context: .path,
                    nextRefill: heartsStore?.nextRefill,
                    canPractice: practiceLaunch != nil,
                    onKeepGoing: {
                        launchAfterSheet = blockedLessonId.map { LessonLaunch(lessonId: $0, mode: .lesson) }
                        showsOutOfHearts = false
                    },
                    onPractice: {
                        launchAfterSheet = practiceLaunch
                        showsOutOfHearts = false
                    },
                    onClose: { showsOutOfHearts = false }
                )
            }
        }
    }

    /// The sheets behind the streak and hearts pills (S10, S11).
    private enum StatDetail: Identifiable {
        case streak, hearts
        var id: Self { self }
    }

    @ViewBuilder
    private func statSheet(_ detail: StatDetail) -> some View {
        switch detail {
        case .streak:
            if let progressStore {
                StreakDetailSheet(
                    streakDays: progressStore.streakDays,
                    streak: progressStore.streak,
                    week: progressStore.streakWeek,
                    isPaid: progressStore.isPaid,
                    onClose: { statDetail = nil }
                )
            }
        case .hearts:
            HeartsSheet(
                onPractice: practiceLaunch.map { launch in
                    {
                        launchAfterSheet = launch
                        statDetail = nil
                    }
                },
                onClose: { statDetail = nil }
            )
        }
    }

    private var completedLessonIds: Set<String> { progressStore?.completedLessonIds ?? [] }

    private var path: PathModel { path(completed: reveal.shown(completed: completedLessonIds)) }

    private func path(completed: Set<String>) -> PathModel {
        PathModel(
            library: AppContent.library,
            completedLessonIds: completed,
            isPaid: purchases?.isPaid ?? false,
            // Early access ends on the learner's own calendar day (DebugClock for testers).
            today: Models.Unit.day(of: DebugClock.now()),
            plan: planStore?.plan,
            topics: planStore?.topics ?? [:]
        )
    }

    /// After a lesson: its node fills in and the next one opens, then the path moves to the next
    /// one (S8, "After a lesson"). Under Reduce Motion both happen at once.
    private func showProgress(_ proxy: ScrollViewProxy) async {
        // Also runs when the tab appears, when there is nothing to show.
        guard launch == nil, reveal.heldIds != nil else { return }
        let completed = completedLessonIds
        guard reveal.hasNews(completed: completed) else {
            reveal.release()
            return
        }
        let before = path.currentLessonId
        let after = path(completed: completed)
        withAnimation(reduceMotion ? nil : .spring(duration: Motion.advance, bounce: Motion.advanceBounce)) {
            reveal.release()
        }
        guard let current = after.currentLessonId, current != before else { return }
        if !reduceMotion {
            try? await Task.sleep(for: .seconds(Motion.advance))
            guard !Task.isCancelled, launch == nil else { return }
        }
        withAnimation(reduceMotion ? nil : .smooth(duration: Motion.settle)) {
            proxy.scrollTo(current, anchor: after.isCurrentNearTop ? nil : .center)
        }
    }

    /// "Practice without hearts": the most recent completed lesson in review mode.
    private var practiceLaunch: LessonLaunch? {
        LessonLaunchRule.practice(mostRecentCompletedLessonId: progressStore?.mostRecentCompletedLessonId)
            .flatMap { AppContent.library.lessons[$0.lessonId] == nil ? nil : $0 }
    }

    /// Start with 0 hearts opens `OutOfHeartsSheet` instead of the lesson (S9). Replay never
    /// needs hearts (S10).
    private func open(_ lessonId: String, mode: LessonSession.Mode) {
        heartsStore?.refresh()
        let outcome = LessonLaunchRule.outcome(
            lessonId: lessonId,
            mode: mode,
            isOutOfHearts: heartsStore?.isOutOfHearts == true,
            completedLessonIds: progressStore?.completedLessonIds ?? []
        )
        switch outcome {
        case .open(let launch): self.launch = launch
        case .outOfHearts:
            blockedLessonId = lessonId
            showsOutOfHearts = true
        case nil: break
        }
    }

    private func openPendingLaunch() {
        guard let pending = launchAfterSheet else { return }
        launchAfterSheet = nil
        launch = pending
    }
}

#Preview("Light") {
    HomeView()
        .environment(HeartsStore(defaults: UserDefaults()))
        .environment(ProgressStore.preview())
}

#Preview("Dark, paid") {
    HomeView()
        .environment(HeartsStore(defaults: UserDefaults(), hasUnlimitedHearts: true))
        .environment(ProgressStore.preview())
        .preferredColorScheme(.dark)
}

#Preview("Largest Dynamic Type") {
    HomeView()
        .environment(ProgressStore.preview())
        .dynamicTypeSize(.accessibility5)
}
