#if DEBUG
import Models
import SwiftUI

/// Screens the UI tests open on their own with `-UITestScreen <name>` (`RewardScreenTests`,
/// `SparkStoreUITests`, `AccessibilityAuditTests`), filled with preview data.
enum UITestScreens {
    static func screen(named name: String) -> AnyView? {
        switch name {
        case "daily-play": AnyView(DailyBugPlayView(slot: dailySlot, puzzle: .hallucination(PromptingPreviewData.spotHallucination)))
        // The App Store has no products in CI, so the store shows sample packs.
        case "spark-store": AnyView(SparkStoreView(seller: SparkStorePreviewSeller()))
        case "daily-solved": AnyView(ScrollView { DailyBugTodayHero(
            slot: dailySlot,
            result: DailyCatchResult(day: dailySlot.day, number: 18, kind: .hallucination, solved: true, timeMs: 84_000, topPercent: 12),
            isOffline: false, nextPuzzle: .now.addingTimeInterval(30_150)) {} })
        case "daily-missed": AnyView(ScrollView { DailyBugTodayHero(
            slot: dailySlot,
            result: DailyCatchResult(day: dailySlot.day, number: 18, kind: .hallucination, solved: false, timeMs: nil),
            isOffline: false, nextPuzzle: .now.addingTimeInterval(1_350)) {} })
        case "daily-archive": AnyView(NavigationStack { DailyBugArchiveView { _ in } })
        case "out-of-hearts": AnyView(Color.clear.sheet(isPresented: .constant(true)) {
            OutOfHeartsSheet(context: .path, nextRefill: .now.addingTimeInterval(11_000), canPractice: true,
                             onKeepGoing: {}, onPractice: {}, onClose: {})
        })
        case "out-of-sparks": AnyView(Color.clear.sheet(isPresented: .constant(true)) {
            OutOfSparksSheet(context: .live, cost: 1, onContinueWithout: {}, onKeepGoing: {}, onGetSparks: {})
                .environment(SparksStore(defaults: UserDefaults(suiteName: "uitest.sparks.empty") ?? .standard))
        })
        case "milestone-7": AnyView(StreakMilestoneView(growth: .preview(to: 7, earnedFreeze: true)) {})
        case "milestone-100": AnyView(StreakMilestoneView(growth: .preview(to: 100, earnedFreeze: false)) {})
        case "checkpoint-passed": AnyView(CheckpointResultView(
            result: CheckpointResult(correct: 12, total: 13, launch: CheckpointLaunch(
                unitId: "u06", unitNumber: 6, isTestOut: true, testOutLessonIds: ["u05-l01"], firstTestOutUnit: 5, isRetake: false
            )),
            onContinue: {}, onRetry: {}, onReplay: { _ in }))
        case "checkpoint-failed": AnyView(CheckpointResultView(result: .previewFailed, onContinue: {}, onRetry: {}, onReplay: { _ in }))
        case "path-more": AnyView(PathMorePreview())
        case "path-advance": AnyView(PathAdvancePreview())
        case "plan-editor": AnyView(PlanEditorPreview())
        case "plan-chat": AnyView(PlanChatPreview())
        case "teach-pictures": AnyView(TeachCardView(card: TeachPicturePreviewData.card) {})
        case "lesson-complete": AnyView(LessonCompleteView(summary: LessonCompletePreview.perfect) {})
        case "unit-complete": AnyView(LessonCompleteView(summary: LessonCompletePreview.unit) {})
        case "lesson-complete-replay": AnyView(LessonCompleteView(summary: LessonCompletePreview.replay) {})
        // Any teach card by its content id, such as `tc_s15_0001`, to look at its pictures.
        default: teachCard(named: name)
        }
    }

    private static func teachCard(named id: String) -> AnyView? {
        let library = ContentLibrary.bundled()
        let lesson = library.lessons.values.first { $0.exercises.contains(.teachCard(id: id)) }
        return library.teachCards[id].map { AnyView(TeachCardView(card: $0, lessonTitle: lesson?.title) {}) }
    }

    private static let dailySlot = DailyCatchSlot(day: LocalDay(year: 2026, month: 12, day: 18), number: 18, kind: .hallucination, itemId: "sth_preview")
}
#endif
