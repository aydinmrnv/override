import Foundation
import Gamification
import Testing

private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
private let hour: TimeInterval = 60 * 60
private func at(_ hours: Double) -> Date { t0.addingTimeInterval(hours * hour) }

struct HeartsRefillTests {
    @Test func startsFullWithNoTimer() {
        let hearts = Hearts.full
        #expect(hearts.count == 5)
        #expect(hearts.refillStartedAt == nil)
        #expect(hearts.nextRefill(at: t0) == nil)
        #expect(hearts.fullAt(at: t0) == nil)
    }

    @Test func losingFirstHeartStartsTimer() {
        let hearts = Hearts.full.losingOne(at: t0)
        #expect(hearts.count == 4)
        #expect(hearts.refillStartedAt == t0)
        #expect(hearts.nextRefill(at: t0) == at(4))
    }

    @Test func losingMoreKeepsRunningTimer() {
        let hearts = Hearts.full.losingOne(at: t0).losingOne(at: at(1))
        #expect(hearts.count == 3)
        #expect(hearts.refillStartedAt == t0)
        #expect(hearts.nextRefill(at: at(1)) == at(4))
    }

    @Test func noRefillOneSecondBeforeBoundary() {
        let hearts = Hearts(count: 2, refillStartedAt: t0)
        let later = hearts.refilled(at: t0.addingTimeInterval(4 * hour - 1))
        #expect(later.count == 2)
        #expect(later.refillStartedAt == t0)
    }

    @Test func refillsExactlyAtBoundary() {
        let later = Hearts(count: 2, refillStartedAt: t0).refilled(at: at(4))
        #expect(later.count == 3)
        #expect(later.refillStartedAt == at(4))
        #expect(later.nextRefill(at: at(4)) == at(8))
    }

    @Test func partialPeriodCarriesOver() {
        // 9 hours: 2 refills, the third period started at hour 8.
        let later = Hearts(count: 0, refillStartedAt: t0).refilled(at: at(9))
        #expect(later.count == 2)
        #expect(later.refillStartedAt == at(8))
        #expect(later.nextRefill(at: at(9)) == at(12))
    }

    @Test(arguments: [0, 1, 4])
    func neverExceedsMaximum(startCount: Int) {
        let later = Hearts(count: startCount, refillStartedAt: t0).refilled(at: at(1_000))
        #expect(later == .full)
        #expect(later.refillStartedAt == nil)
    }

    @Test func fullAfterExactlyAllPeriods() {
        let hearts = Hearts(count: 0, refillStartedAt: t0)
        #expect(hearts.fullAt(at: t0) == at(20))
        #expect(hearts.refilled(at: at(20)) == .full)
        #expect(hearts.refilled(at: at(20) - 1).count == 4)
    }

    @Test func clockSetBackRestartsTimerWithoutFreeHearts() {
        let hearts = Hearts(count: 1, refillStartedAt: at(10))
        let afterChange = hearts.refilled(at: t0)
        #expect(afterChange.count == 1)
        #expect(afterChange.refillStartedAt == t0)
        #expect(afterChange.nextRefill(at: t0) == at(4))
    }

    @Test func clockJumpForwardRefillsAsElapsed() {
        let later = Hearts(count: 1, refillStartedAt: t0).refilled(at: at(48))
        #expect(later == .full)
    }

    @Test func cannotGoBelowZero() {
        let empty = Hearts(count: 0, refillStartedAt: t0)
        #expect(empty.losingOne(at: at(1)) == empty)
    }

    @Test func initClampsCountAndDropsTimerWhenFull() {
        #expect(Hearts(count: 9, refillStartedAt: t0) == .full)
        #expect(Hearts(count: -3, refillStartedAt: t0).count == 0)
    }

    @Test func missingTimerStartsOnRead() {
        let hearts = Hearts(count: 3, refillStartedAt: nil).refilled(at: t0)
        #expect(hearts.refillStartedAt == t0)
    }

    @Test func roundTripsThroughCodable() throws {
        let hearts = Hearts(count: 2, refillStartedAt: t0)
        let data = try JSONEncoder().encode(hearts)
        #expect(try JSONDecoder().decode(Hearts.self, from: data) == hearts)
    }
}

struct HeartRulesTests {
    @Test func onlyFixedKeyWrongAnswersCostHeartsForFreeLearners() {
        #expect(HeartRules.wrongAnswerCostsHeart(tier: .fixedKey, mode: .standard, plan: .free))
        #expect(!HeartRules.wrongAnswerCostsHeart(tier: .liveChecks, mode: .standard, plan: .free))
        #expect(!HeartRules.wrongAnswerCostsHeart(tier: .rubric, mode: .standard, plan: .free))
    }

    @Test(arguments: [LessonMode.replay, .checkpoint])
    func replayAndCheckpointNeverCostHearts(mode: LessonMode) {
        #expect(!HeartRules.wrongAnswerCostsHeart(tier: .fixedKey, mode: mode, plan: .free))
    }

    @Test func unlimitedPlanNeverLosesHearts() {
        let plan = HeartPlan(hasUnlimitedHearts: true)
        let outcome = HeartRules.apply(correct: false, tier: .fixedKey, mode: .standard, plan: plan, to: .full, at: t0)
        #expect(!outcome.lostHeart)
        #expect(outcome.hearts == .full)
        #expect(outcome.next == .continueLesson)
        #expect(HeartRules.canStart(.standard, hearts: Hearts(count: 0, refillStartedAt: t0), plan: plan, at: t0))
    }

