import Testing
@testable import LearnApp

struct PathRevealTests {
    @Test func showsRealProgressWhenNothingCoversThePath() {
        #expect(PathReveal().shown(completed: ["a"]) == ["a"])
        #expect(!PathReveal().hasNews(completed: ["a"]))
    }

    @Test func keepsThePathStillUntilTheLessonCloses() {
        var reveal = PathReveal()
        reveal.hold(completed: ["a"])
        #expect(reveal.shown(completed: ["a", "b"]) == ["a"])
        #expect(reveal.hasNews(completed: ["a", "b"]))
        reveal.release()
        #expect(reveal.shown(completed: ["a", "b"]) == ["a", "b"])
        #expect(!reveal.hasNews(completed: ["a", "b"]))
    }

    @Test func quittingALessonHasNoNews() {
        var reveal = PathReveal()
        reveal.hold(completed: ["a"])
        #expect(!reveal.hasNews(completed: ["a"]))
    }

    @Test func aSecondHoldKeepsTheFirstState() {
        var reveal = PathReveal()
        reveal.hold(completed: [])
        reveal.hold(completed: ["a"])
        #expect(reveal.shown(completed: ["a"]).isEmpty)
    }
}
