import XCTest

/// The Spark store at the default and the largest text size, with sample packs (issue #313).
/// Keeps screenshots, so the layout can be looked at in the CI results.
@MainActor
final class SparkStoreUITests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    private func launch(dark: Bool = false, largestText: Bool = false) -> XCUIApplication {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        let app = XCUIApplication()
        app.launchArguments = ["-UITestScreen", "spark-store"]
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        XCTAssertTrue(app.navigationBars["Sparks"].waitForExistence(timeout: 10))
        return app
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testDefaultTextSize() {
        for dark in [false, true] {
            let app = launch(dark: dark)
            XCTAssertTrue(app.buttons["Buy 1,500 Sparks for $6.99"].waitForExistence(timeout: 5))
            keepScreenshot(app, name: "spark-store-default-\(dark ? "dark" : "light")")
            app.terminate()
        }
    }

    func testLargestTextGivesThePriceItsOwnFullWidthButton() {
        let app = launch(dark: true, largestText: true)
        keepScreenshot(app, name: "spark-store-largest-0")
        let buy = app.buttons["Buy 1,500 Sparks for $6.99"]
        for page in 1...8 where !(buy.exists && buy.isHittable) {
            app.swipeUp(velocity: .slow)
            keepScreenshot(app, name: "spark-store-largest-\(page)")
        }
        XCTAssertTrue(buy.exists)
        XCTAssertGreaterThan(buy.frame.width, app.frame.width / 2)
        XCTAssertGreaterThanOrEqual(buy.frame.height, 44)
    }
}
