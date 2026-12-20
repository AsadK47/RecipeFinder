import XCTest

/// Critical-flow launch test: a launch must land straight on Discover (no gate or splash in front of it) — the smallest
/// proof that launch works before other UI tests build on it.
final class RecipeFinderLaunchUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        // A launch failure invalidates everything after it — stop immediately.
        continueAfterFailure = false
    }

    @MainActor
    func testLaunchLandsOnDiscover() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()

        let discoverTab = app.tabBars.buttons["Discover"]
        XCTAssertTrue(discoverTab.waitForExistence(timeout: 10), "Launch should land on the main tabs.")
        XCTAssertTrue(discoverTab.isSelected, "The Discover tab should be selected on launch.")
        XCTAssertEqual(app.tabBars.buttons.count, 5, "Five tabs: Discover, Recipes, Plan, Groceries, Settings.")
        XCTAssertTrue(app.descendants(matching: .any)["discovery.tile"].firstMatch.waitForExistence(timeout: 10),
                      "Discover should show recipes from the first launch.")

        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Launch — Discover"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
