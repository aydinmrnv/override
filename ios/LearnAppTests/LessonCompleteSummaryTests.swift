import Foundation
import Grading
import Models
import Testing
@testable import LearnApp

private func summary(
    correct: Int,
    of total: Int,
    duration: TimeInterval = 0,
    hearts: Int? = 5,
    isReplay: Bool = false,
    streak: LessonCompleteSummary.StreakChange? = nil
) -> LessonCompleteSummary {
    LessonCompleteSummary(
        xp: XPRules.lesson(
            exerciseXP: Array(repeating: 10, count: correct) + Array(repeating: 0, count: total - correct),
            mistakes: total - correct,
            isReplay: isReplay
        ),
        correctCount: correct,
        answerCount: total,
        duration: duration,
        heartsLeft: hearts,
        isReplay: isReplay,
        streak: streak
    )
}

private func item(_ n: Int) -> PredictOutput {
    PredictOutput(
        id: "po_test_\(n)",
        unitId: "u01",
        concepts: ["types"],
        difficulty: 1,
        language: .javascript,
        explanation: "Because.",
        payload: PredictOutputPayload(code: ["console.log(\(n));"], options: ["\(n)", "Error"], answerIndex: 0)
    )
}

/// Plays a whole lesson through real grading. `answers[i]` is whether step i is answered right.
@MainActor
private func playedSession(_ answers: [Bool], mode: LessonSession.Mode = .lesson) -> LessonSession {
    let items = answers.indices.map(item)
    let exercises = items.map(Exercise.predictOutput)
    let lesson = Lesson(
        id: "u01-l01",
        unitId: "u01",
        title: "Test",
        step: .learnByHand,
        estimatedMinutes: 3,
        exercises: exercises.map { .staticExercise(id: $0.id) }
    )
    let session = LessonSession(lesson: lesson, exercises: exercises, mode: mode, hearts: 5)
    for (index, correct) in answers.enumerated() {
        session.record(grade(items[index], answerIndex: correct ? 0 : 1))
        session.advance()
    }
    return session
}

struct LessonCompleteWeekTests {
    private func withWeek(streak: LessonCompleteSummary.StreakChange?) -> LessonCompleteSummary {
        let today = LocalDay(year: 2026, month: 12, day: 22)
        return LessonCompleteSummary(
            xp: XPRules.lesson(exerciseXP: [10], mistakes: 0, isReplay: false),
            correctCount: 1, answerCount: 1, duration: 60, heartsLeft: 5, isReplay: false, streak: streak,
            week: StreakWeek(streak: Streak(current: 2, longest: 2, lastActiveDay: today), goalDays: [], today: today)
        )
    }

    @Test func theWeekShowsOnlyWhenTheStreakGrew() {
        #expect(withWeek(streak: .init(from: 1, to: 2)).week?.days.last?.status == .done)
        #expect(withWeek(streak: .init(from: 2, to: 2)).week == nil)
        #expect(withWeek(streak: nil).week == nil)
    }
}

struct LessonCompleteAccuracyTests {
    @Test func allRightIsOneHundred() {
        #expect(summary(correct: 6, of: 6).accuracyPercent == 100)
    }

    @Test func roundsDownSoAMistakeNeverShowsOneHundred() {
        #expect(summary(correct: 199, of: 200).accuracyPercent == 99)
        #expect(summary(correct: 11, of: 12).accuracyPercent == 91)
        #expect(summary(correct: 2, of: 3).accuracyPercent == 66)
    }

    @Test func noGradedAnswerCountsAsOneHundred() {
        #expect(summary(correct: 0, of: 0).accuracyPercent == 100)
    }

    @Test func correctCountIsClampedToAnswers() {
        let clamped = LessonCompleteSummary(
            xp: LessonXP(exercises: 0, completionBonus: 10, perfectBonus: 0),
            correctCount: 9,
            answerCount: 3,
            duration: 0,
            heartsLeft: nil,
            isReplay: false
        )
        #expect(clamped.correctCount == 3)
        #expect(clamped.accuracyPercent == 100)
    }
}

struct LessonCompleteReactionTests {
    @Test func noMistakesIsPerfect() {
        #expect(summary(correct: 5, of: 5).reaction == .perfect)
        #expect(summary(correct: 0, of: 0).reaction == .perfect)
    }

    @Test func seventyPercentOrMoreIsGood() {
        #expect(summary(correct: 7, of: 10).reaction == .good)
        #expect(summary(correct: 9, of: 10).reaction == .good)
    }

    @Test func belowSeventyPercentIsRough() {
        #expect(summary(correct: 6, of: 10).reaction == .rough)
        #expect(summary(correct: 0, of: 4).reaction == .rough)
    }
}

struct LessonCompleteDurationTests {
    @Test(arguments: [
        (0.0, "0:00"), (9.9, "0:09"), (59, "0:59"), (60, "1:00"), (252, "4:12"), (4503, "75:03"),
    ])
    func formatsMinutesAndSeconds(seconds: TimeInterval, expected: String) {
        #expect(summary(correct: 1, of: 1, duration: seconds).formattedDuration == expected)
    }

