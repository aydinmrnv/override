import Testing
@testable import LearnApp

@MainActor
struct LessonLaunchRuleTests {
    @Test func startOpensLessonWithHearts() {
        let outcome = LessonLaunchRule.outcome(lessonId: "u01-l01", mode: .lesson, isOutOfHearts: false, completedLessonIds: [])
        #expect(outcome == .open(LessonLaunch(lessonId: "u01-l01", mode: .lesson)))
    }

    @Test func startWithNoHeartsShowsOutOfHearts() {
        let outcome = LessonLaunchRule.outcome(lessonId: "u01-l01", mode: .lesson, isOutOfHearts: true, completedLessonIds: ["u01-l01"])
        #expect(outcome == .outOfHearts)
    }

    @Test(arguments: [LessonSession.Mode.replay, .review])
    func replayNeverNeedsHearts(mode: LessonSession.Mode) {
        let outcome = LessonLaunchRule.outcome(lessonId: "u01-l01", mode: mode, isOutOfHearts: true, completedLessonIds: ["u01-l01"])
        #expect(outcome == .open(LessonLaunch(lessonId: "u01-l01", mode: mode)))
    }

    @Test func onlyCompletedLessonsCanBeReplayed() {
        let outcome = LessonLaunchRule.outcome(lessonId: "u01-l02", mode: .replay, isOutOfHearts: false, completedLessonIds: ["u01-l01"])
        #expect(outcome == nil)
    }

    @Test func practiceOpensMostRecentCompletedLessonInReview() {
        #expect(LessonLaunchRule.practice(mostRecentCompletedLessonId: "u01-l02") == LessonLaunch(lessonId: "u01-l02", mode: .review))
        #expect(LessonLaunchRule.practice(mostRecentCompletedLessonId: nil) == nil)
    }

    @Test func launchIdsDifferByMode() {
        #expect(LessonLaunch(lessonId: "u01-l01", mode: .lesson).id != LessonLaunch(lessonId: "u01-l01", mode: .replay).id)
    }
}
