import Testing
@testable import LearnApp

@MainActor
struct PlacementTests {
    @Test func messagesNameThePartAndThePlace() {
        #expect(Placement.placedMessage("Cache", in: "Check first") == "Cache placed in Check first")
        #expect(Placement.removedMessage("Cache") == "Cache taken out")
    }

    @Test(arguments: [
        (0, [0], 1),
        (1, [0, 1], 2),
        (2, [1, 2], 0),
        (2, [0, 2], 1),
        (1, [0, 1, 2], nil),
    ] as [(Int, Set<Int>, Int?)])
    func focusGoesToTheNextChipStillInTheBank(placed: Int, all: Set<Int>, next: Int?) {
        #expect(Placement.nextUnplaced(after: placed, count: 3) { all.contains($0) } == next)
    }

    @Test func anEmptyBankHasNoNextChip() {
        #expect(Placement.nextUnplaced(after: 0, count: 0) { _ in false } == nil)
    }
}
