import Brand
import DesignSystem
import Models
import SwiftUI

/// Learn tab: the learning path. Placeholder until M3.
struct HomeView: View {
    private static let firstLessonId = "u01-l01"
    private static let library = ContentLibrary.bundled()

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @State private var launch: LessonLaunch?
    @State private var showsOutOfHearts = false
    /// Opened once `OutOfHeartsSheet` is gone, so a cover never opens over a sheet.
    @State private var launchAfterSheet: LessonLaunch?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    stats
                    if let progressStore {
                        DailyGoalStrip(progress: progressStore.goalProgress)
                    }
                    PlaceholderContent(
                        systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                        title: Text("Your path"),
                        message: Text("Your learning path will appear here soon.")
                    )
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
            }
            .background(LearnColor.background)
            .navigationTitle("Learn")
            // Temporary entries until the path nodes exist (#28): start the first lesson, or
            // replay a completed one.
            .toolbar {
                if !replayableLessons.isEmpty {
                    ToolbarItem(placement: .secondaryAction) { replayMenu }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Start lesson", systemImage: "play.fill") {
                        open(Self.firstLessonId, mode: .lesson)
                    }
                }
            }
            .fullScreenCover(item: $launch) { launch in
                LessonRunnerView(
                    lessonId: launch.lessonId,
                    library: Self.library,
                    mode: launch.mode,
                    heartsStore: heartsStore,
                    progressStore: progressStore,
                    reviewLessonId: progressStore?.mostRecentCompletedLessonId
                )
            }
            .sheet(isPresented: $showsOutOfHearts, onDismiss: openPendingLaunch) {
                OutOfHeartsSheet(
                    context: .path,
                    nextRefill: heartsStore?.nextRefill,
                    canPractice: practiceLaunch != nil,
                    onKeepGoing: {
                        launchAfterSheet = LessonLaunch(lessonId: Self.firstLessonId, mode: .lesson)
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

    /// Completed lessons that are in the bundled content, in path order.
    private var replayableLessons: [Lesson] {
        (progressStore?.completedLessonIds ?? [])
            .compactMap { Self.library.lessons[$0] }
            .sorted { $0.id < $1.id }
    }

    /// "Practice without hearts": the most recent completed lesson in review mode.
    private var practiceLaunch: LessonLaunch? {
        LessonLaunchRule.practice(mostRecentCompletedLessonId: progressStore?.mostRecentCompletedLessonId)
            .flatMap { Self.library.lessons[$0.lessonId] == nil ? nil : $0 }
    }

    private var replayMenu: some View {
        Menu {
            ForEach(replayableLessons, id: \.id) { lesson in
                Button(lesson.title) { open(lesson.id, mode: .replay) }
            }
        } label: {
            Label("Replay (half XP)", systemImage: "arrow.counterclockwise")
        }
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
        case .outOfHearts: showsOutOfHearts = true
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
        StatPill(
            .sparks,
            value: sparks,
            accessibilityLabel: Text("\(sparks) \(Brand.currencyName(for: sparks))")
        )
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
