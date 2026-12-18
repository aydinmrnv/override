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

    private func audit(_ app: XCUIApplication, screen: String) {
        var findings: [String] = []
        do {
            try app.performAccessibilityAudit { issue in
                let label = issue.element?.label ?? ""
                let isContrast = issue.auditType == .contrast
                let line = "A11Y-AUDIT [\(screen)]\(isContrast ? " warning" : "") \(issue.auditType): \(issue.compactDescription) | element: \"\(label)\" | \(issue.detailedDescription)"
                print(line)
                let known = Self.knownIssues.contains { !$0.isEmpty && label.contains($0) }
                if !known && !isContrast { findings.append(line) }
                return true
            }
        } catch {
            XCTFail("Audit could not run on \(screen): \(error)")
        }
        XCTAssertTrue(findings.isEmpty, "\(findings.count) accessibility findings on \(screen):\n" + findings.joined(separator: "\n"))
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
        audit(app, screen: "Learn, \(size)")
        tabs.buttons["Daily"].tap()
        audit(app, screen: "Daily, \(size)")
        tabs.buttons["Profile"].tap()
        audit(app, screen: "Profile, \(size)")

        // The first lesson: path node, start card, first step.
        tabs.buttons["Learn"].tap()
        let current = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "current")).firstMatch
        guard current.waitForExistence(timeout: 5) else { return }
        current.tap()
        let start = app.buttons["Start"]
        guard start.waitForExistence(timeout: 5) else { return }
        audit(app, screen: "Lesson start card, \(size)")
        start.tap()
        if app.buttons["Quit lesson"].waitForExistence(timeout: 5) {
            audit(app, screen: "Lesson first step, \(size)")
        }
    }

    func testDefaultTextSize() {
        runFlows(largestText: false)
    }

    func testLargestTextSize() {
        runFlows(largestText: true)
    }
}
