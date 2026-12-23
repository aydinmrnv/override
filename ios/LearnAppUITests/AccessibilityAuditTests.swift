import XCTest

/// Runs Xcode's accessibility audit (`performAccessibilityAudit`) on the main flows, at the
/// default text size and at the largest accessibility size (issue #53, CLAUDE.md Definition of
/// done). It checks contrast, element labels, hit regions (44pt), Dynamic Type support, clipped
/// text, and traits on every screen it reaches.
///
/// Every finding is printed with an `A11Y-AUDIT` prefix so CI logs list them all. Findings in
/// `knownIssues` are reported but don't fail the test; anything new fails it.
///
/// Contrast findings are reported as warnings and don't fail the test. The audit samples screen
/// pixels, so text under the iOS 26 glass tab bar and toolbar, or mid animation, is flagged even
/// when its colors pass. Token contrast is enforced exactly by `.github/scripts/check-contrast.mjs`
/// (every text token meets 4.5:1 on every surface, light and dark).
@MainActor
final class AccessibilityAuditTests: XCTestCase {
    /// Findings that come from system UI we can't change. Matched against the element label.
    private static let knownIssues: [String] = []

    /// The code in the Code Review and Fill the Blank exercises. Code stops growing at `accessibility2` on purpose
    /// (docs/decisions/open/2026-12-22-code-text-size-cap.md), which the audit reports as
    /// "partially unsupported". Only that finding, on these lines and their line numbers, is
    /// expected. `testCodeGrowsWithTheTextSize` checks that code still scales up to the cap.
    private static let cappedCode: Set<String> = [
        "async function showWeather(city) {",
        "const key = \"WEATHER-KEY-123\";",
        "const res = await fetch(`https://api.example.com/weather?q=${city}&key=${key}`);",
        "const data = await res.json();",
        "render(data);",
        "}",
        // Fill the Blank in code, split at its blank.
        "let total = 0;",
        "for (let i = 0; i",
        "items.length; i++) {",
        "total += items[i];",
    ]

    private static func isCappedCode(_ issue: XCUIAccessibilityAuditIssue, label: String) -> Bool {
        issue.auditType == .dynamicType && issue.compactDescription.contains("partially unsupported")
            && (cappedCode.contains(label.trimmingCharacters(in: .whitespaces)) || Int(label) != nil)
    }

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

    /// Runs the checks that can fail the test, then contrast on its own. One audit has a fixed
    /// time limit, and contrast (which samples pixels) uses up most of it on a busy CI machine.
    ///
    /// `reopen` opens the same screen with extra launch arguments. Pass it for a list longer than
    /// the screen: Dynamic Type findings there are then settled by measuring the text (`TextGrowth`).
    private func audit(_ app: XCUIApplication, screen: String, reopen: (([String]) -> XCUIApplication)? = nil) {
        var toMeasure: Set<String> = []
        do {
            var findings = try runAuditUntilItFinishes(app, for: .all.subtracting(.contrast), screen: screen)
            if reopen != nil {
                let fonts = findings.filter(\.isDynamicType)
                findings.removeAll(where: \.isDynamicType)
                toMeasure = Set(fonts.map(\.label))
                // A finding without an element could be any text here, so all of it must grow.
                if toMeasure.remove("") != nil { toMeasure.formUnion(TextGrowth.labels(in: app)) }
            }
            XCTAssertTrue(findings.isEmpty, "\(findings.count) accessibility findings on \(screen):\n" + findings.map(\.line).joined(separator: "\n"))
        } catch {
            XCTFail("Audit could not run on \(screen): \(error)")
        }
        do {
            _ = try runAuditUntilItFinishes(app, for: .contrast, screen: screen)
        } catch {
            // Contrast findings are only ever warnings, so a missing contrast audit is one too.
            print("A11Y-AUDIT [\(screen)] warning: contrast audit could not run: \(error)")
        }
        if let reopen, !toMeasure.isEmpty {
            let fixed = TextGrowth.labelsThatDoNotGrow(toMeasure, open: reopen)
            XCTAssertTrue(fixed.isEmpty, "Text on \(screen) does not grow with Dynamic Type: \(fixed)")
        }
    }

