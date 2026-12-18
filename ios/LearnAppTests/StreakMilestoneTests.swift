import Foundation
import Models
import Testing
@testable import LearnApp

@MainActor
struct StreakMilestoneTests {
    @Test func milestoneSparksMatchTheDocs() {
        #expect(StreakBonus.amount(forDays: 7) == 20)
        #expect(StreakBonus.amount(forDays: 30) == 50)
        #expect(StreakBonus.amount(forDays: 100) == 150)
        #expect(StreakBonus.amount(forDays: 8) == 0)
    }

    @Test func milestonesComeFromTheStreakRules() {
        var streak = Streak.empty
        var milestones: [Int] = []
        var freezes = 0
        var day = LocalDay(year: 2026, month: 1, day: 1)
        for _ in 1...100 {
            if let growth = streak.recordGoalMet(on: day, isPaid: false), let m = growth.milestone {
                milestones.append(m)
                if growth.earnedFreeze { freezes += 1 }
            }
            day = day.adding(days: 1)
        }
        #expect(milestones == [7, 30, 100])
        #expect(freezes == 2)
    }

    @Test func shareTextNamesNoOne() {
        let text = StreakShare.text(days: 30, url: nil)
        #expect(text.hasPrefix("30 days in a row getting better at AI with "))
        #expect(!text.contains("\u{2014}"))
    }
}
