import XCTest

/// Measures whether text on a scrolling screen really grows with Dynamic Type.
///
/// The accessibility audit steps one screen through every text size. In a List or a lazy stack, rows pushed off
/// the bottom on the way are gone, and the audit can report them as "partially unsupported"
/// although they scale. This opens the screen at fixed sizes instead, scrolls to every row, and
/// compares heights, so a font that is fixed or stops growing is still caught.
@MainActor
struct TextGrowth {
    /// The default size, then the two largest: text capped below the largest size has the same
    /// height at both.
    private static let sizes = [
        "UICTContentSizeCategoryL",
        "UICTContentSizeCategoryAccessibilityXXL",
        "UICTContentSizeCategoryAccessibilityXXXL",
    ]
    private static let maxSwipes = 12

    /// The List on screen, or the scroll view of a screen without one.
    private static func list(in app: XCUIApplication) -> XCUIElement {
        let list = app.collectionViews.firstMatch
        return list.exists ? list : app.scrollViews.firstMatch
    }

    /// Every text and button label in the list on screen.
    static func labels(in app: XCUIApplication) -> Set<String> {
        let list = Self.list(in: app)
        let elements = list.staticTexts.allElementsBoundByIndex + list.buttons.allElementsBoundByIndex
        return Set(elements.map(\.label)).subtracting([""])
    }

    /// Labels that did not grow at every step, or were not found at every size.
    static func labelsThatDoNotGrow(_ labels: Set<String>, open: (_ sizeArguments: [String]) -> XCUIApplication) -> [String] {
        let heights = sizes.map { size in
            let app = open(["-UIPreferredContentSizeCategoryName", size])
            defer { app.terminate() }
            return measure(labels, in: app)
        }
        return labels.sorted().filter { label in
            let steps = heights.compactMap { $0[label] }
            print("A11Y-AUDIT text heights \"\(label)\": \(steps.map { Int($0) })")
            return steps.count < sizes.count || zip(steps, steps.dropFirst()).contains { $0 >= $1 }
        }
    }

    private static func measure(_ labels: Set<String>, in app: XCUIApplication) -> [String: CGFloat] {
        var heights: [String: CGFloat] = [:]
        for _ in 0..<maxSwipes {
            for label in labels where heights[label] == nil {
                let element = list(in: app).descendants(matching: .any)
                    .matching(NSPredicate(format: "label == %@", label)).firstMatch
                if element.exists { heights[label] = element.frame.height }
            }
            if heights.count == labels.count { break }
            app.swipeUp(velocity: .slow)
        }
        return heights
    }
}
