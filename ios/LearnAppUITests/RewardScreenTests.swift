import XCTest

/// Opens the Daily Catch and reward screens with preview data (`-UITestScreen <name>`), checks
/// what must be on screen, and keeps screenshots in the test results (CI uploads them).
@MainActor
final class RewardScreenTests: XCTestCase {
    private struct Look {
        let name: String
        let dark: Bool
        let largestText: Bool
    }

    private static let looks = [
        Look(name: "light", dark: false, largestText: false),
        Look(name: "dark-largest", dark: true, largestText: true),
    ]

    override func setUp() async throws {
        continueAfterFailure = true
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    private func open(_ screen: String, _ look: Look) -> XCUIApplication {
        XCUIDevice.shared.appearance = look.dark ? .dark : .light
        let app = XCUIApplication()
        app.launchArguments = ["-UITestScreen", screen]
        if look.largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return app
    }

    private func keepScreenshot(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testDailyCatchPlay() {
        for look in Self.looks {
            let app = open("daily-play", look)
            let timer = app.descendants(matching: .any)["Timer"].firstMatch
            XCTAssertTrue(timer.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["3 tries left"].exists)
            XCTAssertTrue(app.descendants(matching: .any)["AI said this"].exists)
            keepScreenshot(app, "daily-play-\(look.name)")
            app.buttons["The city added 12 bike lanes."].tap()
            keepScreenshot(app, "daily-play-wrong-\(look.name)")
            XCTAssertTrue(app.staticTexts["2 tries left"].waitForExistence(timeout: 5))

            // Leaving asks first, with both ways out on screen, and keeps the penalty.
            app.buttons["Close"].tap()
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 5))
            XCTAssertTrue(alert.buttons["Leave"].isHittable)
            XCTAssertTrue(alert.buttons["Keep playing"].isHittable)
            keepScreenshot(app, "daily-leave-\(look.name)")
            alert.buttons["Keep playing"].tap()

            app.buttons["Accidents fell by half."].tap()
            XCTAssertTrue(timer.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.buttons["Share"].isHittable)
            XCTAssertTrue(app.buttons["Done"].isHittable)
            keepScreenshot(app, "daily-result-\(look.name)")
            app.terminate()
        }
    }

    /// The main button of both sheets shows without scrolling, at every text size.
    func testOutOfHeartsAndSparksSheets() {
        for look in Self.looks {
            for (screen, button) in [("out-of-hearts", "Get unlimited hearts"), ("out-of-sparks", "Use the saved version")] {
                let app = open(screen, look)
                XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 10))
                XCTAssertTrue(app.buttons[button].isHittable)
                keepScreenshot(app, "\(screen)-\(look.name)")
                app.terminate()
            }
        }
    }

    /// Finishing a lesson turns its node into a done one and opens the next one (S8).
    func testPathNodeFillsInAfterItsLesson() {
        let app = open("path-advance", Self.looks[0])
        let current = app.buttons["Lesson 2, Lesson 2, current"]
        XCTAssertTrue(current.waitForExistence(timeout: 10))
        keepScreenshot(app, "path-advance-before")
        current.tap()
        XCTAssertTrue(app.buttons["Lesson 2, Lesson 2, complete"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Lesson 3, Lesson 3, current"].exists)
        keepScreenshot(app, "path-advance-after")
        app.terminate()
    }

    func testStreakMilestones() {
        for look in Self.looks {
            for screen in ["milestone-7", "milestone-100"] {
                let app = open(screen, look)
                XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 10))
                XCTAssertTrue(app.buttons["Continue"].isHittable)
                XCTAssertTrue(app.buttons["Share"].isHittable)
                // After the celebration.
                Thread.sleep(forTimeInterval: 2)
                keepScreenshot(app, "\(screen)-\(look.name)")
                app.terminate()
            }
        }
    }

    func testCheckpointResults() {
        for look in Self.looks {
            for (screen, button) in [("checkpoint-passed", "Continue"), ("checkpoint-failed", "Try again")] {
                let app = open(screen, look)
                XCTAssertTrue(app.buttons[button].waitForExistence(timeout: 10))
                XCTAssertTrue(app.buttons[button].isHittable)
                if screen == "checkpoint-failed" {
                    XCTAssertTrue(app.buttons["Replay lesson 2: Plan before code"].exists)
                }
                // After the celebration.
                Thread.sleep(forTimeInterval: 2)
                keepScreenshot(app, "\(screen)-\(look.name)")
                app.terminate()
            }
        }
    }

    func testLessonComplete() {
        for look in Self.looks {
            for screen in ["lesson-complete", "lesson-complete-replay", "unit-complete"] {
                let app = open(screen, look)
                XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 10))
                keepScreenshot(app, "\(screen)-burst-\(look.name)")
                // After the celebration.
                Thread.sleep(forTimeInterval: 2)
                XCTAssertTrue(app.buttons["Continue"].isHittable)
                keepScreenshot(app, "\(screen)-\(look.name)")
                app.terminate()
            }
        }
    }

    func testDailyCatchArchive() {
        for look in Self.looks {
            let app = open("daily-archive", look)
            XCTAssertTrue(app.navigationBars["Past puzzles"].waitForExistence(timeout: 10))
            keepScreenshot(app, "daily-archive-\(look.name)")
            app.terminate()
        }
    }

    func testDailyCatchPlayedCards() {
        for look in Self.looks {
            for screen in ["daily-solved", "daily-missed"] {
                let app = open(screen, look)
                XCTAssertTrue(app.buttons["See the answer"].waitForExistence(timeout: 10))
                keepScreenshot(app, "\(screen)-\(look.name)")
                app.terminate()
            }
        }
    }
}