    @Test func correctAnswerKeepsHearts() {
        let outcome = HeartRules.apply(correct: true, tier: .fixedKey, mode: .standard, plan: .free, to: .full, at: t0)
        #expect(!outcome.lostHeart)
        #expect(outcome.hearts == .full)
    }

    @Test func wrongAnswerLosesOneHeart() {
        let outcome = HeartRules.apply(correct: false, tier: .fixedKey, mode: .standard, plan: .free, to: .full, at: t0)
        #expect(outcome.lostHeart)
        #expect(outcome.hearts.count == 4)
        #expect(outcome.next == .continueLesson)
    }

    @Test func losingLastHeartEndsLessonWithNextRefillTime() {
        let one = Hearts(count: 1, refillStartedAt: t0)
        let outcome = HeartRules.apply(correct: false, tier: .fixedKey, mode: .standard, plan: .free, to: one, at: at(1))
        #expect(outcome.lostHeart)
        #expect(outcome.hearts.isEmpty)
        #expect(outcome.next == .outOfHearts(nextRefill: at(4)))
    }

    @Test func refillDueBeforeAnswerIsApplied() {
        // One heart left, but a refill came due: the wrong answer leaves 1, not 0.
        let one = Hearts(count: 1, refillStartedAt: t0)
        let outcome = HeartRules.apply(correct: false, tier: .fixedKey, mode: .standard, plan: .free, to: one, at: at(5))
        #expect(outcome.hearts.count == 1)
        #expect(outcome.next == .continueLesson)
    }

    @Test func emptyHeartsBlockOnlyStandardLessons() {
        let empty = Hearts(count: 0, refillStartedAt: t0)
        #expect(!HeartRules.canStart(.standard, hearts: empty, plan: .free, at: at(1)))
        #expect(HeartRules.canStart(.replay, hearts: empty, plan: .free, at: at(1)))
        #expect(HeartRules.canStart(.checkpoint, hearts: empty, plan: .free, at: at(1)))
        #expect(HeartRules.canStart(.standard, hearts: empty, plan: .free, at: at(4)))
    }
}

struct XPRulesTests {
    @Test func tableValues() {
        #expect(XPRules.baseXP(for: .staticCorrect) == 10)
        #expect(XPRules.baseXP(for: .poolCorrect) == 15)
        #expect(XPRules.baseXP(for: .fallbackCorrect) == 10)
        #expect(XPRules.baseXP(for: .rubric(.pass)) == 15)
        #expect(XPRules.baseXP(for: .rubric(.partial)) == 5)
        #expect(XPRules.baseXP(for: .rubric(.fail)) == 0)
        #expect(XPRules.baseXP(for: .buildChallengePass(firstTry: false)) == 30)
        #expect(XPRules.baseXP(for: .buildChallengePass(firstTry: true)) == 40)
        #expect(XPRules.baseXP(for: .handFixCorrect) == 15)
        #expect(XPRules.baseXP(for: .dailyPuzzleSolved) == 20)
        #expect(XPRules.baseXP(for: .checkpointPassed) == 50)
        #expect(XPRules.baseXP(for: .bossStepPassed) == 20)
        #expect(XPRules.baseXP(for: .lessonComplete) == 10)
        #expect(XPRules.baseXP(for: .perfectLesson) == 10)
        #expect(XPRules.baseXP(for: .none) == 0)
    }

    @Test(arguments: [(0, 10), (3, 16), (5, 20), (-2, 10), (9, 20)])
    func promptDuelScalesAndClampsScore(score: Int, expected: Int) {
        #expect(XPRules.baseXP(for: .promptDuel(promptScore: score)) == expected)
    }

    @Test func replayEarnsHalfRoundedDown() {
        #expect(XPRules.xp(for: .staticCorrect, mode: .replay) == 5)
        #expect(XPRules.xp(for: .poolCorrect, mode: .replay) == 7)
        #expect(XPRules.xp(for: .rubric(.partial), mode: .replay) == 2)
        #expect(XPRules.xp(for: .staticCorrect, mode: .standard) == 10)
    }

    @Test func perfectLessonTotal() {
        let events: [XPEvent] = [.none, .staticCorrect, .staticCorrect, .poolCorrect, .none, .staticCorrect]
        // 10 + 10 + 15 + 10 = 45, + 10 complete + 10 perfect
        #expect(XPRules.lessonTotal(events: events, mistakes: 0, mode: .standard) == 65)
    }

    @Test func lessonWithMistakeHasNoPerfectBonus() {
        let events: [XPEvent] = [.staticCorrect, .none, .staticCorrect]
        #expect(XPRules.lessonTotal(events: events, mistakes: 1, mode: .standard) == 30)
    }

    @Test func replayLessonTotalIsHalved() {
        let events: [XPEvent] = [.staticCorrect, .staticCorrect, .poolCorrect]
        // 5 + 5 + 7 + 5 complete + 5 perfect
        #expect(XPRules.lessonTotal(events: events, mistakes: 0, mode: .replay) == 27)
    }
}
