import Brand
import DesignSystem
import Models
import SwiftUI

/// Learn tab: the learning path (docs/19-screens.md, S8).
struct HomeView: View {
    private static let library = ContentLibrary.installed()

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @Environment(PurchaseService.self) private var purchases: PurchaseService?
    @State private var launch: LessonLaunch?
    @State private var showsOutOfHearts = false
    /// Opened once `OutOfHeartsSheet` is gone, so a cover never opens over a sheet.
    @State private var launchAfterSheet: LessonLaunch?
    /// The lesson whose Start opened `OutOfHeartsSheet`, for "Keep going".
    @State private var blockedLessonId: String?
    @State private var hasScrolledToCurrent = false
    @State private var showsSparkStore = false
    @State private var showsEarlyAccessPaywall = false

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: Spacing.md) {
                        OfflineBanner(message: Text("You're offline. Lessons still work, and your progress saves on this device."))
                        stats
                        if let progressStore {
                            DailyGoalStrip(progress: progressStore.goalProgress)
                        }
                        PathView(model: path, onOpen: { node in
                            if node.kind == .checkpoint {
                                // No hearts needed (S30), so no out of hearts check.
                                launch = LessonLaunch(lessonId: node.id, mode: .checkpoint,
                                                      checkpoint: path.checkpointLaunch(for: node))
                            } else {
                                open(node.id, mode: node.state == .complete ? .replay : .lesson)
                            }
                        }, onEarlyAccess: { showsEarlyAccessPaywall = true })
                    }
                    .padding(.horizontal, Spacing.screen)
                    .padding(.vertical, Spacing.sm)
                }
                // Scroll to the current lesson once, not on every tab switch (S8).
                .onAppear {
                    guard !hasScrolledToCurrent, let current = path.currentLessonId else { return }
                    hasScrolledToCurrent = true
                    proxy.scrollTo(current, anchor: .center)
                }
            }
            .background(LearnColor.background)
            .navigationTitle("Learn")
            // A light tap when a lesson opens, and a buzz when hearts run out.
            .haptic(.impact, trigger: launch?.lessonId) { _, new in new != nil }
            .haptic(.error, trigger: showsOutOfHearts) { _, new in new }
            .fullScreenCover(item: $launch) { launch in
                LessonRunnerView(
                    lessonId: launch.lessonId,
                    library: Self.library,
                    mode: launch.mode,
                    heartsStore: heartsStore,
                    progressStore: progressStore,
                    reviewLessonId: progressStore?.mostRecentCompletedLessonId,
                    checkpoint: launch.checkpoint
                )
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

    private var path: PathModel {
        PathModel(
            library: Self.library,
            completedLessonIds: progressStore?.completedLessonIds ?? [],
            isPaid: purchases?.isPaid ?? false,
            // Early access ends on the learner's own calendar day (DebugClock for testers).
            today: Models.Unit.day(of: DebugClock.now())
        )
    }

    /// "Practice without hearts": the most recent completed lesson in review mode.
    private var practiceLaunch: LessonLaunch? {
        LessonLaunchRule.practice(mostRecentCompletedLessonId: progressStore?.mostRecentCompletedLessonId)
            .flatMap { Self.library.lessons[$0.lessonId] == nil ? nil : $0 }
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

    private var stats: some View {
        // Wraps to a column at large Dynamic Type sizes.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { pills }
            VStack(alignment: .leading, spacing: Spacing.xs) { pills }
        }
    }

    @ViewBuilder
    private var pills: some View {
        let streak = progressStore?.streakDays ?? 0
        StatPill(.streak, value: streak, accessibilityLabel: Text("\(streak) day streak"))
        let sparks = sparksStore?.balance ?? 0
        // Opens the Spark store (S41).
        Button {
            showsSparkStore = true
        } label: {
            StatPill(
                .sparks,
                value: sparks,
                accessibilityLabel: Text("\(sparks) \(Brand.currencyName(for: sparks))")
            )
            .frame(minHeight: Size.minTouchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Text("Opens the \(Brand.currencyName) store"))
        if heartsStore?.hasUnlimitedHearts == true {
            // Paid learners (docs/08-monetization.md).
            StatPill(unlimited: .hearts, accessibilityLabel: Text("Unlimited hearts"))
        } else {
            // Refreshes each minute so refilled hearts show up.
            TimelineView(.everyMinute) { _ in
                let hearts = heartsStore?.available ?? Hearts.maximum
                StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts"))
            }
        }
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