    private struct Finding {
        let label: String
        let isDynamicType: Bool
        let line: String
    }

    /// An audit that runs out of time checked nothing, so it runs again after a pause: a CI
    /// simulator is slow for a while after it starts. The last timeout throws.
    private func runAuditUntilItFinishes(_ app: XCUIApplication, for types: XCUIAccessibilityAuditType, screen: String) throws -> [Finding] {
        for attempt in 1..<Self.auditAttempts {
            do {
                return try runAudit(app, for: types, screen: screen)
            } catch let error as NSError where error.code == Self.auditTimedOut {
                print("A11Y-AUDIT [\(screen)] timed out (attempt \(attempt)), running it again")
                Thread.sleep(forTimeInterval: 10)
            }
        }
        return try runAudit(app, for: types, screen: screen)
    }

    private static let auditAttempts = 4

    /// `com.apple.xcode.xctest.accessibilityAudit`, "Audit failed to complete in time".
    private static let auditTimedOut = -56

    /// Audits the screen once and returns the findings that fail the test.
    private func runAudit(_ app: XCUIApplication, for types: XCUIAccessibilityAuditType, screen: String) throws -> [Finding] {
        var findings: [Finding] = []
        try app.performAccessibilityAudit(for: types) { issue in
            let label = issue.element?.label ?? ""
            let isContrast = issue.auditType == .contrast
            let line = "A11Y-AUDIT [\(screen)]\(isContrast ? " warning" : "") \(issue.auditType): \(issue.compactDescription) | element: \"\(label)\" | \(issue.detailedDescription)"
            print(line)
            let known = Self.knownIssues.contains { !$0.isEmpty && label.contains($0) } || Self.isCappedCode(issue, label: label)
            if !known && !isContrast { findings.append(Finding(label: label, isDynamicType: issue.auditType == .dynamicType, line: line)) }
            return true
        }
        return findings
    }

