import Brand
import DesignSystem
import Models
import SwiftUI

/// Learn tab: the learning path. Placeholder until M3.
struct HomeView: View {
    private static let firstLessonId = "u01-l01"

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @Environment(SparksStore.self) private var sparksStore: SparksStore?
    @Environment(ProgressStore.self) private var progressStore: ProgressStore?
    @State private var showsLesson = false
    @State private var showsOutOfHearts = false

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
            // Temporary entry until the path nodes exist: start the first lesson.
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Start lesson", systemImage: "play.fill", action: startLesson)
                }
            }
            .fullScreenCover(isPresented: $showsLesson) {
                LessonRunnerView(
                    lessonId: Self.firstLessonId,
                    heartsStore: heartsStore,
                    progressStore: progressStore,
                    reviewLessonId: progressStore?.mostRecentCompletedLessonId
                )
            }
            .sheet(isPresented: $showsOutOfHearts) {
                OutOfHeartsSheet(
                    context: .path,
                    nextRefill: heartsStore?.nextRefill,
                    canPractice: false,
                    onKeepGoing: {
                        showsOutOfHearts = false
                        showsLesson = true
                    },
                    onPractice: {},
                    onClose: { showsOutOfHearts = false }
                )
            }
        }
    }

    /// With 0 hearts, Start opens `OutOfHeartsSheet` instead of the lesson (S9).
    private func startLesson() {
        heartsStore?.refresh()
        if heartsStore?.isOutOfHearts == true {
            showsOutOfHearts = true
        } else {
            showsLesson = true
        }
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
