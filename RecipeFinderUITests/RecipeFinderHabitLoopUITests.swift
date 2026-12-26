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
        app.launchArguments += LaunchArgument.list(.uiTesting)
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

    // MARK: - F6: a core task is at most 3 taps from its tab (SHIP_BAR.md)

    /// Taps `element` once it's ready and counts it toward the task's budget. The `taps <= 3` asserts record the
    /// budget; the waits for each next screen are what fail when a step is added.
    @MainActor
    private func countedTap(_ element: XCUIElement, _ message: String, taps: inout Int) {
        tapWhenReady(element, message)
        taps += 1
    }

    /// The first plan or groceries add on a fresh simulator earns a badge whose full-screen cover hides the toast
    /// (`MealPlanningManager`/`ShoppingListManager` → `unlockBadge`); either one is the tap's visible result.
    @MainActor
    private func toastOrBadge(_ app: XCUIApplication, _ toast: NSPredicate) -> XCUIElement {
        let badge = NSPredicate(format: "label ==[c] 'Badge Earned!'")
        return app.descendants(matching: .any)
            .matching(NSCompoundPredicate(orPredicateWithSubpredicates: [toast, badge])).firstMatch
    }

    /// Drags away a badge cover if one shows, so the flow's own toast is reachable again.
    @MainActor
    private func dismissBadgeIfShown(_ app: XCUIApplication) {
        let badge = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Badge Earned!'")).firstMatch
        guard badge.exists else { return }
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        XCTAssertTrue(badge.waitForNonExistence(timeout: 5), "The badge cover should close.")
    }

    /// Taps `element` at its current place, or does nothing when it has already gone: XCUITest's `tap()` looks the
    /// element up again first and fails the test if a timed toast left in between. Cleanup only, never an assertion.
    @MainActor
    private func tapIfStillShown(_ app: XCUIApplication, _ element: XCUIElement) {
        let frame: CGRect
        do { frame = try element.snapshot().frame } catch { return }   // gone: nothing to tap
        guard !frame.isEmpty else { return }
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: frame.midX, dy: frame.midY)).tap()
    }

    /// F6: Recipes → a recipe → Cook opens cooking mode in 2 taps.
    @MainActor
    func testStartCookingTakesAtMostThreeTaps() {
        let app = launchApp()
        var taps = 0
        countedTap(element(app, id: "recipe.row"), "Recipes should list a recipe.", taps: &taps)
        countedTap(app.buttons["Start cooking mode"], "A recipe page should lead with Cook.", taps: &taps)
        XCTAssertTrue(element(app, id: "cooking.progress").waitForExistence(timeout: 5), "Cook should open cooking mode.")
        XCTAssertLessThanOrEqual(taps, 3, "F6: starting to cook took \(taps) taps.")
    }

    /// F6: Recipes → a recipe → Plan → a night plans it (Undo toast) in 3 taps.
    @MainActor
    func testPlanAMealTakesAtMostThreeTaps() {
        let app = launchApp()
        var taps = 0
        countedTap(element(app, id: "recipe.row"), "Recipes should list a recipe.", taps: &taps)
        countedTap(app.buttons["recipe.addToPlan"], "A recipe page should offer Plan.", taps: &taps)
        XCTAssertTrue(app.buttons["planDay.1"].waitForExistence(timeout: 5), "Plan should offer the next 14 days.")
        // "Pick a night for X": a free night on screen (the sheet opens at medium height), so the tap adds rather than
        // replaces another dish; else any on-screen night without X. Either way the tap changes the plan and offers Undo.
        let lead = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Pick a '")).firstMatch.label
        let recipeName = lead.range(of: " for ").map { String(lead[$0.upperBound...]) } ?? lead
        let nights = (1..<14).map { app.buttons["planDay.\($0)"] }.filter { $0.isHittable }
        let night = nights.first { $0.label.hasSuffix(", free") }
            ?? nights.first { !$0.label.contains(recipeName) } ?? app.buttons["planDay.1"]
        let undo = app.buttons["toast.action"]
        taps += 1
        assertVisibleChange(app, "Picking a night plans it",
                            .appears(toastOrBadge(app, NSPredicate(format: "identifier == 'toast.action'")))) { night.tap() }
        XCTAssertLessThanOrEqual(taps, 3, "F6: planning a meal took \(taps) taps.")
        dismissBadgeIfShown(app)
        // Leave the plan as it was for later tests. The Undo toast lasts 6 s (`Toast.swift`), and a badge cover can
        // spend most of that, so the toast may leave between this look and the tap (run 49751103427 shard 4).
        if undo.waitForExistence(timeout: 2) { tapIfStillShown(app, undo) }
    }

    /// F6: Recipes → a recipe → Shop → Add puts its ingredients on Groceries in 3 taps.
    @MainActor
    func testAddToGroceriesTakesAtMostThreeTaps() {
        let app = launchApp()
        var taps = 0
        countedTap(element(app, id: "recipe.row"), "Recipes should list a recipe.", taps: &taps)
        countedTap(app.buttons["recipe.shop"], "A recipe page should offer Shop.", taps: &taps)
        let confirm = app.buttons["shop.confirm"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Shop should confirm the ingredients to add.")
        let added = toastOrBadge(app, NSPredicate(format: "label ENDSWITH 'added to Groceries'"))
        taps += 1
        assertVisibleChange(app, "Adding confirms with a toast", .appears(added)) { confirm.tap() }
        XCTAssertLessThanOrEqual(taps, 3, "F6: adding to groceries took \(taps) taps.")
        dismissBadgeIfShown(app)
    }

    /// F6: Recipes → + → the box → Continue starts reading a typed link in 3 taps. A cook's path is + → Paste → Save
    /// (3, `ImportView`); Paste is a system secure control XCUITest can't drive reliably, and Save needs a real recipe
    /// page, so this pins the typed path to reading. example.com has no recipe, so nothing is saved.
    @MainActor
    func testImportALinkTakesAtMostThreeTaps() {
        let app = launchApp()
        var taps = 0
        countedTap(app.buttons["recipes.add"], "Recipes should offer +.", taps: &taps)
        let box = element(app, id: "add.input")
        countedTap(box, "The Add a recipe sheet should lead with the paste box.", taps: &taps)
        box.typeText("https://example.com/pancakes")
        countedTap(app.buttons["add.continue"], "A link in the box should offer Continue.", taps: &taps)
        let started = NSPredicate { _, _ in
            app.descendants(matching: .any)["add.reading"].exists
                || app.staticTexts["Couldn't read this page"].exists
        }
        XCTAssertEqual(XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: started, object: nil)], timeout: 15),
                       .completed, "Continue should start reading the link.")
        XCTAssertLessThanOrEqual(taps, 3, "F6: importing a link took \(taps) taps.")
    }
}
