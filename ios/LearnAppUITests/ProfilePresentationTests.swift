import XCTest

/// Sheets and dialogs opened from Profile rows must stay open until the learner closes them
/// (issue #310). A presentation attached to a List `Section` is applied to every row, and it
/// closed itself, so these tests look again a moment after the tap.
@MainActor
final class ProfilePresentationTests: XCTestCase {
    /// Long enough for a presentation that dismisses itself to be gone.
    private static let settleTime: TimeInterval = 2

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    /// Opens Profile. `account` is `-UITestGuest` or `-UITestSignedIn`, which show the Account rows.
    private func openProfile(account: String..., dark: Bool = false, largestText: Bool = false) -> XCUIApplication {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        let app = XCUIApplication()
        app.launchArguments = ["-UITestSkipOnboarding"]
        app.launchArguments += account
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        let tab = app.tabBars.firstMatch.buttons["Profile"]
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        return app
    }

    /// Scrolls until the button is between the navigation bar and the tab bar, then taps it. Drags a
    /// fixed distance and holds, because a swipe keeps rolling and can jump past the row.
    private func tapRow(_ label: String, in app: XCUIApplication) {
        let row = app.buttons[label].firstMatch
        let top = app.navigationBars.firstMatch.frame.maxY
        let bottom = app.tabBars.firstMatch.frame.minY
        for _ in 0..<30 where !(row.exists && row.isHittable && row.frame.minY > top && row.frame.maxY < bottom) {
            let isAbove = row.exists && row.frame.minY <= top
            // The edge of the list, clear of the buttons and switches.
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: isAbove ? 0.4 : 0.7))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: isAbove ? 0.7 : 0.4))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(row.exists, "No \(label) row on Profile")
        row.tap()
    }

    private func assertStays(_ element: XCUIElement, _ what: String, in app: XCUIApplication, screenshot: String) {
        let appeared = element.waitForExistence(timeout: 10)
        Thread.sleep(forTimeInterval: Self.settleTime)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = screenshot
        attachment.lifetime = .keepAlways
        add(attachment)
        if !element.exists { print(app.debugDescription) }
        XCTAssertTrue(appeared, "\(what) never appeared")
        XCTAssertTrue(element.exists, "\(what) closed itself")
    }

    func testSeePlansKeepsThePaywallOpen() {
        let app = openProfile()
        tapRow("See plans", in: app)
        let close = app.buttons["Close"].firstMatch
        assertStays(close, "The paywall", in: app, screenshot: "profile-paywall")
        close.tap()
        XCTAssertTrue(app.buttons["See plans"].waitForExistence(timeout: 5), "Close didn't return to Profile")
    }

    /// Issue #316: a learner who was never asked gets the system prompt from Profile.
    func testRemindersCanAskForNotifications() {
        let app = openProfile()
        let turnOn = app.buttons["Turn on notifications"].firstMatch
        for _ in 0..<10 where !turnOn.isHittable { app.swipeUp(velocity: .slow) }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "profile-notifications-off"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(turnOn.exists)
    }

    /// Issue #317: progress comes first on Profile, and Sparks open the store.
    func testProfileOpensOnProgress() {
        let app = openProfile(account: "-UITestGuest")
        let tabBarTop = app.tabBars.firstMatch.frame.minY
        for stat in ["Current streak", "Longest streak", "Total XP", "Lessons completed"] {
            let tile = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", stat)).firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: 5), "No \(stat) tile")
            XCTAssertLessThan(tile.frame.maxY, tabBarTop, "\(stat) needs scrolling")
        }
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "profile-progress"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertTrue(app.buttons["Save your progress"].exists)
        tapRow("Get more Sparks", in: app)
        assertStays(app.buttons["Close"].firstMatch, "The store", in: app, screenshot: "profile-spark-store")
    }

    func testSignInPromptStaysOpen() {
        let app = openProfile(account: "-UITestGuest")
        tapRow("Sign in with Apple", in: app)
        assertStays(app.buttons["Not now"], "The sign in prompt", in: app, screenshot: "profile-sign-in")
    }

    func testSignInPromptStaysOpenInDarkWithLargestText() {
        let app = openProfile(account: "-UITestGuest", dark: true, largestText: true)
        tapRow("Sign in with Apple", in: app)
        assertStays(app.buttons["Not now"], "The sign in prompt", in: app, screenshot: "profile-sign-in-dark-largest")
    }

    func testSignOutDialogStaysOpen() {
        let app = openProfile(account: "-UITestSignedIn")
        tapRow("Sign out", in: app)
        assertStays(app.staticTexts["Sign out?"], "The sign out dialog", in: app, screenshot: "profile-sign-out")
    }

    /// Issue #312: what the delete screen says about purchases, per plan.
    func testDeleteAccountExplainsPurchases() {
        let billing = "Deleting your account doesn't cancel your subscription. Cancel it first in Manage subscription."
        let lifetime = "Your lifetime purchase stays with your Apple ID. Use Restore purchases on a new account to get it back."
        for (plan, note) in [("-UITestSubscriber", billing), ("-UITestLifetime", lifetime), ("", nil)] as [(String, String?)] {
            let app = openProfile(account: "-UITestSignedIn", plan)
            tapRow("Delete account", in: app)
            XCTAssertTrue(app.buttons["Delete my account"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts[billing].exists, note == billing)
            XCTAssertEqual(app.staticTexts[lifetime].exists, note == lifetime)
            XCTAssertEqual(app.buttons["Manage subscription"].exists, note == billing)
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "delete-account\(plan)"
            attachment.lifetime = .keepAlways
            add(attachment)
            app.terminate()
        }
    }

    func testGuestResetSaysReset() {
        let app = openProfile(account: "-UITestGuest")
        tapRow("Reset progress", in: app)
        // The row on Profile has the same label, so wait for the pushed screen.
        XCTAssertTrue(app.navigationBars["Reset progress"].waitForExistence(timeout: 5))
        let buttons = app.buttons.matching(identifier: "Reset progress").allElementsBoundByIndex
        guard let reset = buttons.first(where: \.isHittable) else {
            print(app.debugDescription)
            return XCTFail("No Reset progress button to tap")
        }
        reset.tap()
        XCTAssertTrue(app.alerts.buttons["Reset"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.buttons["Delete"].exists)
    }

    /// Issue #315: when queued progress can't upload, signing out asks again before losing it.
    func testSignOutWarnsAboutProgressThatCannotUpload() {
        let app = openProfile(account: "-UITestSignedIn", "-UITestUnsynced")
        tapRow("Sign out", in: app)
        XCTAssertTrue(app.staticTexts["Sign out?"].waitForExistence(timeout: 5))
        // The row under the dialog has the same label, but the dialog covers it for taps.
        let buttons = app.buttons.matching(identifier: "Sign out").allElementsBoundByIndex
        guard let confirm = buttons.first(where: \.isHittable) else {
            print(app.debugDescription)
            return XCTFail("The sign out dialog has no button to tap")
        }
        confirm.tap()
        let warning = app.staticTexts["You have progress that hasn't synced yet. Sign out anyway and lose it?"]
        assertStays(warning, "The unsynced warning", in: app, screenshot: "profile-sign-out-unsynced")
        XCTAssertFalse(app.buttons["Start"].exists, "Signed out without a second confirmation")
    }
}
