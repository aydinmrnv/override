import CoreGraphics
import Testing
@testable import LearnApp

struct OrderDragTests {
    /// Four rows, 50 high with 10 between them, except the third, which is 110 high.
    private func drag(from: Int, by translation: CGFloat) -> OrderDrag {
        OrderDrag(from: from, translation: translation, heights: [50, 50, 110, 50], spacing: 10)
    }

    @Test(arguments: [
        (0, 0, 0), (0, 30, 0), (0, 31, 1), (0, 120, 1), (0, 121, 2), (0, 900, 3),
        (3, -60, 3), (3, -61, 2), (3, -151, 1), (3, -900, 0), (1, -31, 0),
    ] as [(Int, CGFloat, Int)])
    func aRowIsPassedOnceTheStepIsHalfWayOverIt(from: Int, translation: CGFloat, target: Int) {
        #expect(drag(from: from, by: translation).target == target)
    }

    @Test func passedRowsMakeRoom() {
        let down = drag(from: 0, by: 130)
        #expect((0..<4).map(down.shownPosition) == [2, 0, 1, 3])
        #expect((0..<4).map(down.offset) == [130, -60, -60, 0])
        let up = drag(from: 2, by: -100)
        #expect((0..<4).map(up.shownPosition) == [1, 2, 0, 3])
        #expect((0..<4).map(up.offset) == [120, 120, -100, 0])
    }

    @Test func aStepStaysWithinTheList() {
        #expect(drag(from: 1, by: 900).offset(of: 1) == 180)
        #expect(drag(from: 1, by: -900).offset(of: 1) == -60)
    }

    @Test func aStepWithoutAHeightStaysPut() {
        let drag = OrderDrag(from: 2, translation: 500, heights: [50], spacing: 10)
        #expect(drag.target == 2)
        #expect(drag.offset(of: 0) == 0)
    }
}
