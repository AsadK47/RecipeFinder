import XCTest
import UIKit

/// Automated accessibility audits via `performAccessibilityAudit` (iOS 17+, same checks as Accessibility Inspector); a failure is a real regression — fix it, don't suppress it.
final class RecipeFinderAccessibilityAuditTests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    // MARK: - Add a recipe ("+" on Recipes)

    @MainActor
    func testAddRecipeSheetPassesAudit() throws {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        XCTAssertTrue(
            app.staticTexts["Add a recipe"].waitForExistence(timeout: 5),
            "Add a recipe sheet should be visible."
        )

        // Skip contrast: import tiles use frosted `.appCard()` material, which the audit always flags over translucency.
        checkpoint(app, "screen before audit")
        try audit(app, for: .all.subtracting(.contrast))
    }

    // MARK: - Search field name

    /// VoiceOver must hear what the search field is for: the placeholder names the field itself, not an unnamed
    /// "text field".
    @MainActor
    func testSearchFieldIsNamedByItsPlaceholder() throws {
        let app = launchApp()

        app.tabBars.buttons["Groceries"].tap()

        let search = app.textFields["groceries.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Groceries search field should exist.")
        XCTAssertEqual(search.label, "Add or search groceries…", "The search field should be named by its placeholder.")
        // The placeholder Text is `.accessibilityHidden` so VoiceOver reads the name once; XCUITest still lists hidden
        // SwiftUI text (run 45447823413), so that half is checked on device, not here.
    }

    // MARK: - Groceries search results

    @MainActor
    func testGroceriesSearchResultsPassesAudit() throws {
        let app = launchApp()

        app.tabBars.buttons["Groceries"].tap()

        // By identifier: TabView keeps Settings' name fields in the hierarchy, so `firstMatch` hit those instead.
        let search = app.textFields["groceries.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Groceries search field should exist.")
        search.tap()
        search.typeText("Apple")

        XCTAssertTrue(
            app.staticTexts["Suggested Ingredients"].waitForExistence(timeout: 5),
            "Search suggestions should appear."
        )

        // Dismiss the keyboard so contrast measures against card backgrounds, not the keyboard material over them.
        let dismissKb = app.buttons["Dismiss keyboard"]
        if dismissKb.waitForExistence(timeout: 1) {
            dismissKb.tap()
            // Wait out the dismiss animation: in-transition views report non-finite frames the audit flags as "Invalid frame dimension".
            let keyboardGone = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == false"),
                object: dismissKb
            )
            wait(for: [keyboardGone], timeout: 3)
        }
        // The button vanishes before the keyboard finishes sliding out; wait for the keyboard itself to leave.
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists {
            let keyboardHidden = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == false"),
                object: keyboard
            )
            wait(for: [keyboardHidden], timeout: 3)
        }

        // Skip contrast: rows sit on frosted `.appCard()` material, which the audit always flags.
        checkpoint(app, "screen before audit")
        try audit(app, for: .all.subtracting(.contrast))
    }

    // MARK: - Every tab at the largest text size (SHIP_BAR F8)

    /// F8 "broken layout": each tab's first screen at the largest accessibility text size has no clipped text, no
    /// text that ignores Dynamic Type and no tap target the audit finds too small. Contrast is skipped as above
    /// (frosted `.appCard()` material); one test per tab so a red run names the tab.
    @MainActor
    func testDiscoverTabPassesLayoutAuditAtLargestTextSize() throws {
        try auditTabAtLargestTextSize("Discover")
    }

    @MainActor
    func testRecipesTabPassesLayoutAuditAtLargestTextSize() throws {
        let app = try auditTabAtLargestTextSize("Recipes")
        // Proof the size took effect (else all five audits would pass at the default size): Filter and + sit under
        // the search field only at accessibility sizes (RecipeSearchHeader).
        // Any element type: the wrapping field (`axis: .vertical`, AppSearchField) was not a text view to XCUITest at
        // AX XXXL (Build & Test 49813925668, shard 2).
        let search = app.descendants(matching: .any).matching(identifier: "recipes.search").firstMatch
        let filter = app.buttons["recipes.filter"]
        XCTAssertTrue(search.exists && filter.exists, "Recipes search and Filter should be on screen.")
        XCTAssertGreaterThanOrEqual(filter.frame.minY, search.frame.maxY, "At AX XXXL Filter should sit under the search field.")
        // Return in the wrapping field submits and closes the keyboard; it types no newline.
        search.tap()
        search.typeText("rice\n")
        XCTAssertEqual(search.value as? String, "rice", "Return should submit the search, not add a line.")
        XCTAssertTrue(app.keyboards.element.waitForNonExistence(timeout: 3), "Return should close the keyboard.")
    }

    @MainActor
    func testPlanTabPassesLayoutAuditAtLargestTextSize() throws {
        try auditTabAtLargestTextSize("Plan")
    }

    @MainActor
    func testGroceriesTabPassesLayoutAuditAtLargestTextSize() throws {
        try auditTabAtLargestTextSize("Groceries")
    }

    @MainActor
    func testSettingsTabPassesLayoutAuditAtLargestTextSize() throws {
        try auditTabAtLargestTextSize("Settings")
    }

    @MainActor
    @discardableResult
    private func auditTabAtLargestTextSize(_ tab: String) throws -> XCUIApplication {
        let app = launchApp(extraArguments: ["-UIPreferredContentSizeCategoryName",
                                             "UICTContentSizeCategoryAccessibilityXXXL"])
        let tabButton = mainTab(app, tab)
        XCTAssertTrue(tabButton.waitForExistence(timeout: 5), "The \(tab) tab should be in the tab bar.")
        tabButton.tap()
        XCTAssertTrue(tabButton.isSelected || UIDevice.current.userInterfaceIdiom == .pad, "\(tab) should open.")
        // Let the tab's first screen finish loading and animating in: mid-transition frames read as clipped
        // ("Invalid frame dimension", see the groceries audit above).
        Thread.sleep(forTimeInterval: 1.5)
        checkpoint(app, "\(tab) at AX XXXL before audit")
        try audit(app, for: [.hitRegion, .textClipped, .dynamicType])
        return app
    }

    // MARK: - Helpers

    @MainActor
    private func launchApp(extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting) + extraArguments
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 10)
        // State left by earlier suites can unlock a badge on launch; its full-screen reveal covers the tab bar and a
        // tab tap lands on "View all badges" (opening Profile). Swipe it away. Case-insensitive: the title is uppercased.
        let badgeSheet = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Badge Earned!'")).firstMatch
        if badgeSheet.waitForExistence(timeout: 2) {
            // Drag the window, not the label: the reveal can close itself between the wait and the swipe.
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            let dismissed = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == false"),
                object: badgeSheet
            )
            wait(for: [dismissed], timeout: 8)
        }
        // The app opens on Discover; these flows start from the Recipes home.
        app.tabBars.buttons["Recipes"].tap()
        return app
    }

    /// Issues found by the running audit; reported together once it ends.
    private var auditIssues: [String] = []

    /// Runs the audit and fails once with every issue's label and frame — suppress nothing without a documented reason.
    /// Failing inside the handler stopped at the first issue (`continueAfterFailure = false`), so each CI run showed one
    /// defect (F8 took three dispatches for the search placeholder alone).
    @MainActor
    private func audit(_ app: XCUIApplication, for types: XCUIAccessibilityAuditType) throws {
        auditIssues = []
        try app.performAccessibilityAudit(for: types, auditHandler)
        // In the log, not only the xcresult: a shard cut at the 30-min cap uploads none (F8 dispatch 49763170052).
        XCTAssertTrue(auditIssues.isEmpty, "Accessibility audit, \(auditIssues.count) issue(s):\n" + auditIssues.joined(separator: "\n"))
    }

    /// Attaches a detail string per issue and records it for `audit(_:for:)`'s single failure.
    private var auditHandler: (XCUIAccessibilityAuditIssue) throws -> Bool {
        { [self] issue in
            let elem = issue.element
            // XCUIElement properties are @MainActor-isolated; UI tests run on the main thread.
            let (label, frame, elemType) = MainActor.assumeIsolated {
                (elem?.label ?? "nil", elem?.frame ?? .zero, elem?.elementType.rawValue ?? 0)
            }
            let detail = """
            Type:    \(issue.auditType)
            Issue:   \(issue.compactDescription)
            Detail:  \(issue.detailedDescription)
            Label:   \(label)
            Frame:   \(frame)
            ElemType:\(elemType)
            """
            let attachment = XCTAttachment(string: detail)
            attachment.name = "A11y issue — \(issue.compactDescription)"
            attachment.lifetime = .keepAlways
            add(attachment)
            // Type and detail in the log too: label + frame alone could not tell the search field from its placeholder (F8).
            auditIssues.append("\(issue.compactDescription) — \(label) at \(frame), elementType \(elemType): \(issue.detailedDescription)")
            return true
        }
    }
}
