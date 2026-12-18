import Foundation
import Models
import Testing
@testable import LearnApp

private func unit(_ id: String, lessons: [String], freeFrom: String? = nil) -> Models.Unit {
    Models.Unit(id: id, title: "Unit \(id)", concepts: [], basedOn: [], lessonIds: lessons,
                checkpointLessonId: "\(id)-cp", bossLessonId: "\(id)-boss", freeFrom: freeFrom)
}

@MainActor
private func path(isPaid: Bool, today: String?, completed: Set<String> = []) -> PathModel {
    let units = [
        unit("u01", lessons: ["u01-l01", "u01-l02"]),
        unit("u02", lessons: ["u02-l01"], freeFrom: "2026-12-28"),
        unit("u03", lessons: ["u03-l01"]),
    ]
    var lessons: [String: Lesson] = [:]
    for unit in units {
        for id in unit.lessonIds + [unit.checkpointLessonId!, unit.bossLessonId!] {
            lessons[id] = Lesson(id: id, unitId: unit.id, title: id, step: .learnIdea, estimatedMinutes: 4, exercises: [])
        }
    }
    return PathModel(units: units, lessons: lessons, isPlayable: { _ in true }, completedLessonIds: completed,
                     isPaid: isPaid, today: today)
}

@MainActor
private func node(_ model: PathModel, _ id: String) -> PathModel.Node? {
    model.units.flatMap(\.nodes).first { $0.id == id }
}

private let u01Done: Set<String> = ["u01-l01", "u01-l02", "u01-cp"]

@MainActor
struct EarlyAccessTests {
    @Test func freeLearnersSeeTheUnitLockedUntilItsDate() throws {
        let model = path(isPaid: false, today: "2026-12-18", completed: u01Done)
        let section = try #require(model.units.first { $0.id == "u02" })
        #expect(section.earlyAccess == .lockedUntil("2026-12-28"))
        #expect(section.nodes.allSatisfy { $0.isEarlyAccessLocked && $0.state == .locked && !$0.isPlayable })
    }

    @Test func aLockedEarlyUnitNeverBlocksTheUnitsAfterIt() {
        let model = path(isPaid: false, today: "2026-12-18", completed: u01Done)
        #expect(model.currentLessonId == "u03-l01")
    }

    @Test func aLockedEarlyCheckpointIsNoTestOut() throws {
        let model = path(isPaid: false, today: "2026-12-18")
        let checkpoint = try #require(node(model, "u02-cp"))
        #expect(!checkpoint.isPlayable)
        #expect(model.checkpointLaunch(for: checkpoint) == nil)
    }

    @Test func paidLearnersPlayItNowWithATag() throws {
        let model = path(isPaid: true, today: "2026-12-18", completed: u01Done)
        let section = try #require(model.units.first { $0.id == "u02" })
        #expect(section.earlyAccess == .open)
        #expect(model.currentLessonId == "u02-l01")
        #expect(node(model, "u02-l01")?.isEarlyAccessLocked == false)
    }

    @Test(arguments: ["2026-12-28", "2027-01-03"])
    func itOpensForEveryoneOnItsDate(today: String) throws {
        let model = path(isPaid: false, today: today, completed: u01Done)
        let section = try #require(model.units.first { $0.id == "u02" })
        #expect(section.earlyAccess == nil)
        #expect(model.currentLessonId == "u02-l01")
    }

    @Test func noDayMeansNoEarlyAccess() {
        #expect(path(isPaid: false, today: nil).units.allSatisfy { $0.earlyAccess == nil })
    }

    @Test func malformedDatesNeverLock() {
        let typo = unit("u09", lessons: [], freeFrom: "28/12/2026")
        #expect(!typo.isEarlyAccess(today: "2026-12-18"))
        #expect(typo.freeFromDate() == nil)
    }

    @Test func dayFormatting() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let date = try #require(ISO8601DateFormatter().date(from: "2026-12-18T07:30:00Z"))
        #expect(Models.Unit.day(of: date, calendar: calendar) == "2026-12-17")
        let parsed = try #require(Models.Unit.date(fromDay: "2026-12-28", calendar: calendar))
        #expect(Models.Unit.day(of: parsed, calendar: calendar) == "2026-12-28")
    }

    @Test func unitsWithoutTheFieldStillDecode() throws {
        let json = #"{"id":"u01","title":"T","concepts":[],"basedOn":[],"lessonIds":[]}"#
        let decoded = try JSONDecoder().decode(Models.Unit.self, from: Data(json.utf8))
        #expect(decoded.freeFrom == nil)
        let early = #"{"id":"u13","title":"T","concepts":[],"basedOn":[],"lessonIds":[],"freeFrom":"2027-01-10"}"#
        #expect(try JSONDecoder().decode(Models.Unit.self, from: Data(early.utf8)).freeFrom == "2027-01-10")
    }
}
