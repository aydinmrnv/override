import Brand
import DesignSystem
import Models
import SwiftUI

/// Learn tab: the learning path. Placeholder until M3.
struct HomeView: View {
    // Placeholder values until ProgressStore and SparkService exist.
    private let streak = 0
    private let sparks = 0
    private static let firstLessonId = "u01-l01"

    @Environment(HeartsStore.self) private var heartsStore: HeartsStore?
    @State private var showsLesson = false
    @State private var lessonId = Self.firstLessonId
    /// Loaded once when the tab appears.
    @State private var library: ContentLibrary?
    @State private var showsOutOfHearts = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    stats
                    PlaceholderContent(
                        systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                        title: Text("Your path"),
                        message: Text("Your learning path will appear here soon.")
                    )
                    if let library {
                        EarlierUnitsSection(library: library, onPlayLesson: startLesson)
                    }
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.vertical, Spacing.sm)
            }
            .background(LearnColor.background)
            .navigationTitle("Learn")
            // Temporary entry until the path nodes exist: start the first lesson.
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Start lesson", systemImage: "play.fill") { startLesson(Self.firstLessonId) }
                }
            }
            .fullScreenCover(isPresented: $showsLesson) {
                LessonRunnerView(lessonId: lessonId, library: library ?? .bundled(), heartsStore: heartsStore)
            }
            .task { if library == nil { library = .bundled() } }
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
    private func startLesson(_ id: String) {
        lessonId = id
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
        StatPill(.streak, value: streak, accessibilityLabel: Text("\(streak) day streak"))
        StatPill(
            .sparks,
            value: sparks,
            accessibilityLabel: Text("\(sparks) \(Brand.currencyName(for: sparks))")
        )
        // Refreshes each minute so refilled hearts show up. Paid (unlimited) waits for M6.
        TimelineView(.everyMinute) { _ in
            let hearts = heartsStore?.available ?? Hearts.maximum
            StatPill(.hearts, value: hearts, accessibilityLabel: Text("\(hearts) hearts"))
        }
    }
}

#Preview("Light") { HomeView().environment(HeartsStore(defaults: UserDefaults())) }

#Preview("Dark") { HomeView().preferredColorScheme(.dark) }

#Preview("Largest Dynamic Type") { HomeView().dynamicTypeSize(.accessibility5) }