    private func runFlows(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"

        // Onboarding welcome.
        let onboarding = launch(["-UITestResetOnboarding"], largestText: largestText)
        XCTAssertTrue(onboarding.buttons["Start"].waitForExistence(timeout: 10))
        audit(onboarding, screen: "Welcome, \(size)")
        onboarding.terminate()

        // The three tabs.
        let app = launch(["-UITestSkipOnboarding"], largestText: largestText)
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        audit(app, screen: "Learn, \(size)") { arguments in
            let learn = XCUIApplication()
            learn.launchArguments = ["-UITestSkipOnboarding"] + arguments
            learn.launch()
            XCTAssertTrue(learn.tabBars.firstMatch.waitForExistence(timeout: 10))
            return learn
        }
        // Measuring text opens the app at other sizes and closes it.
        if app.state != .runningForeground {
            app.launch()
            XCTAssertTrue(tabs.waitForExistence(timeout: 10))
        }
        tabs.buttons["Daily"].tap()
        audit(app, screen: "Daily, \(size)")
        tabs.buttons["Profile"].tap()
        audit(app, screen: "Profile, \(size)") { arguments in
            let profile = XCUIApplication()
            profile.launchArguments = ["-UITestSkipOnboarding"] + arguments
            profile.launch()
            let tab = profile.tabBars.firstMatch.buttons["Profile"]
            XCTAssertTrue(tab.waitForExistence(timeout: 10))
            tab.tap()
            return profile
        }
        app.terminate()

        // The first lesson: path node, start card, first step. A fresh launch opens on Learn: in CI
        // a tap on the Learn tab right after the Profile audit had no effect.
        app.launch()
        let current = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "current")).firstMatch
        // On a small phone the largest text fills the screen with the header, and the path below it
        // loads as it scrolls into view.
        if !current.waitForExistence(timeout: 10) {
            for _ in 0..<4 where !current.exists { app.swipeUp(velocity: .slow) }
        }
        guard current.exists else { return XCTFail("The current lesson is not a button") }
        current.tap()
        let start = app.buttons["Start"]
        guard start.waitForExistence(timeout: 5) else { return XCTFail("The start card did not open") }
        audit(app, screen: "Lesson start card, \(size)")
        start.tap()
        guard app.buttons["Quit lesson"].waitForExistence(timeout: 5) else { return XCTFail("The lesson did not open") }
        audit(app, screen: "Lesson first step, \(size)")
    }

    private func box(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
    }

    private func text(_ part: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// Audits the hands-on exercises, plays the System Design run, and keeps a screenshot of
    /// each screen in the test results (CI uploads them, so a change can be looked at).
    private func runHandsOn(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"
        for name in ["build", "trace", "find", "pack", "memory", "drive", "query", "hallucination", "buildPrompt", "pickPrompt", "codeReview", "fill", "fillCode"] {
            // The wrong build plays four stops. At the normal pace that is over in about 4 seconds,
            // which a busy CI machine can miss.
            let pace = name == "build" ? ["-UITestRunPace", "4"] : []
            let app = launch(["-UITestExercise", name] + pace, largestText: largestText)
            XCTAssertTrue(app.scrollViews.firstMatch.waitForExistence(timeout: 10))
            if name == "drive" {
                // The agent's work plays out first, then the choices show.
                XCTAssertTrue(app.buttons["Great, merge it."].waitForExistence(timeout: 10))
                sleep(1)
            }
            audit(app, screen: "Exercise \(name), \(size)")
            keepScreenshot(app, name: "\(name)-\(largestText ? "largest" : "default")")
            if largestText, ["build", "trace", "find"].contains(name) {
                app.swipeUp()
                keepScreenshot(app, name: "\(name)-largest-diagram")
                app.swipeUp()
                keepScreenshot(app, name: "\(name)-largest-diagram-end")
            }
            if name == "build", !largestText {
                scroll(app, until: app.buttons["Load balancer"].firstMatch, isAbove: app.buttons["Run it"])
                app.buttons["Load balancer"].firstMatch.tap()
                app.buttons["Queue"].firstMatch.tap()
                keepScreenshot(app, name: "build-filled")
                XCTAssertTrue(app.buttons["Run it"].isEnabled, "Both parts should be placed")
                app.buttons["Run it"].tap()
                XCTAssertTrue(app.buttons["Skip"].waitForExistence(timeout: 5), "The run did not start, or was over already")
                keepScreenshot(app, name: "build-running")
                XCTAssertTrue(app.buttons["Skip"].waitForNonExistence(timeout: 30))
                keepScreenshot(app, name: "build-failed-run")
            }
            if name == "trace" {
                let size = largestText ? "largest" : "default"
                // The browser is where the request starts. The database has no arrow to it.
                let start = text("Sends POST /orders", in: app)
                scroll(app, until: box("Database", in: app), isAbove: start)
                box("Database", in: app).tap()
                let miss = app.staticTexts["There is no arrow between Browser and Database."]
                XCTAssertTrue(miss.waitForExistence(timeout: 5))
                XCTAssertTrue(miss.isHittable, "The reason for a wrong tap is off screen")
                keepScreenshot(app, name: "trace-miss-\(size)")
                box("API", in: app).tap()
                let stop = text("Checks the user and the price", in: app)
                XCTAssertTrue(stop.waitForExistence(timeout: 5))
                XCTAssertTrue(stop.isHittable, "What happens at a stop is off screen")
                sleep(1)
                keepScreenshot(app, name: "trace-stop-2-\(size)")
                scroll(app, until: box("Database", in: app), isAbove: stop)
                box("Database", in: app).tap()
                XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 10))
                sleep(2)
                keepScreenshot(app, name: "trace-wrong-\(size)")
            }
            if name == "pack" {
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "login.test.ts")).firstMatch.tap()
                app.buttons["Check"].tap()
                let missed = app.descendants(matching: .any).matching(NSPredicate(format: "value == %@", "Left out, was needed"))
                XCTAssertTrue(missed.firstMatch.waitForExistence(timeout: 5))
                keepScreenshot(app, name: "pack-wrong-\(largestText ? "largest" : "default")")
            }
            if name == "fill" {
                fillBothBlanks(in: app)
                keepScreenshot(app, name: "fill-filled-\(largestText ? "largest" : "default")")
                app.buttons["Check"].tap()
                let graded = app.descendants(matching: .any).matching(NSPredicate(
                    format: "label CONTAINS %@", "Blank 1, filled with in 3 bullets, Correct, Blank 2, filled with make it good, Incorrect."
                ))
                XCTAssertTrue(graded.firstMatch.waitForExistence(timeout: 5))
                keepScreenshot(app, name: "fill-graded-\(largestText ? "largest" : "default")")
            }
            if name == "drive", !largestText {
                app.buttons["Great, merge it."].tap()
                app.buttons["Send"].tap()
                XCTAssertTrue(app.staticTexts["Rewind. Try another move."].waitForExistence(timeout: 5))
                keepScreenshot(app, name: "drive-rewind")
                choose("Run the cart tests and show me the output.", in: app)
                app.buttons["Send"].tap()
                XCTAssertTrue(app.buttons["Delete the failing tests."].waitForExistence(timeout: 5))
                sleep(1)
                keepScreenshot(app, name: "drive-move-2")
            }
            app.terminate()
        }
    }

    /// Fills "Summarize this report for my team [ ], [ ]." with a right and a wrong chip.
    private func fillBothBlanks(in app: XCUIApplication) {
        for token in ["in 3 bullets", "make it good"] {
            let chip = app.buttons["Insert \(token)"]
            for _ in 0..<6 where !chip.isHittable { app.swipeUp(velocity: .slow) }
            chip.tap()
        }
    }

    /// Answers a one-tap exercise and checks the result banner: Continue is on screen without
    /// scrolling, part of the exercise stays above the banner, and its end can be read there.
    private func runResultBanner(largestText: Bool) {
        let size = largestText ? "largest" : "default"
        for (name, choice) in [("find", "Server 1"), ("find", "Database")] {
            let app = launch(["-UITestExercise", name], largestText: largestText)
            // Other boxes name this one in their label ("connects to Server 1").
            let box = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", choice)).firstMatch
            XCTAssertTrue(box.waitForExistence(timeout: 10))
            scroll(app, until: box, isAbove: app.buttons["Check"])
            box.tap()
            let checkFrame = app.buttons["Check"].frame
            app.buttons["Check"].tap()
            let next = app.buttons["Continue"]
            XCTAssertTrue(next.waitForExistence(timeout: 5))
            // Let the banner finish sliding in.
            Thread.sleep(forTimeInterval: 1)
            XCTAssertTrue(next.isHittable, "Continue is off screen at \(size) text")
            XCTAssertTrue(app.windows.firstMatch.frame.contains(next.frame))
            XCTAssertEqual(next.frame.midY, checkFrame.midY, accuracy: 2, "Continue moved from where Check was")
            XCTAssertEqual(next.frame.width, checkFrame.width, accuracy: 2)
            keepScreenshot(app, name: "banner-\(name)-\(choice)-\(size)")
            // One audit is enough: the banner is the same view either way, and each one is slow.
            if choice == "Server 1" { audit(app, screen: "Result banner, \(size)") }
            app.terminate()
        }
    }

    /// Picks a move in Drive the Agent. The transcript scrolls as it grows, so this waits until
    /// the card is above the Send button and has stopped moving before it taps.
    private func choose(_ move: String, in app: XCUIApplication) {
        let card = app.buttons[move]
        let send = app.buttons["Send"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "\(move) never appeared")
        var last = CGRect.null
        for _ in 0..<20 where card.frame != last || card.frame.maxY > send.frame.minY {
            if card.frame == last { app.swipeUp(velocity: .slow) }
            last = card.frame
            Thread.sleep(forTimeInterval: 0.3)
        }
        card.tap()
        let picked = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: send)
        XCTAssertEqual(XCTWaiter.wait(for: [picked], timeout: 5), .completed, "\(move) was not picked")
    }

    /// Plays Drive the Agent to the end: the last outcome sits above the banner.
    func testDriveOutcomeStaysAboveTheBanner() {
        let app = launch(["-UITestExercise", "drive"], largestText: false)
        let moves = [
            "Great, merge it.", "Run the cart tests and show me the output.",
            "Fix the code, not the tests. Keep going until they pass.",
        ]
        for move in moves {
            choose(move, in: app)
            app.buttons["Send"].tap()
        }
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, name: "banner-drive-default")
        // Spoken as one row: "Good move", then the text.
        let outcome = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label ENDSWITH %@", "16 passed. The coupon applies once.")).firstMatch
        let title = app.staticTexts["Not quite."]
        XCTAssertTrue(outcome.exists && title.exists)
        XCTAssertTrue(app.staticTexts["Move 1: Run the cart tests and show me the output."].exists)
        XCTAssertLessThanOrEqual(outcome.frame.maxY, title.frame.minY)
        app.terminate()
    }

    /// Quitting after an answer asks first, with both choices on screen. Swiping the question away
    /// keeps the lesson, like "Keep going".
    private func runQuitQuestion(largestText: Bool) {
        let app = launch(["-UITestExercise", "find"], largestText: largestText)
        let box = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Database")).firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 10))
        box.tap()
        app.buttons["Check"].tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        app.buttons["Quit lesson"].tap()
        let keepGoing = app.buttons["Keep going"]
        let quit = app.buttons["Quit"]
        XCTAssertTrue(keepGoing.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertTrue(keepGoing.isHittable && quit.isHittable)
        let size = largestText ? "largest" : "default"
        keepScreenshot(app, name: "quit-question-\(size)")
        // At default text the sheet is as tall as its content. iOS draws that at 96% of its size,
        // which the audit reports as clipped text, and this sheet cannot be pulled up.
        if largestText { audit(app, screen: "Quit question, \(size) text") }
        keepGoing.tap()
        XCTAssertTrue(quit.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Continue"].isHittable)

        app.buttons["Quit lesson"].tap()
        XCTAssertTrue(quit.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        let title = app.staticTexts["Quit this lesson?"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        title.press(forDuration: 0.05, thenDragTo: title.withOffset(CGVector(dx: 0, dy: 400)))
        XCTAssertTrue(quit.waitForNonExistence(timeout: 5), "Swiping the question down did not close it")
        XCTAssertTrue(app.buttons["Continue"].isHittable)
        app.terminate()
    }

    /// A worked example says where the learner is, and its button stays put between steps.
    private func runTeachCard(largestText: Bool) {
        let size = largestText ? "largest" : "default"
        let app = launch(["-UITestExercise", "teach"], largestText: largestText)
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 10))
        let frame = next.frame
        keepScreenshot(app, name: "teach-1-\(size)")
        next.tap()
        XCTAssertTrue(app.buttons["Back"].waitForExistence(timeout: 5))
        XCTAssertEqual(next.frame.midY, frame.midY, accuracy: 1)
        audit(app, screen: "Teach card flow, \(size)")
        keepScreenshot(app, name: "teach-2-\(size)")
        next.tap()
        XCTAssertTrue(app.buttons["Got it"].waitForExistence(timeout: 5))
        audit(app, screen: "Teach card table, \(size)")
        keepScreenshot(app, name: "teach-3-\(size)")
        // The audit can't tell that a table shows no rows, so look for the last one.
        let lastCell = app.staticTexts["Highlighted: item: Lamp"]
        for _ in 0..<4 where !lastCell.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(lastCell.isHittable, "The table's last row is not on screen at \(size) text")
        keepScreenshot(app, name: "teach-3-\(size)-end")
        app.terminate()
    }

    /// Every kind of picture a teach card can draw, one per step.
    private func runTeachPictures(largestText: Bool) {
        let size = largestText ? "largest" : "default"
        let app = launch(["-UITestScreen", "teach-pictures"], largestText: largestText)
        for picture in ["diagram", "sequence", "bars", "parts", "lines", "loop", "scene", "scene-waiting", "map"] {
            let next = app.buttons["Next"]
            XCTAssertTrue(next.waitForExistence(timeout: 10))
            next.tap()
            // After the step fades in.
            Thread.sleep(forTimeInterval: 1)
            audit(app, screen: "Teach picture \(picture), \(size)")
            keepScreenshot(app, name: "teach-picture-\(picture)-\(size)")
            if largestText {
                app.swipeUp()
                keepScreenshot(app, name: "teach-picture-\(picture)-largest-scrolled")
                app.swipeUp()
                keepScreenshot(app, name: "teach-picture-\(picture)-largest-end")
            }
        }
        XCTAssertTrue(app.buttons["Got it"].exists)
        app.terminate()
    }

    func testTeachPicturesDefaultTextSize() {
        runTeachPictures(largestText: false)
    }

    func testTeachPicturesLargestTextSize() {
        runTeachPictures(largestText: true)
    }

    /// Code has a largest size, but it must still grow well past the default.
    func testCodeGrowsWithTheTextSize() {
        var heights: [CGFloat] = []
        for largestText in [false, true] {
            let app = launch(["-UITestExercise", "codeReview"], largestText: largestText)
            let line = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Line 1: ")).firstMatch
            XCTAssertTrue(line.waitForExistence(timeout: 10))
            heights.append(line.frame.height)
            app.terminate()
        }
        // Rows are at least 44 pt tall at the default size, which already has room to spare.
        XCTAssertGreaterThan(heights[1], heights[0] * 1.15)
    }

    /// Code rows keep their height when a blank is filled, a verdict is picked, and on Check.
    func testCodeRowsDoNotJump() {
        for (name, choice) in [("tapLine", "Line 2: "), ("codeReview", "Bug"), ("fillCode", "Insert <=")] {
            let app = launch(["-UITestExercise", name], largestText: false)
            let line = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Line 2: ")).firstMatch
            XCTAssertTrue(line.waitForExistence(timeout: 10))
            let height = line.frame.height
            let option = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", choice)).firstMatch
            for _ in 0..<4 where !option.isHittable { app.swipeUp(velocity: .slow) }
            option.tap()
            Thread.sleep(forTimeInterval: 1)
            XCTAssertEqual(line.frame.height, height, accuracy: 0.5, "\(name) moved after a pick")
            if name != "codeReview" {
                app.buttons["Check"].tap()
                XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
                XCTAssertEqual(line.frame.height, height, accuracy: 0.5, "\(name) moved on Check")
            }
            keepScreenshot(app, name: "rows-\(name)")
            app.terminate()
        }
    }

    /// At the largest size the blank starts past the edge of the screen, so the code scrolls to it.
    /// A code line is one element, so the blank's position can only be seen in the screenshots.
    func testFillingABlankInCodeAtTheLargestTextSize() {
        let app = launch(["-UITestExercise", "fillCode"], largestText: true)
        XCTAssertTrue(app.scrollViews.firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, name: "fillCode-largest-empty")
        let chip = app.buttons["Insert <="]
        for _ in 0..<6 where !chip.isHittable { app.swipeUp(velocity: .slow) }
        chip.tap()
        app.buttons["Check"].tap()
        XCTAssertTrue(app.buttons["Continue"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
        keepScreenshot(app, name: "fillCode-largest-graded")
        app.terminate()
    }

    func testTeachCardDefaultTextSize() {
        runTeachCard(largestText: false)
    }

    func testTeachCardLargestTextSize() {
        runTeachCard(largestText: true)
    }

    func testQuitQuestionDefaultTextSize() {
        runQuitQuestion(largestText: false)
    }

    func testQuitQuestionLargestTextSize() {
        runQuitQuestion(largestText: true)
    }

    func testResultBannerDefaultTextSize() {
        runResultBanner(largestText: false)
    }

    func testResultBannerLargestTextSize() {
        runResultBanner(largestText: true)
    }

    /// Opens the lesson, checkpoint and locked boss cards on the path, audits them, and keeps a
    /// screenshot of each.
    private func runPathCards(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"
        let suffix = largestText ? "largest" : "default"
        let app = launch(["-UITestSkipOnboarding"], largestText: largestText)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))

        keepScreenshot(app, name: "path-\(suffix)")
        let guides = app.buttons["Guides for unit 1"]
        XCTAssertTrue(guides.waitForExistence(timeout: 5))
        for _ in 0..<3 where !guides.isHittable { app.swipeDown() }
        scroll(app, until: guides, isAbove: app.tabBars.firstMatch)
        guides.tap()
        XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "path-guides-\(suffix)")
        app.buttons["Close"].tap()
        XCTAssertTrue(tapPathNode(app, label: "current"))
        XCTAssertTrue(app.buttons["Start"].waitForExistence(timeout: 5))
        audit(app, screen: "Lesson card, \(size)")
        keepScreenshot(app, name: "path-lesson-card-\(suffix)")
        app.terminate()

        app.launch()
        XCTAssertTrue(tapPathNode(app, label: "Checkpoint, locked"))
        let start = app.buttons["Start checkpoint"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        keepScreenshot(app, name: "path-checkpoint-card-\(suffix)")
        audit(app, screen: "Checkpoint card, \(size)")
        for _ in 0..<5 where !start.isHittable { app.scrollViews.containing(.button, identifier: "Start checkpoint").firstMatch.swipeUp() }
        keepScreenshot(app, name: "path-checkpoint-card-bottom-\(suffix)")
        start.tap()
        XCTAssertTrue(app.buttons["Quit lesson"].waitForExistence(timeout: 5))
        app.terminate()

        app.launch()
        XCTAssertTrue(tapPathNode(app, label: "Boss level, locked"))
        XCTAssertTrue(app.staticTexts["Pass this unit's checkpoint to unlock."].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "path-boss-note-\(suffix)")
        audit(app, screen: "Boss note, \(size)")
        app.terminate()
    }

    /// Opens the streak and hearts sheets from their pills, audits them, and keeps screenshots.
    private func runStatSheets(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"
        let suffix = largestText ? "largest" : "default"
        let app = launch(["-UITestSkipOnboarding"], largestText: largestText)
        for (pill, name) in [("day streak", "streak"), ("heart", "hearts")] {
            let button = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", pill)).firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 10), "The \(name) pill is not a button")
            button.tap()
            let close = app.buttons["Close"]
            XCTAssertTrue(close.waitForExistence(timeout: 5))
            keepScreenshot(app, name: "\(name)-sheet-\(suffix)")
            if !largestText {
                // iOS draws a half height sheet at 96% of its size, which the audit reports as
                // clipped text. Pull it up to full height, like a learner can, and audit that.
                let top = close.frame.minY
                app.swipeUp()
                keepScreenshot(app, name: "\(name)-sheet-full-\(suffix)")
                XCTAssertLessThan(close.frame.minY, top, "The \(name) sheet did not open to full height")
            }
            audit(app, screen: "\(name) sheet, \(size)")
            for _ in 0..<5 where !close.isHittable { app.swipeUp() }
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        }
        app.terminate()
    }

    /// The path of a learner with a plan: an optional lesson, then "More to learn" with a unit
    /// that opens.
    private func runPlanPath(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"
        let suffix = largestText ? "largest" : "default"
        let app = launch(["-UITestSkipOnboarding", "-UITestPlan"], largestText: largestText)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10))

        XCTAssertTrue(tapPathNode(app, label: "available, optional"))
        XCTAssertTrue(app.staticTexts["Optional. Your plan works without it."].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "path-optional-card-\(suffix)")
        app.terminate()

        app.launch()
        XCTAssertTrue(tapPathNode(app, label: "Show lessons of unit 2"))
        XCTAssertTrue(app.buttons["Hide lessons of unit 2"].waitForExistence(timeout: 5))
        keepScreenshot(app, name: "path-more-\(suffix)")
        app.terminate()

        // Audited on their own, at the top of a screen: the audit changes the text size, and on the
        // path the rows above then push these away, which it reports as text that doesn't grow.
        let rows = launch(["-UITestScreen", "path-more"], largestText: largestText)
        XCTAssertTrue(rows.staticTexts["More to learn"].waitForExistence(timeout: 10))
        keepScreenshot(rows, name: "path-more-rows-\(suffix)")
        audit(rows, screen: "More to learn, \(size)")
        rows.terminate()
    }

    /// The plan editor and the plan chat, with preview data.
    private func runPlanChanges(largestText: Bool) {
        let size = largestText ? "largest text" : "default text"
        let suffix = largestText ? "largest" : "default"
        let editor = launch(["-UITestScreen", "plan-editor"], largestText: largestText)
        XCTAssertTrue(editor.navigationBars["Edit your plan"].waitForExistence(timeout: 10))
        keepScreenshot(editor, name: "plan-editor-\(suffix)")
        audit(editor, screen: "Plan editor, \(size)")
        editor.terminate()

        let chat = launch(["-UITestScreen", "plan-chat"], largestText: largestText)
        XCTAssertTrue(chat.buttons["Apply"].waitForExistence(timeout: 10))
        keepScreenshot(chat, name: "plan-chat-\(suffix)")
        audit(chat, screen: "Plan chat, \(size)")
        chat.terminate()
    }

    /// Scrolls the path until a node whose label contains `label` is clear of the bars, and taps it.
    private func tapPathNode(_ app: XCUIApplication, label: String) -> Bool {
        let node = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
        let screen = app.frame
        // A node behind a bar can count as hittable, but the tap lands on the bar.
        let clear = (screen.height * 0.25)..<app.tabBars.firstMatch.frame.minY
        for _ in 0..<25 {
            // The path is lazy: a node far below the screen doesn't exist yet, so scroll down.
            var step: CGFloat = 0.35
            if node.waitForExistence(timeout: 1) {
                let middle = node.frame.midY
                if node.isHittable, clear.contains(middle) {
                    node.tap()
                    return true
                }
                step = min(max((middle - screen.midY) / screen.height, -0.35), 0.35)
            }
            drag(app, by: step)
        }
        return false
    }

    /// Scrolls the content until the middle of the element, where a tap lands, is above the bar at the
    /// bottom. An element behind a bar can count as hittable, but the tap lands on the bar.
    private func scroll(_ app: XCUIApplication, until element: XCUIElement, isAbove bar: XCUIElement) {
        for _ in 0..<10 where element.frame.midY >= bar.frame.minY { drag(app, by: 0.35) }
        XCTAssertLessThan(element.frame.midY, bar.frame.minY, "\(element.label) does not scroll out from behind the bottom bar")
    }

    /// Scrolls by a part of the screen height, down the content if positive. The drag ends with a
    /// hold, so the content doesn't glide on, and it runs along the edge, beside the buttons.
    private func drag(_ app: XCUIApplication, by step: CGFloat) {
        let edge = { (y: CGFloat) in app.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: y)) }
        edge(0.5 + step / 2).press(forDuration: 0.05, thenDragTo: edge(0.5 - step / 2), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    private func keepScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testStatSheetsDefaultTextSize() {
        runStatSheets(largestText: false)
    }

    func testStatSheetsLargestTextSize() {
        runStatSheets(largestText: true)
    }

    func testPathCardsDefaultTextSize() {
        runPathCards(largestText: false)
    }

    func testPathCardsLargestTextSize() {
        runPathCards(largestText: true)
    }

    func testPlanChangesDefaultTextSize() {
        runPlanChanges(largestText: false)
    }

    func testPlanChangesLargestTextSize() {
        runPlanChanges(largestText: true)
    }

    func testPlanPathDefaultTextSize() {
        runPlanPath(largestText: false)
    }

    func testPlanPathLargestTextSize() {
        runPlanPath(largestText: true)
    }

    func testHandsOnExercisesDefaultTextSize() {
        runHandsOn(largestText: false)
    }

    func testHandsOnExercisesLargestTextSize() {
        runHandsOn(largestText: true)
    }

    func testDefaultTextSize() {
        runFlows(largestText: false)
    }

    func testLargestTextSize() {
        runFlows(largestText: true)
    }
}