    @Test func negativeOrInvalidTimeIsZero() {
        #expect(summary(correct: 1, of: 1, duration: -5).formattedDuration == "0:00")
        #expect(summary(correct: 1, of: 1, duration: .nan).formattedDuration == "0:00")
    }
}

struct LessonCompleteStreakTests {
    @Test func grownStreakIsKept() {
        let streak = summary(correct: 1, of: 1, streak: .init(from: 7, to: 8)).streak
        #expect(streak == .init(from: 7, to: 8))
    }

    @Test func aNewStreakNeverCountsFromZero() {
        #expect(LessonCompleteSummary.StreakChange(from: 0, to: 1).countsFrom == 1)
        #expect(LessonCompleteSummary.StreakChange(from: 7, to: 8).countsFrom == 7)
    }

    @Test func unchangedStreakHidesTheRow() {
        #expect(summary(correct: 1, of: 1, streak: .init(from: 8, to: 8)).streak == nil)
    }
}

struct LessonCompleteUnitTests {
    private let units = ["u02", "u01"].map { id in
        Models.Unit(id: id, title: id, concepts: [], basedOn: [], lessonIds: ["\(id)-l1", "\(id)-l2"],
                    checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss")
    }

    private func completed(_ lessonId: String, before: Set<String>) -> Int? {
        LessonCompleteSummary.unitCompleted(by: lessonId, completedBefore: before, units: units)
    }

    @Test func theLastLessonFinishesItsUnit() {
        #expect(completed("u02-l2", before: ["u01-l1", "u02-l1"]) == 2)
        #expect(completed("u01-l1", before: ["u01-l2"]) == 1)
    }

    @Test func otherLessonsReplaysAndBossesDoNot() {
        #expect(completed("u01-l1", before: []) == nil)
        #expect(completed("u01-l2", before: ["u01-l1", "u01-l2"]) == nil)
        #expect(completed("u01-boss", before: ["u01-l1", "u01-l2"]) == nil)
    }
}

struct CelebrationTimingTests {
    @Test func everythingEndsInsideTheCelebration() {
        #expect(CelebrationTiming.fadeDelay >= CelebrationTiming.flyOut)
        #expect(CelebrationTiming.fadeDelay + CelebrationTiming.fade <= CelebrationTiming.total)
        #expect(CelebrationTiming.xpCount <= CelebrationTiming.total)
        #expect(CelebrationTiming.total < 2)
    }
}

struct LessonCompleteGoalTests {
    private func summary(done: Int, target: Int) -> LessonCompleteSummary {
        LessonCompleteSummary(
            xp: LessonXP(exercises: 10, completionBonus: 10, perfectBonus: 0), correctCount: 1, answerCount: 1,
            duration: 0, heartsLeft: nil, isReplay: false,
            goal: DailyGoal(lessonsPerDay: target).progress(lessonsDone: done)
        )
    }

    @Test func theRingFillsFromTheLessonBefore() {
        #expect(summary(done: 1, target: 2).goalFractionBefore == 0)
        #expect(summary(done: 2, target: 2).goalFractionBefore == 0.5)
        #expect(summary(done: 2, target: 2).goal?.isMet == true)
    }

    @Test func aGoalAlreadyMetStaysFull() {
        let extra = summary(done: 4, target: 2)
        #expect(extra.goalFractionBefore == 1)
        #expect(extra.goal?.fraction == 1)
    }
}

@MainActor
struct LessonCompleteFromSessionTests {
    @Test func perfectLessonShowsBonusesAndHearts() {
        let session = playedSession([true, true, true])
        #expect(session.phase == .finished)
        let result = LessonCompleteSummary(session: session, duration: 90)
        #expect(result.xp == LessonXP(exercises: 30, completionBonus: 10, perfectBonus: 10))
        #expect(result.xp.total == 50)
        #expect(result.accuracyPercent == 100)
        #expect(result.heartsLeft == 5)
        #expect(!result.isReplay)
        #expect(result.reaction == .perfect)
        #expect(result.streak == nil)
    }

    @Test func mistakesCostHeartsAndThePerfectBonus() {
        let result = LessonCompleteSummary(session: playedSession([true, false, true, true]), duration: 0)
        #expect(result.xp == LessonXP(exercises: 30, completionBonus: 10, perfectBonus: 0))
        #expect(result.accuracyPercent == 75)
        #expect(result.heartsLeft == 4)
        #expect(result.reaction == .good)
    }

    @Test func replayIsHalfXPWithoutHearts() {
        let result = LessonCompleteSummary(session: playedSession([true, true], mode: .replay), duration: 0)
        #expect(result.isReplay)
        #expect(result.xp == LessonXP(exercises: 10, completionBonus: 5, perfectBonus: 0))
        #expect(result.heartsLeft == nil)
    }

    @Test func reviewCountsAsReplay() {
        let result = LessonCompleteSummary(session: playedSession([true], mode: .review), duration: 0)
        #expect(result.isReplay)
    }
}
