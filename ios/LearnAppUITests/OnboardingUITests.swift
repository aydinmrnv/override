import XCTest

/// Walks onboarding from the welcome screen, checks what must stay in place, and keeps
/// screenshots in the test results (CI uploads them).
@MainActor
final class OnboardingUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = true
    }

    private func launch(_ arguments: [String], largestText: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return app
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Plays the first puzzle, answers every question, reaches the plan page, and keeps screenshots, scrolled ones
    /// included, so the progress bar and the result can be looked at.
    private func runOnboarding(largestText: Bool) {
        let suffix = largestText ? "largest" : "default"
        let app = launch(["-UITestResetOnboarding"], largestText: largestText)
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 10))
        keepScreenshot(app, name: "onboarding-welcome-\(suffix)")
        app.buttons["Start"].tap()

        let bar = app.progressIndicators.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Check"].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "onboarding-puzzle-\(suffix)")
        let barY = bar.frame.midY

        // A wrong answer first: the made-up claim is in view above the result, without scrolling.
        let madeUp = app.buttons["The sign up page is protected too."]
        XCTAssertTrue(scrollAndTap(app, app.buttons["Login pauses after 5 wrong passwords."]))
        app.buttons["Check"].tap()
        let retry = app.buttons["Try again"]
        XCTAssertTrue(retry.waitForExistence(timeout: 5))
        let wrongTitle = app.staticTexts["Not quite. Check it against the source."]
        XCTAssertTrue(wrongTitle.waitForExistence(timeout: 5))
        // Let the result finish sliding in.
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, name: "onboarding-puzzle-wrong-\(suffix)")
        XCTAssertTrue(isInReach(app, wrongTitle), "The result is not in view")
        if !largestText {
            XCTAssertLessThanOrEqual(madeUp.frame.maxY, wrongTitle.frame.minY, "The result covers the made-up claim")
            XCTAssertGreaterThan(madeUp.frame.minY, app.navigationBars.firstMatch.frame.maxY)
        }
        retry.tap()
        XCTAssertTrue(app.buttons["Check"].waitForExistence(timeout: 5))
        // At the largest size the claims are above the result that was just shown.
        for _ in 0..<8 where !isInReach(app, madeUp) { app.swipeDown(velocity: .slow) }
        XCTAssertTrue(scrollAndTap(app, madeUp))
        app.buttons["Check"].tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        let rightTitle = app.staticTexts["Nice. You caught it."]
        XCTAssertTrue(rightTitle.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, name: "onboarding-puzzle-correct-\(suffix)")
        XCTAssertTrue(isInReach(app, rightTitle), "The result is not in view")
        app.swipeUp()
        keepScreenshot(app, name: "onboarding-puzzle-correct-scrolled-\(suffix)")
        app.buttons["Continue"].tap()

        for (index, answer) in [
            "Something small, for myself or a course", "I copy code from a chat, like ChatGPT or Claude",
            "Build and launch my own app", "What happens when a browser loads a page", "2 lessons a day (about 10 min)",
        ].enumerated() {
            let option = app.buttons[answer]
            XCTAssertTrue(option.waitForExistence(timeout: 5))
            XCTAssertEqual(app.progressIndicators.firstMatch.frame.midY, barY, accuracy: 1, "The progress bar moved")
            XCTAssertTrue(scrollAndTap(app, option))
            keepScreenshot(app, name: "onboarding-question-\(index + 1)-\(suffix)")
            app.buttons["Continue"].tap()
        }
        XCTAssertTrue(app.staticTexts["Your plan"].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "onboarding-plan-\(suffix)")
        app.swipeUp()
        keepScreenshot(app, name: "onboarding-plan-scrolled-\(suffix)")
        app.terminate()
    }

    /// XCUITest calls an element behind the pinned footer hittable, and the tap then lands on the
    /// footer, so the middle of the element must also be above the footer's button.
    private func isInReach(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        guard element.isHittable else { return false }
        let footer = app.buttons.matching(NSPredicate(format: "label IN {'Check', 'Try again', 'Continue'}")).firstMatch
        return !footer.exists || element.frame.midY < footer.frame.minY
    }

    private func scrollAndTap(_ app: XCUIApplication, _ element: XCUIElement) -> Bool {
        for _ in 0..<8 {
            if element.waitForExistence(timeout: 1), isInReach(app, element) {
                element.tap()
                return true
            }
            app.swipeUp(velocity: .slow)
        }
        return false
    }

    func testOnboardingDefaultTextSize() {
        runOnboarding(largestText: false)
    }

    func testOnboardingLargestTextSize() {
        runOnboarding(largestText: true)
    }

    /// Waits (5 seconds at most) until `element` has the same place twice in a row.
    private func waitUntilStill(_ element: XCUIElement) {
        var last = element.frame
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.5)
            let frame = element.frame
            if frame == last { return }
            last = frame
        }
    }

    /// The first lesson's card opens on its own when onboarding ends, and only once (S7).
    func testFirstLessonCardOpensAfterOnboarding() {
        let app = launch(["-UITestFinishOnboarding"], largestText: false)
        let start = app.buttons["Start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        // The card counts as there while it still opens, and a tap beside it is then ignored.
        waitUntilStill(start)
        keepScreenshot(app, name: "path-after-onboarding")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2)).tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Daily"].tap()
        app.tabBars.buttons["Learn"].tap()
        XCTAssertFalse(start.waitForExistence(timeout: 3))
    }
}
