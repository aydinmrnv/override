import XCTest

/// Gestures inside exercises that a unit test can't reach (`-UITestExercise <name>`). Keeps
/// screenshots in the test results.
@MainActor
final class ExerciseInteractionTests: XCTestCase {
    private func keepScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Order the Steps (S19): dragging the grip of the first step below the last one moves it there.
    func testDraggingAStepReordersTheAnswer() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestExercise", "order"]
        app.launch()
        for step in ["Compare the quote with the page", "Ask the AI for its source", "Open the link yourself"] {
            let card = app.buttons["Add step: \(step)"]
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            card.tap()
        }
        let first = app.buttons["Step 1: Compare the quote with the page"]
        let last = app.buttons["Step 3: Open the link yourself"]
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertTrue(last.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, "order-placed")

        // The grip is the last part of the card, and is hidden from accessibility.
        let grip = first.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5)).withOffset(CGVector(dx: -22, dy: 0))
        let distance = last.frame.maxY - first.frame.midY
        grip.press(forDuration: 0.1, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: distance)))

        XCTAssertTrue(app.buttons["Step 3: Compare the quote with the page"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Step 1: Ask the AI for its source"].exists)
        keepScreenshot(app, "order-dragged")
        app.buttons["Check"].tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        keepScreenshot(app, "order-checked")
    }
}
