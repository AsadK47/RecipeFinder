import XCTest

/// Core habit-loop UI smoke test — drives the real app to prove the wired screens, not just the
/// engines: cooking a recipe surfaces the rating and the streak on You, and the dead import
/// "example links" are gone. Asserts post-cook *deltas* so it holds regardless of prior library state.
final class RecipeFinderHabitLoopUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing"]
        app.launch()
        _ = app.tabBars.firstMatch.waitForExistence(timeout: 10)
        // The app opens on Discover; these flows start from the Recipes home.
        app.tabBars.buttons["Recipes"].tap()
        return app
    }

    /// Matches an element by accessibility identifier regardless of its element type.
    @MainActor
    private func element(_ app: XCUIApplication, id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Taps once the element exists and settles. On a cold boot the first recipe row can be on-screen but
    /// momentarily report non-hittable (async image/layout settle); wait for hittability, then fall back to a
    /// coordinate tap. Not masking — a wrong tap still fails the later assertions.
    @MainActor
    private func tapWhenReady(_ element: XCUIElement, _ message: String, timeout: TimeInterval = 10) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout), message)
        if !element.isHittable {
            _ = XCTWaiter().wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "isHittable == true"), object: element)], timeout: timeout)
        }
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
    }

    /// Swipes the page up until `element` sits fully inside the visible window (clear of the tab bar).
    @MainActor
    private func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 10) {
        let window = app.windows.firstMatch.frame
        let visible = CGRect(x: 0, y: window.minY + 120, width: window.width, height: window.height - 240)
        // The page's own scroll view — the one holding `element`. `scrollViews.firstMatch` picked a small
        // horizontal strip near the top of the detail page, so swipes never moved the page.
        let scrollView = app.scrollViews.containing(.button, identifier: element.identifier).firstMatch
        for _ in 0..<maxSwipes {
            let frame = element.frame
            if visible.contains(frame) { return }
            // Overshot (element above the visible band) → scroll back down; otherwise keep scrolling up.
            if frame.minY < visible.minY {
                scrollView.swipeDown(velocity: .slow)
            } else {
                scrollView.swipeUp(velocity: .slow)
            }
        }
    }

    @MainActor
    func testCookingShowsRatingAndStreakOnYou() {
        let app = launchApp()

        // Open the first recipe in the library (starter seeds in a clean install, or the user's own recipes).
        tapWhenReady(element(app, id: "recipe.row"), "The Recipes home should list at least one recipe.")

        let markCooked = app.buttons["recipe.markCooked"]
        XCTAssertTrue(markCooked.waitForExistence(timeout: 10), "Recipe detail should show the mark-cooked button.")

        // Cook it — unless an earlier run (state isn't reset) already logged a cook today, which disables the button.
        if markCooked.isEnabled {
            // The button sits ~1,800pt down a ~3,100pt detail page, and XCUITest's automatic
            // scroll-to-visible doesn't work in this SwiftUI ScrollView (hit point {-1,-1}), so scroll it
            // into view ourselves before tapping.
            scrollIntoView(markCooked, in: app)
            XCTAssertTrue(markCooked.isHittable, "Mark as Cooked should be on screen after scrolling.")
            checkpoint(app, "recipe detail before Mark as Cooked")
            markCooked.tap()

            // The Made it sheet presents straight away — close it.
            let done = app.buttons["madeIt.done"]
            let sheetShown = done.waitForExistence(timeout: 4)
            if !sheetShown {
                // CI logs are the only window into a cloud-run failure: dump what is on screen instead.
                print("MADEIT-DEBUG hierarchy after Mark as Cooked:\n\(app.debugDescription)")
            }
            checkpoint(app, "after Mark as Cooked")
            XCTAssertTrue(sheetShown, "Marking as cooked should open the Made it sheet.")
            XCTAssertTrue(done.isHittable, "Done must be on screen without scrolling the Made it sheet.")
            XCTAssertTrue(app.descendants(matching: .any)["madeIt.week"].exists,
                          "Made it should count this cook in the week's cooks.")
            done.tap()
            XCTAssertTrue(done.waitForNonExistence(timeout: 4), "Done should close the Made it sheet.")
        }
        XCTAssertFalse(markCooked.isEnabled, "After a cook today, 'Mark as Cooked' must be disabled (no double count).")

        // Durable post-conditions: the rating control is now shown on the detail…
        XCTAssertTrue(element(app, id: "recipe.rating").waitForExistence(timeout: 5),
                      "Rating should appear after the recipe has been cooked.")

        // …and You's header now shows the weekly streak (a cook this week ⇒ streak ≥ 1).
        // Back to the Recipes home. The first nav-bar button isn't always Back while the detail settles after the
        // Made it sheet (flaked 2/5 runs 2026-11-10), so confirm we're home and retry Back once before asserting.
        let home = element(app, id: "recipe.row")
        checkpoint(app, "rated recipe before Back")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        if !home.waitForExistence(timeout: 5) {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        checkpoint(app, "after Back")
        XCTAssertTrue(home.waitForExistence(timeout: 5), "Back should return to the Recipes home.")
        // The streak's home is You's header, not the Recipes header (design pass: one home per fact).
        XCTAssertFalse(element(app, id: "streak.chip").exists, "No streak chip in the Recipes header.")

        openProfile(app)
        let summary = element(app, id: "profile.stats")
        let summaryShown = summary.waitForExistence(timeout: 10)
        if !summaryShown {
            // CI logs are the only window into a cloud-run failure: dump what is on screen instead.
            print("STREAK-DEBUG hierarchy on You after cooking:\n\(app.debugDescription)")
        }
        XCTAssertTrue(summaryShown, "You's header should count the cook.")
        XCTAssertTrue(summary.label.contains(" in a row"), "A cook this week should show the streak on Profile.")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "You — streak after cooking"
        shot.lifetime = .keepAlways
        add(shot)
    }

    @MainActor
    func testImportScreenHasNoExampleLinks() {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        checkpoint(app, "after Recipes +")
        XCTAssertTrue(app.staticTexts["Add a recipe"].waitForExistence(timeout: 5),
                      "Add a recipe sheet should be visible.")
        XCTAssertFalse(app.staticTexts["Try these examples:"].exists,
                       "The dead example links should no longer ship.")
    }
}
