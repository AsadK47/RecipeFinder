import XCTest

/// Captures marketing screenshots of the key screens with the bundled sample recipes.
/// Run by the "Screenshots" GitHub workflow, which sets `SCREENSHOT_DIR` (via `TEST_RUNNER_SCREENSHOT_DIR`)
/// so each shot is also written to disk as `<name>.png`. Every shot is attached to the test result too.
/// Not a correctness test: a screen that can't be reached is skipped, not failed.
final class RecipeFinderScreenshotTests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = true
    }

    /// Vision reset (2026-11-29): a first launch opens on Discover, and the bundled recipes fill its feed on day one.
    /// Named to sort first in this class, so on the Screenshots workflow's fresh simulator nothing is cooked yet.
    @MainActor
    func testCaptureAFirstLaunchDiscover() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        XCTAssertTrue(app.tabBars.buttons["Discover"].isSelected, "The app should open on Discover.")
        let tile = app.descendants(matching: .any).matching(identifier: "discovery.tile").firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "Discover should show recipes on day one.")
        settle()
        snap(app, "20-discover-first-launch")
    }

    @MainActor
    func testCaptureScreenshots() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        let tabs = app.tabBars.firstMatch
        XCTAssertTrue(tabs.waitForExistence(timeout: 15), "App should reach the main tabs.")
        XCTAssertTrue(app.tabBars.buttons["Discover"].isSelected, "The app should open on Discover.")
        settle()

        // 1. Recipe library
        tab(app, "Recipes", shot: "01-recipes")
        // Design pass: the title matches the tab, and the streak lives on You, not here.
        XCTAssertFalse(app.staticTexts["RecipeFinder"].exists, "Recipes is titled after its tab.")
        XCTAssertFalse(app.descendants(matching: .any)["streak.chip"].exists, "No streak chip in the Recipes header.")

        // 2. A recipe
        let row = app.descendants(matching: .any).matching(identifier: "recipe.row").firstMatch
        if row.waitForExistence(timeout: 10) {
            row.tap()
            settle()
            snap(app, "02-recipe")

            // Fill the shopping list from this recipe so the Groceries shot isn't empty.
            let addAll = app.buttons["Add all ingredients to groceries"].firstMatch
            if addAll.waitForExistence(timeout: 5) {
                addAll.tap()
                settle()
                snap(app, "07-add-to-groceries")
                // The sheet pre-ticks every ingredient; confirm adds them all.
                let confirm = app.buttons["shop.confirm"]
                if confirm.waitForExistence(timeout: 5) {
                    confirm.tap()
                    settle()
                    // Filling the list can earn a badge; a tap on its reveal can land on "View all badges" (→ Settings tab; the next
                    // `tab` call switches back).
                    dismissBadgeSheet(app)
                }
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            settle()
        }

        // 3–5. Other tabs and the "+" sheet
        tab(app, "Groceries", shot: "03-groceries")
        let atHome = app.buttons["At home"]
        if atHome.waitForExistence(timeout: 5) {
            atHome.tap()
            settle()
            snap(app, "46-groceries-at-home")
            app.buttons["To buy"].tap()
            settle()
        }
        tab(app, "Plan", shot: "04-meal-plan")
        tab(app, "Discover", shot: "16-discover")
        openSettingsTab(app)
        settle()
        snap(app, "17-settings")
        app.buttons["settings.profile"].tap()
        XCTAssertTrue(app.buttons["me.profile"].waitForExistence(timeout: 5), "Profile should open from Settings.")
        settle()
        snap(app, "17-profile")
        tab(app, "Recipes", shot: nil)
        let add = app.buttons["recipes.add"]
        if add.waitForExistence(timeout: 5) {
            add.tap()
            settle()
            snap(app, "05-import")
            app.buttons["import.close"].tap()
            settle()
        }

        // 6. Cooking mode — last, so there's no need to find its close button.
        tab(app, "Recipes", shot: nil)
        if row.waitForExistence(timeout: 5) {
            row.tap()
            settle()
            let cook = app.buttons["Start cooking mode"]
            if cook.waitForExistence(timeout: 5) {
                cook.tap()
                settle(2)
                snap(app, "06-cooking-mode")
            }
        }
    }

    /// Cooking flow: tapping ingredient rows ticks them in place, they move into "Got it" once tapping pauses, and
    /// ticking them all offers cooking mode. Asserts the flow (it's the cook's first step), then captures both states.
    @MainActor
    func testCaptureRecipeTicks() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        tab(app, "Recipes", shot: nil)
        // Not the soup other tests seed and leave on the simulator: it has one step, with no timer.
        let recipe = app.buttons.matching(
            NSPredicate(format: "identifier == 'recipe.row' AND NOT (label CONTAINS '1-Pot Tomato Soup')")
        ).firstMatch
        guard recipe.waitForExistence(timeout: 10) else {
            XCTFail("The Recipes home should list a recipe to tick ingredients on.")
            return
        }
        recipe.tap()
        settle()

        let rows = app.buttons.matching(identifier: "recipe.ingredient.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "The recipe should list its ingredients.")
        // The page doesn't auto-scroll for taps. The header is short enough that the list starts on screen; a full
        // swipe would push the all-set prompt (it takes the top rows' place) up under the nav bar.
        if !rows.firstMatch.isHittable {
            app.swipeUp(velocity: .slow)
            settle(1)
        }
        let total = rows.count
        XCTAssertGreaterThan(total, 1, "Need two or more ingredients to show both groups.")
        // The first row still to get, by its VoiceOver value — rows stay put until tapping pauses, then move.
        let nextToGet = app.buttons.matching(
            NSPredicate(format: "identifier == 'recipe.ingredient.row' AND value == 'Not yet'")
        ).firstMatch

        // Matched by label so the check holds whether or not the row has moved yet.
        let firstLabel = rows.element(boundBy: 0).label
        rows.element(boundBy: 0).tap()
        let tapped = app.buttons.matching(
            NSPredicate(format: "identifier == 'recipe.ingredient.row' AND label == %@", firstLabel)
        ).firstMatch
        XCTAssertEqual(tapped.value as? String, "Got it", "A tap should tick that row.")
        let gotIt = app.descendants(matching: .any).matching(identifier: "recipe.ingredients.gotIt").firstMatch
        XCTAssertTrue(gotIt.waitForExistence(timeout: 4), "Once tapping pauses, the ticked row should move into Got it.")
        nextToGet.tap()
        settle(2)
        snap(app, "38-recipe-got-it")

        // Pause between taps so each tick settles and the next row to get is back at the top, on screen.
        for _ in 0..<total where nextToGet.exists {
            nextToGet.tap()
            settle(1.5)
        }
        let startCooking = app.buttons["recipe.ingredients.startCooking"]
        XCTAssertTrue(startCooking.waitForExistence(timeout: 4), "All ticked should offer to start cooking.")
        settle(1)
        snap(app, "39-recipe-all-set")
        XCTAssertTrue(startCooking.isHittable, "Start cooking should appear on screen, where the last rows were.")
        startCooking.tap()
        XCTAssertTrue(app.buttons["cooking.done"].waitForExistence(timeout: 5), "Start cooking should open cooking mode.")

        // Cooking flow slice 2: step through until a step names an ingredient; it lists that ingredient with its amount.
        let next = app.buttons["cooking.next"]
        let stepIngredients = app.descendants(matching: .any).matching(identifier: "cooking.stepIngredients").firstMatch
        for _ in 0..<8 where !stepIngredients.exists && next.exists {
            checkpoint(app, "cooking-next")
            next.tap()
            settle(1)
        }
        XCTAssertTrue(stepIngredients.waitForExistence(timeout: 3), "A step that names an ingredient should list it.")
        snap(app, "50-cooking-step-ingredients")

        // Cooking flow slice 3: leaving mid-recipe and starting again picks up at the same step.
        // Done on the last step finishes the cook (and forgets the place), so step back off it first.
        if next.label.hasPrefix("Finish") {
            app.buttons["cooking.back"].tap()
            settle(1)
        }
        // The progress bar is the one place that shows the position (no "Step N of M" header); VoiceOver reads it.
        let position = app.descendants(matching: .any).matching(identifier: "cooking.progress").firstMatch
        XCTAssertTrue(position.waitForExistence(timeout: 3), "A step should show its position.")
        let leftAt = position.value as? String ?? ""
        XCTAssertTrue(leftAt.hasPrefix("Step") || leftAt.hasPrefix("Pre-prep"),
                      "The progress bar should say which step the cook is on, not '\(leftAt)'.")
        checkpoint(app, "cooking-leave")
        app.buttons["cooking.done"].tap()
        XCTAssertTrue(startCooking.waitForExistence(timeout: 5), "Leaving cooking mode should return to the recipe.")
        settle(1)
        startCooking.tap()
        XCTAssertTrue(app.buttons["cooking.done"].waitForExistence(timeout: 5), "Start cooking should reopen cooking mode.")
        XCTAssertTrue(position.waitForExistence(timeout: 3), "Reopening should resume on a step, not the ingredient list.")
        XCTAssertNotEqual(position.value as? String, "Ingredients", "Reopening should resume on a step.")
        XCTAssertEqual(position.value as? String, leftAt, "Reopening should resume at the step the cook left.")

        // Cooking flow slice 3b: a step's named timer stays in sight on the next step.
        let startTimer = app.buttons["cooking.startTimer"]
        let back = app.buttons["cooking.back"]
        for _ in 0..<12 where !startTimer.exists && !next.label.hasPrefix("Finish") {
            next.tap()
            settle(1)
        }
        for _ in 0..<12 where !startTimer.exists && back.exists {
            back.tap()
            settle(1)
        }
        XCTAssertTrue(startTimer.waitForExistence(timeout: 3), "A step with a time in it should offer a timer.")
        checkpoint(app, "cooking-start-timer")
        startTimer.tap()
        // Starting a timer asks for notification permission once.
        let allowPrompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        if allowPrompt.waitForExistence(timeout: 6) { allowPrompt.tap() }
        let timerPill = app.descendants(matching: .any).matching(identifier: "cooking.timer").firstMatch
        XCTAssertTrue(timerPill.waitForExistence(timeout: 3), "A started timer should show as a pill.")
        XCTAssertTrue(startTimer.waitForNonExistence(timeout: 3),
                      "While the step's timer is on, the pill is the one place that shows it.")
        settle(1)
        snap(app, "51-cooking-timers")
        let move = next.label.hasPrefix("Finish") ? back : next
        checkpoint(app, "cooking-timer-next-step")
        move.tap()
        settle(1)
        XCTAssertTrue(timerPill.waitForExistence(timeout: 3), "The timer should stay visible on another step.")
    }

    /// "Re-import from original" lives in the detail ⋯ menu and only shows for recipes that kept their import text,
    /// so this run seeds one (`-seed-reimport-recipe`, sorts first) and captures the open menu.
    @MainActor
    func testCaptureReimportMenu() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedReimportRecipe)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        settle()

        // By name: other screenshot tests seed recipes that also sort near the top and persist on the simulator.
        let row = app.staticTexts["1-Pot Tomato Soup"].firstMatch
        guard row.waitForExistence(timeout: 10) else { return }
        row.tap()
        settle()
        let more = app.buttons["More actions"].firstMatch
        guard more.waitForExistence(timeout: 5) else { return }
        more.tap()
        settle(1)
        XCTAssertTrue(app.buttons["recipe.reimport"].waitForExistence(timeout: 5),
                      "A recipe with its original text should offer Re-import from original.")
        snap(app, "08-reimport-menu")
    }

    /// Deleting a recipe (SHIP_BAR F3, F8). Uses the seeded soup, which every launch with the switch puts back. From the
    /// recipe's ⋯: the sheet's three controls are 44 pt to hit, and Remove recipe closes the sheet, then the recipe, and
    /// the list has lost it.
    @MainActor
    func testCaptureDeleteRecipe() {
        let app = launchForDelete()
        let name = app.staticTexts["1-Pot Tomato Soup"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10), "The seeded recipe should be listed.")
        name.tap()
        let more = app.buttons["More actions"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5), "The recipe should show its ⋯ menu.")
        more.tap()
        let delete = app.buttons["Delete recipe"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "The ⋯ menu should offer Delete recipe.")
        delete.tap()
        let remove = app.buttons["Remove recipe"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "Deleting should ask first.")
        settle()
        snap(app, "64-delete-recipe")
        assertDeleteControlsReachable(app)

        checkpoint(app, "before Remove recipe")
        assertVisibleChange(app, "Remove recipe closes the sheet", .disappears(remove)) { remove.tap() }
        XCTAssertTrue(more.waitForNonExistence(timeout: 3), "The deleted recipe's page should close.")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "recipe.row").firstMatch.waitForExistence(timeout: 5),
                      "Deleting should lead back to the list.")
        XCTAssertTrue(name.waitForNonExistence(timeout: 3), "The deleted recipe should be gone from the list.")
    }

    /// F8 from the list's long-press. At the largest size below the accessibility ones the sheet grows, so everything
    /// shows without a scroll. At the largest of all both answers do, the checkbox is a scroll away, and Keep it keeps
    /// the recipe.
    @MainActor
    func testCaptureDeleteRecipeAtLargeTextSizes() {
        let large = launchForDelete(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        openDeleteFromList(large)
        snap(large, "67-delete-recipe-xxxl")
        assertDeleteControlsReachable(large)
        large.terminate()

        let app = launchForDelete(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        openDeleteFromList(app)
        snap(app, "65-delete-recipe-ax")
        assertDeleteControlsReachable(app, scrollsToCheckbox: true)
        snap(app, "66-delete-recipe-ax-scrolled")

        let keep = app.buttons["Keep it"]
        checkpoint(app, "before Keep it")
        assertVisibleChange(app, "Keep it closes the sheet", .disappears(keep)) { keep.tap() }
        XCTAssertTrue(app.staticTexts["1-Pot Tomato Soup"].firstMatch.waitForExistence(timeout: 5), "Keep it should keep the recipe.")
    }

    @MainActor
    private func launchForDelete(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .seedReimportRecipe) + extraArguments
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        mainTab(app, "Recipes").tap()
        settle()
        return app
    }

    /// The seeded soup's long-press menu, then Delete recipe, up to the settled question.
    @MainActor
    private func openDeleteFromList(_ app: XCUIApplication) {
        let name = app.staticTexts["1-Pot Tomato Soup"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 10), "The seeded recipe should be listed.")
        name.press(forDuration: 1.2)
        let delete = app.buttons["Delete recipe"].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "A long-press should offer Delete recipe.")
        delete.tap()
        XCTAssertTrue(app.buttons["Keep it"].waitForExistence(timeout: 5), "Deleting should ask first.")
        settle()
    }

    /// Remove recipe and Keep it lie wholly on screen, apart from each other, 44 pt tall; so does "Don't ask me again",
    /// after a scroll if `scrollsToCheckbox`, else with the message's full room below it.
    @MainActor
    private func assertDeleteControlsReachable(_ app: XCUIApplication, scrollsToCheckbox: Bool = false) {
        let screen = app.windows.firstMatch.frame
        let remove = app.buttons["Remove recipe"], keep = app.buttons["Keep it"]
        for button in [remove, keep] {
            XCTAssertTrue(screen.contains(button.frame), "\(button.label) should be wholly on screen, was \(button.frame) in \(screen).")
            XCTAssertTrue(button.isHittable, "\(button.label) should be hittable.")
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, "\(button.label) should be 44 pt tall to hit.")
        }
        XCTAssertFalse(remove.frame.intersects(keep.frame), "The two answers shouldn't overlap.")
        let checkbox = app.buttons["Don't ask me again"]
        if scrollsToCheckbox {
            // Drag from the message, above the buttons: a drag from the middle could start on Remove recipe.
            let window = app.windows.firstMatch
            for _ in 0..<6 where !(checkbox.exists && checkbox.isHittable && checkbox.frame.maxY <= remove.frame.minY) {
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
                    .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)),
                           withVelocity: .slow, thenHoldForDuration: 0.1)
            }
        }
        XCTAssertTrue(checkbox.exists && checkbox.isHittable, "Don't ask me again should be reachable.")
        XCTAssertGreaterThanOrEqual(checkbox.frame.height, 44, "Don't ask me again should be 44 pt tall to hit, was \(checkbox.frame.height).")
        XCTAssertLessThanOrEqual(checkbox.frame.maxY, remove.frame.minY, "Don't ask me again shouldn't sit under Remove recipe.")
        if !scrollsToCheckbox {
            // The message's bottom padding (16) and the answers' top one (12), less the 4% iOS shrinks a part-height sheet.
            // A sheet too short for its message cuts into it, one too tall leaves a hole.
            let gap = remove.frame.minY - checkbox.frame.maxY
            XCTAssertTrue((24...32).contains(gap), "The sheet should be as tall as its message (24 to 32 pt), was \(gap) pt from the checkbox to Remove recipe.")
        }
    }

    /// Import 2/5: the review screen's "We couldn't read this one well" banner and section highlights, opened on a
    /// deliberately poor import via the DEBUG `-show-low-confidence-import` flag (the paste path may use on-device AI).
    @MainActor
    func testCaptureLowConfidenceImport() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .showLowConfidenceImport)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        let add = app.buttons["recipes.add"]
        guard add.waitForExistence(timeout: 5) else { return }
        add.tap()
        settle(2)
        XCTAssertTrue(app.descendants(matching: .any)["import.lowConfidenceBanner"].waitForExistence(timeout: 5),
                      "A poor import should open the review with the low-confidence banner.")
        snap(app, "09-low-confidence-import")
    }

    /// Import 3/5: no dead ends. Forced failures (`-force-import-failure`) show "Start from this text" on a paste that
    /// found no recipe (which opens the editor with the text kept) and "Paste the recipe text instead" on a failed link.
    @MainActor
    func testCaptureImportFailureFallbacks() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .forceImportFailure)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        app.buttons["recipes.add"].tap()
        settle()

        // Add flow 2/3: the sheet leads with one box for a link or recipe text.
        snap(app, "23-add-sheet")

        // Paste: no recipe found → keep the text.
        let editor = addInput(in: app)
        XCTAssertTrue(editor.waitForExistence(timeout: 5), "The + sheet should lead with the paste box.")
        editor.tap()
        editor.typeText("Nan's lemon cake\nzest two lemons, bake till golden")
        app.buttons["add.continue"].tap()
        let startFromText = app.buttons["import.startFromText"]
        XCTAssertTrue(startFromText.waitForExistence(timeout: 10), "A paste with no recipe should offer Start from this text.")
        snap(app, "10-import-no-recipe")
        startFromText.tap()
        XCTAssertTrue(app.buttons["draft.name"].waitForExistence(timeout: 5),
                      "Start from this text should open the recipe screen.")
        snap(app, "11-start-from-text")
        app.terminate()

        // Link: page can't be read → paste instead.
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        app.buttons["recipes.add"].tap()
        settle()
        // Link: detected in the same box and fetched straight away (no second URL field).
        let field = addInput(in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "The + sheet should lead with the paste box.")
        field.tap()
        field.typeText("https://example.com/not-a-recipe")
        app.buttons["add.continue"].tap()
        XCTAssertTrue(app.buttons["import.pasteInstead"].waitForExistence(timeout: 10),
                      "A failed link should offer Paste the recipe text instead.")
        snap(app, "12-link-failed")
    }

    /// The "+" sheet's paste box: a multi-line SwiftUI TextField surfaces as a text view or a text field by OS version.
    @MainActor
    private func addInput(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: "add.input").firstMatch
    }

    /// Add flow 1/3: a blank new recipe shown as it will look once saved; tapping the name opens just that editor.
    @MainActor
    func testCaptureNewRecipeDraft() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        app.buttons["recipes.add"].tap()
        settle()
        app.buttons["import.wizard"].tap()
        let name = app.buttons["draft.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "Create manually should open the new-recipe screen.")
        settle()   // the sheet slides up; measure it at rest
        XCTAssertTrue(app.buttons["draft.save"].isHittable, "Save should be pinned on the new-recipe screen.")
        assertContentEndsAbove(app.buttons["draft.save"], around: name, in: app)
        snap(app, "21-new-recipe")
        name.tap()
        XCTAssertTrue(app.textFields["wizard.recipeName"].waitForExistence(timeout: 5),
                      "Tapping the name should open the name & photo editor.")
        snap(app, "22-new-recipe-edit-name")
    }

    /// Import 5/5: the in-app recipe search (empty state; results need the network, so they aren't captured here).
    @MainActor
    func testCaptureWebSearch() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        app.tabBars.buttons["Recipes"].tap()
        app.buttons["recipes.add"].tap()
        settle()
        app.buttons["import.web"].tap()
        XCTAssertTrue(app.textFields["webSearch.query"].waitForExistence(timeout: 5),
                      "Search the web should open with a search field.")
        snap(app, "13-web-search")
    }

    /// Estimate missing amounts: the review sheet on a seeded recipe with gaps (`-seed-missing-amounts-recipe`, sorts
    /// first), filled by the DEBUG fake estimator (`-fake-amount-estimates`) since simulators lack Apple Intelligence.
    @MainActor
    func testCaptureEstimateAmounts() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedMissingAmountsRecipe, .fakeAmountEstimates)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        app.tabBars.buttons["Recipes"].tap()
        settle()
        let row = app.staticTexts["1-Bowl Banana Bread"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "The seeded recipe should be listed.")
        row.tap()
        settle()
        let estimate = app.buttons["recipe.estimateAmounts"]
        for _ in 0..<6 where !estimate.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(estimate.waitForExistence(timeout: 5), "A recipe missing most amounts should offer Estimate amounts.")
        estimate.tap()
        XCTAssertTrue(app.buttons["estimate.save"].waitForExistence(timeout: 10), "The review sheet should open.")
        settle()
        snap(app, "14-estimate-amounts")
    }

    /// Import from other apps: the summary after importing an export, shown via the DEBUG
    /// `-show-other-app-import-summary` flag because UI tests can't drive the system file picker.
    @MainActor
    func testCaptureOtherAppImportSummary() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .showOtherAppImportSummary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        openSettings(app)
        settle()
        let importRow = app.staticTexts["Import from another app"].firstMatch
        for _ in 0..<4 where !importRow.isHittable { app.swipeUp() }
        importRow.tap()
        checkpoint(app, "after Import from another app")
        XCTAssertTrue(app.alerts["Import finished"].waitForExistence(timeout: 10),
                      "The import summary should appear on Import from another app.")
        snap(app, "15-other-app-import")

        // Data safety 2/4: iCloud & data › iCloud sync opens on the switch (off on a fresh install). Matched by
        // label: a Toggle folds its text into the switch, and the root row folds its value ("Off") into its label.
        app.alerts["Import finished"].buttons["OK"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        let syncRow = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH[c] %@", "iCloud sync")).firstMatch
        XCTAssertTrue(syncRow.waitForExistence(timeout: 10), "The Settings root should list iCloud sync.")
        for _ in 0..<4 where !syncRow.isHittable { app.swipeUp() }
        syncRow.tap()
        checkpoint(app, "after iCloud sync")
        let sync = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Sync with iCloud")).firstMatch
        XCTAssertTrue(sync.waitForExistence(timeout: 10), "iCloud sync should show the Sync with iCloud switch.")
        settle()
        snap(app, "37-data-management-sync")
    }

    /// Plan slice 5: Settings › Notifications shows the opt-in "Sunday planning" switch (off on a fresh install).
    @MainActor
    func testCaptureNotificationSettings() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        openSettings(app)
        settle()
        checkpoint(app, "before Notifications")
        app.staticTexts["Notifications"].firstMatch.tap()
        // Matched by label: a Toggle folds its text into the switch.
        let sunday = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] %@", "Sunday planning")).firstMatch
        for _ in 0..<3 where !sunday.exists { app.swipeUp() }
        XCTAssertTrue(sunday.waitForExistence(timeout: 10), "Notifications should offer the Sunday planning switch.")
        settle()
        snap(app, "55-notifications-sunday-planning")

        // Inbox 🐞: with notifications denied, turning Sunday planning on switches it back off and says why, so the
        // switch never promises a nudge iOS won't show. Needs a fresh install (CI reinstalls): this test and the
        // others that meet the prompt answer "Don't Allow"; a simulator where Allow was tapped keeps the switch on.
        let toggle = app.switches["settings.sundayPlanNudge"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 5), "The Sunday planning row should be a switch.")
        checkpoint(app, "before turning Sunday planning on")
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        let dontAllow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        if dontAllow.waitForExistence(timeout: 6) { dontAllow.tap() }
        let off = expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: toggle)
        wait(for: [off], timeout: 8)
        let note = app.descendants(matching: .any)["settings.sundayPlanNudge.denied"]
        XCTAssertTrue(note.waitForExistence(timeout: 5), "A denied nudge should say notifications are off.")
        // Inbox 🐞 (shots 55/57): once iOS has said no, Timer Alerts and Groceries Reminders show off too.
        for id in ["settings.timerAlerts", "settings.groceriesReminders"] {
            let other = app.switches[id]
            XCTAssertTrue(other.waitForExistence(timeout: 5), "\(id) should be a switch.")
            // The permission refresh lands a moment after the Sunday switch flips back, so wait for it.
            let shownOff = expectation(for: NSPredicate(format: "value == '0'"), evaluatedWith: other)
            wait(for: [shownOff], timeout: 8)
        }
        settle()
        snap(app, "57-notifications-sunday-denied")
    }

    /// Theme palette: every theme's picker, and Discover in a few of them, in Light and Dark (DEBUG `-ui-light` /
    /// `-ui-dark`). `-ui-testing` resets the theme to Teal and the appearance to System on each launch, so later tests
    /// keep the defaults. A Discover shot leaves the Settings tab and comes back (popping Appearance) — kept to
    /// the default theme: all eight (run 46256244367), then three (46262516070), pushed the Screenshots job past its
    /// 36-minute cap.
    @MainActor
    func testCaptureThemes() {
        let themes = ["Tomato", "Saffron", "Honey", "Herb", "Teal", "Blueberry", "Plum", "Raspberry"]
        let discoverThemes: Set<String> = ["Teal"]
        for (mode, appearance) in [("light", LaunchArgument.light), ("dark", LaunchArgument.dark)] {
            let app = XCUIApplication()
            app.launchArguments += LaunchArgument.list(.uiTesting, appearance)
            app.launch()
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
            var pickerOpen = false
            for theme in themes {
                if !pickerOpen {
                    openSettings(app)
                    app.staticTexts["Appearance & theme"].firstMatch.tap()
                    XCTAssertTrue(app.buttons["theme.Teal"].waitForExistence(timeout: 5), "Appearance should show the picker.")
                    settle(0.8)
                    pickerOpen = true
                }
                let swatch = app.buttons["theme.\(theme)"]
                XCTAssertTrue(swatch.waitForExistence(timeout: 5), "The picker should offer \(theme).")
                for _ in 0..<3 where !swatch.isHittable { app.swipeUp() }
                checkpoint(app, "before picking \(theme) (\(mode))")
                swatch.tap()
                let selected = expectation(for: NSPredicate(format: "isSelected == true"), evaluatedWith: swatch)
                wait(for: [selected], timeout: 5)
                settle(0.8)
                snap(app, "61-theme-\(theme.lowercased())-\(mode)")
                if discoverThemes.contains(theme) {
                    pickerOpen = false
                    app.tabBars.buttons["Discover"].tap()
                    settle(0.8)
                    snap(app, "62-discover-\(theme.lowercased())-\(mode)")
                }
            }
            app.terminate()
        }

        // Theme slice 2: at the largest accessibility text size the picker goes to one column and VoiceOver reads
        // each swatch by its name (no "Checkmark"), with the chosen one marked selected.
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
            + ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        openSettings(app)
        // Lesson 23: hittable is true at the first peeking pixel, so scroll until the row clears the tab bar.
        let tabTop = app.tabBars.firstMatch.frame.minY
        func clearOfTabBar(_ element: XCUIElement) -> Bool {
            element.exists && element.isHittable && element.frame.maxY < tabTop
        }
        let appearance = app.staticTexts["Appearance & theme"].firstMatch
        for _ in 0..<8 where !clearOfTabBar(appearance) { app.swipeUp() }
        checkpoint(app, "before Appearance & theme (AX size)")
        appearance.tap()
        XCTAssertTrue(app.staticTexts["Colour theme"].waitForExistence(timeout: 5), "Appearance should open at AX sizes.")
        // The swatches sit in a LazyVGrid: rows below the fold aren't built until scrolled to.
        for theme in themes {
            let swatch = app.buttons["theme.\(theme)"]
            for _ in 0..<8 where !clearOfTabBar(swatch) { app.swipeUp() }
            XCTAssertTrue(swatch.exists, "The picker should offer \(theme) at AX sizes.")
            XCTAssertEqual(swatch.label, theme, "VoiceOver should read the swatch's name.")
            if theme == "Teal" {
                XCTAssertTrue(swatch.isSelected, "The default theme should read as selected.")
                settle(0.8)
                snap(app, "63-theme-picker-ax")
            }
        }
        app.terminate()
    }

    /// Discover's one slim line when tonight's dinner is planned (DEBUG `-seed-tonight-plan`), and Cook going
    /// straight into cooking mode. Sorts after `testCaptureScreenshots`, so `16-discover` stays the unplanned day.
    @MainActor
    func testCaptureDiscoverTonight() throws {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedTonightPlan)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        // Planning a meal can unlock a badge whose sheet would cover the shot.
        dismissBadgeSheet(app)
        let line = app.descendants(matching: .any).matching(identifier: "discover.tonight").firstMatch
        // A reused simulator may have cooked tonight's seeded dinner already, which rightly hides the line.
        try XCTSkipUnless(line.waitForExistence(timeout: 10), "Tonight's seeded dinner is already cooked here.")
        XCTAssertTrue(line.label.hasPrefix("Tonight: "), "The line should name tonight's dinner: \(line.label)")
        // Nothing else above the food: the first chapter sits right under the line.
        let chapter = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discovery.chapter.'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 5), "The feed should follow the Tonight line.")
        XCTAssertGreaterThan(chapter.frame.minY, line.frame.maxY, "The Tonight line sits above the feed.")
        settle()
        snap(app, "18-discover-tonight")

        let cook = app.buttons["discover.tonight.cook"]
        XCTAssertTrue(cook.waitForExistence(timeout: 5), "The Tonight line should offer Cook.")
        cook.tap()
        XCTAssertTrue(app.buttons["cooking.done"].waitForExistence(timeout: 10), "Cook should open cooking mode.")
        settle()
        snap(app, "19-discover-lets-cook")
    }

    /// At home with kitchen items going off soon (DEBUG `-seed-use-soon` adds spinach for today, lemons in three
    /// days and coriander past its estimated use-by), and the use-by sheet.
    @MainActor
    func testCaptureAtHomeUseSoon() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedUseSoon)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        // Seeding kitchen items schedules expiry reminders, which asks for notification permission over the shot.
        let allowPrompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        if allowPrompt.waitForExistence(timeout: 5) { allowPrompt.tap() }
        dismissBadgeSheet(app)
        tab(app, "Groceries", shot: nil)
        let atHomeSide = app.buttons["At home"]
        XCTAssertTrue(atHomeSide.waitForExistence(timeout: 5), "Groceries should offer At home.")
        atHomeSide.tap()
        let atHome = app.descendants(matching: .any).matching(identifier: "groceries.atHome").firstMatch
        XCTAssertTrue(atHome.waitForExistence(timeout: 5), "At home should open.")
        // Any element: rows are buttons now (tap to set the use-by), which XCUITest may not split into texts.
        XCTAssertTrue(atHome.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Spinach"))
                        .firstMatch.waitForExistence(timeout: 5), "At home should list the spinach.")
        // Design pass (5): the seeded coriander is past its estimated use-by, so its row asks instead of "Expired".
        XCTAssertTrue(app.buttons["useBy.answer.Still good"].firstMatch.waitForExistence(timeout: 5),
                      "A row past its use-by should ask Used it / Still good / Bin it.")
        settle()
        snap(app, "47-kitchen-at-home")

        checkpoint(app, "open use-by sheet")
        let useByRow = app.buttons.matching(identifier: "useBy.row").firstMatch
        XCTAssertTrue(useByRow.waitForExistence(timeout: 5), "Use soon rows should open the use-by sheet.")
        useByRow.tap()
        XCTAssertTrue(app.buttons["useBy.none"].waitForExistence(timeout: 5), "The use-by sheet should offer No date.")
        settle()
        snap(app, "65-at-home-use-by")
        app.buttons["Cancel"].firstMatch.tap()
    }

    /// Clearing the kitchen (SHIP_BAR F3): two foods added on At home, then ⋯ › Clear kitchen › Clear all ingredients
    /// closes the question and takes both rows within 1 s, and the menu stops offering Clear kitchen.
    @MainActor
    func testCaptureClearKitchen() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        mainTab(app, "Groceries").tap()
        let atHomeSide = app.buttons["At home"]
        XCTAssertTrue(atHomeSide.waitForExistence(timeout: 5), "Groceries should offer At home.")
        atHomeSide.tap()

        // Not in the food catalog, so both land in the same aisle, next to each other.
        let names = ["Clear test crumble", "Clear test drizzle"]
        let field = app.textFields["groceries.search"]
        // A run stopped midway leaves its foods on the simulator; adding one again keeps the text in the field.
        for name in names where !app.staticTexts[name].exists {
            XCTAssertTrue(field.waitForExistence(timeout: 5), "The header field should be there on At home.")
            field.tap()
            field.typeText(name)
            XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5),
                          "Typing should offer to add the name as typed.")
            field.typeText("\n")
            XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                          "Return should add \(name) and close the suggestions.")
        }
        let first = app.staticTexts[names[0]], second = app.staticTexts[names[1]]
        // Earlier tests in the same shard can leave a kitchen longer than the screen.
        for _ in 0..<8 where !(first.exists && second.exists) { app.swipeUp() }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "\(names[0]) should be on At home.")
        XCTAssertTrue(second.exists, "\(names[1]) should be on At home.")

        let confirm = openClearKitchen(app)
        settle()
        snap(app, "68-clear-kitchen")
        checkpoint(app, "before Clear all ingredients")
        assertVisibleChange(app, "Clear all ingredients empties At home",
                            .disappears(confirm), .disappears(first), .disappears(second)) { confirm.tap() }
        settle()
        snap(app, "69-clear-kitchen-done")

        // Also with a use-by another test left without its food: clearing takes those too.
        XCTAssertTrue(app.staticTexts["Your kitchen is empty"].waitForExistence(timeout: 5),
                      "A cleared kitchen should say it's empty.")
        app.buttons["groceries.more"].tap()
        XCTAssertTrue(app.buttons["Quick add"].waitForExistence(timeout: 5), "At home's menu should open.")
        XCTAssertFalse(app.buttons["Clear kitchen"].exists, "A cleared kitchen has nothing left to clear.")
        // Groceries remembers its side: close the menu and leave it on To buy, where other tests start.
        let toBuy = app.buttons["To buy"]
        for _ in 0..<3 where !toBuy.isSelected { toBuy.tap() }
        XCTAssertTrue(toBuy.isSelected, "The switch should lead back to the shopping list.")
    }

    /// At home's ⋯ › Clear kitchen; returns the question's "Clear all ingredients" button, on screen.
    @MainActor
    private func openClearKitchen(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["groceries.more"].tap()
        let clear = app.buttons["Clear kitchen"]
        checkpoint(app, "clear kitchen")
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "At home's menu should offer Clear kitchen.")
        clear.tap()
        let confirm = app.buttons["Clear all ingredients"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Clearing should ask to confirm.")
        return confirm
    }

    /// Owner 2026-11-17: a badge card should close with a swipe down, not only the ✕. Opened from You › Badges'
    /// "Next up".
    @MainActor
    func testBadgeCardClosesWithASwipeDown() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        openProfile(app)
        let profile = app.buttons["me.profile"]
        for _ in 0..<6 where !(profile.exists && profile.isHittable) { app.swipeUp() }
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "You should show Badges' See all.")
        checkpoint(app, "you badges row")
        profile.tap()
        let nextUp = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'me.nextUp.'")).firstMatch
        XCTAssertTrue(nextUp.waitForExistence(timeout: 5), "Profile should show the badges up next.")
        for _ in 0..<4 where !nextUp.isHittable { app.swipeUp() }
        checkpoint(app, "next up badge")
        nextUp.tap()
        let position = app.staticTexts["badge.pager.position"]
        XCTAssertTrue(position.waitForExistence(timeout: 8), "The badge card should open.")
        settle(1)

        checkpoint(app, "badge card open")
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: position)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.staticTexts["Trophy shelf"].waitForExistence(timeout: 5), "Profile should be back after the swipe.")
    }

    /// Badges 1/2: You › Badges' trophy shelf, a locked badge in the full-screen pager (progress + earn-here button), a swipe
    /// to the next card, and the earn-here button switching tab.
    @MainActor
    func testCaptureTrophyShelf() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        openProfile(app)
        // The shelf lives one tap deeper than You, in Badges, behind Badges' See all near the bottom.
        let profile = app.buttons["me.profile"]
        // Name and photo are edited together in one sheet from the bar's Edit (Profile redesign, owner 2026-12-10).
        let edit = app.buttons["profile.edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "Profile should offer Edit in the bar.")
        checkpoint(app, "profile edit")
        edit.tap()
        let photo = app.buttons["me.photo"]
        XCTAssertTrue(photo.waitForExistence(timeout: 5), "Edit should offer the photo.")
        XCTAssertTrue(["Add a photo", "Change photo"].contains(photo.label), "Photo button label: \(photo.label)")
        let field = app.textFields["me.name.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Edit should offer the name field.")
        // Focus first (the field's padded edge doesn't take a tap), then cursor to the end (a tap mid-text would
        // leave the tail) and clear what an earlier run saved.
        field.tap()
        let current = field.value as? String ?? ""
        if !current.isEmpty, current != "Your name" {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        // Never the name already saved (the simulator keeps the profile, so a fixed name would pass even if saving
        // broke), but a real-looking one: it shows in the published Profile screenshots.
        let newName = ["Sam Rivera", "Alex Morgan"].first { $0 != current } ?? "Sam Rivera"
        field.typeText(newName)
        app.buttons["me.name.done"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "Save should close the Edit sheet.")
        let name = app.staticTexts["me.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "The header should show the name.")
        XCTAssertEqual(name.label, newName, "The header should show the new name.")

        for _ in 0..<6 where !(profile.exists && profile.isHittable) { app.swipeUp() }
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "You should show Badges' See all.")
        profile.tap()
        XCTAssertTrue(app.navigationBars["Badges"].waitForExistence(timeout: 5), "The Badges row should open Badges.")
        // Chef type saves on tap — no Save button: pick one that isn't chosen, leave, come back, it's still chosen.
        XCTAssertFalse(app.buttons["Save Profile"].exists, "Badges should have no Save button.")
        var chef = app.buttons["me.chefType.foodie"]
        for _ in 0..<8 where !(chef.exists && chef.isHittable) { app.swipeUp() }
        XCTAssertTrue(chef.waitForExistence(timeout: 5), "Badges should offer the chef types.")
        if chef.isSelected { chef = app.buttons["me.chefType.baker"] }
        let picked = chef.identifier
        checkpoint(app, "pick chef type \(picked)")
        chef.tap()
        app.navigationBars["Badges"].buttons.firstMatch.tap()
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "Back should return to You.")
        checkpoint(app, "reopen Badges")
        profile.tap()
        XCTAssertTrue(app.navigationBars["Badges"].waitForExistence(timeout: 5), "The Badges row should reopen Badges.")
        let chosen = app.buttons[picked]
        for _ in 0..<8 where !(chosen.exists && chosen.isHittable) { app.swipeUp() }
        XCTAssertTrue(chosen.isSelected, "\(picked) should still be chosen after leaving Badges — it saves on tap.")
        // Back to the top for the shelf: a fresh push starts there.
        app.navigationBars["Badges"].buttons.firstMatch.tap()
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "Back should return to You.")
        profile.tap()
        XCTAssertTrue(app.navigationBars["Badges"].waitForExistence(timeout: 5), "The Badges row should reopen Badges.")

        // Earned medals + "Next up" (closest three, with counts) come first; the full shelf is behind See all.
        let nextUp = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'me.nextUp.'"))
        XCTAssertTrue(nextUp.firstMatch.waitForExistence(timeout: 5), "Profile should show the badges up next.")
        XCTAssertLessThanOrEqual(nextUp.count, 3, "Next up shows at most three badges.")
        XCTAssertFalse(app.buttons["me.badge.streak_twelve_weeks"].exists, "Locked badges wait behind See all.")
        let seeAll = app.buttons["me.badges.seeAll"]
        for _ in 0..<6 where !(seeAll.exists && seeAll.isHittable) { app.swipeUp() }
        settle()
        snap(app, "34a-me-next-up")
        checkpoint(app, "see all badges")
        seeAll.tap()

        // Third in the Streaks row, so it's on screen without a sideways scroll; nobody has a 12-week streak in CI.
        let locked = app.buttons["me.badge.streak_twelve_weeks"]
        for _ in 0..<8 where !(locked.exists && locked.isHittable) { app.swipeUp() }
        XCTAssertTrue(locked.waitForExistence(timeout: 5), "Me should show the trophy shelf.")
        XCTAssertTrue(app.staticTexts["Trophy shelf"].exists, "The shelf should have its title.")
        // Design pass (8): Show less comes after the shelf it opened, not between Next up and the rows.
        XCTAssertGreaterThan(seeAll.frame.minY, locked.frame.maxY, "Show less should sit below the full shelf.")
        // The tab bar floats over the scroll, so "hittable" isn't "visible": nudge up until the row clears it.
        let tabBarTop = app.tabBars.firstMatch.frame.minY
        let window = app.windows.firstMatch
        for _ in 0..<6 where locked.frame.maxY > tabBarTop - 60 {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        }
        settle()
        snap(app, "34-me-trophy-shelf")

        locked.tap()
        let progress = app.staticTexts["badge.pager.progress.streak_twelve_weeks"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5), "A locked badge should show its progress.")
        XCTAssertTrue(progress.label.hasSuffix("/ 12 weeks"), "Progress should count weeks: \(progress.label)")
        let earn = app.buttons["badge.pager.earn.streak_twelve_weeks"]
        XCTAssertTrue(earn.exists, "A locked badge should offer where to earn it.")
        settle()
        snap(app, "35-badge-pager-locked")

        let position = app.staticTexts["badge.pager.position"]
        let before = position.label
        app.swipeLeft()
        settle(1)
        XCTAssertNotEqual(position.label, before, "Swiping should move to the next badge.")
        app.swipeRight()
        settle(1)

        earn.tap()
        let discover = app.tabBars.buttons["Discover"]
        let selected = NSPredicate(format: "isSelected == true")
        expectation(for: selected, evaluatedWith: discover)
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.staticTexts["badge.pager.position"].exists, "The pager should be closed before the tab switches.")
        XCTAssertFalse(app.tabBars.buttons["Settings"].isSelected, "Earn it here should leave the Settings tab.")
    }

    /// Badges 1/2 slice 2: the full-screen earn reveal (flip, shine, confetti) and closing it with the ✕.
    @MainActor
    func testCaptureBadgeReveal() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .showBadgeReveal)
        app.launch()
        let title = app.staticTexts["badge.reveal.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 15), "The reveal should open full screen on launch.")
        XCTAssertEqual(title.label, "Head Chef", "The reveal should name the badge.")
        XCTAssertTrue(app.buttons["badge.reveal.viewAll"].exists, "The reveal should offer View all badges.")
        settle(2.5)
        snap(app, "36-badge-reveal")

        app.buttons["badge.reveal.close"].tap()
        let headChef = app.staticTexts.matching(
            NSPredicate(format: "identifier == 'badge.reveal.title' AND label == 'Head Chef'")
        ).firstMatch
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: headChef)
        waitForExpectations(timeout: Self.revealTimeout)
    }

    /// TestFlight 2026-11-15: "View all badges" left the reveal stuck on screen. It must close and land on the
    /// trophy shelf (You › Badges).
    @MainActor
    func testBadgeRevealViewAllClosesAndOpensYou() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .showBadgeReveal)
        app.launch()
        let viewAll = app.buttons["badge.reveal.viewAll"]
        XCTAssertTrue(viewAll.waitForExistence(timeout: 15), "The reveal should open full screen on launch.")
        settle(1.5)
        checkpoint(app, "badge reveal before View all")
        viewAll.tap()
        checkpoint(app, "after View all")

        // Head Chef must close. A badge the launch itself earned can queue behind it and open next; close that one
        // too — the cover then dismisses and You opens.
        let headChef = app.staticTexts.matching(
            NSPredicate(format: "identifier == 'badge.reveal.title' AND label == 'Head Chef'")
        ).firstMatch
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: headChef)
        waitForExpectations(timeout: Self.revealTimeout)
        // The queued reveal may still be sliding in; give it a moment before deciding there is none.
        let title = app.staticTexts["badge.reveal.title"]
        if title.waitForExistence(timeout: 2) {
            checkpoint(app, "queued reveal after Head Chef: \(title.label)")
            app.buttons["badge.reveal.close"].tap()
        }
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: title)
        waitForExpectations(timeout: Self.revealTimeout)
        // You opens on Badges, where the trophy shelf is.
        XCTAssertTrue(app.staticTexts["Trophy shelf"].waitForExistence(timeout: Self.revealTimeout),
                      "View all badges should land on the trophy shelf.")
    }

    // MARK: - Helpers

    /// Waits around the badge reveal. 20 s, not 5–8: as the first test on a cold simulator one accessibility query
    /// alone took 7–11 s (Screenshots 43871503359) and the reveal closed after an 8 s wait gave up — Me and the shelf
    /// then passed. A stuck reveal (the TestFlight bug) never closes, so it still fails.
    private static let revealTimeout: TimeInterval = 20

    /// A seeded recipe or plan can unlock a badge whose sheet covers the tab bar (e.g. "First Bite" when a seeded
    /// recipe isn't the first launch's); swipe it away.
    @MainActor
    private func dismissBadgeSheet(_ app: XCUIApplication) {
        let badgeSheet = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Badge earned!'")).firstMatch
        // The sheet can close on its own between the wait and the swipe (seen in CI), so drag the window rather than
        // the element — a drag never fails on a missing match, and with no sheet it lands harmlessly on Discover. Badges
        // earned together queue, one sheet after another, so keep going until none is left.
        for _ in 0..<3 where badgeSheet.waitForExistence(timeout: 3) {
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            settle()
        }
    }

    /// Discover's endless feed: the tab scrolled one, two and three screens down.
    @MainActor
    func testCaptureDiscoverFeed() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        tab(app, "Discover", shot: "40-discover-0")
        checkpoint(app, "discover")
        let chapter = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH 'discovery.chapter.'")).firstMatch
        XCTAssertTrue(chapter.waitForExistence(timeout: 10), "Discover should show at least one chapter.")
        XCTAssertFalse(app.staticTexts["On the table fast"].exists, "A chapter sub-line never restates its title.")
        for screen in 1...3 {
            app.swipeUp(velocity: .slow)
            settle()
            snap(app, "40-discover-\(screen)")
        }
    }

    /// Food preferences on the Recipes tab (Diet B): with milk avoided, "Fits you" is on; searching a milk recipe
    /// (American Pancakes) finds it hidden, and the empty state's Show all brings it back marked "Has milk".
    @MainActor
    func testCaptureRecipesFitsYou() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .avoidMilk)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        tab(app, "Recipes", shot: nil)
        checkpoint(app, "Recipes with milk avoided")
        XCTAssertTrue(app.descendants(matching: .any)["recipes.fitsYou.chip"].firstMatch.waitForExistence(timeout: 10),
                      "Avoiding milk should turn on the Fits you chip.")
        settle()
        snap(app, "76-recipes-fits-you")

        let search = app.textFields["recipes.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5), "Recipes should have its search field.")
        search.tap()
        search.typeText("American Pancakes")
        checkpoint(app, "milk recipe searched with Fits you on")
        let showAll = app.buttons["Show all"]
        XCTAssertTrue(showAll.waitForExistence(timeout: 10),
                      "Fits you should hide American Pancakes (it has milk) and offer Show all.")
        let hasMilk = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS[c] 'has milk'")).firstMatch
        XCTAssertFalse(hasMilk.exists, "No recipe with milk should be listed while Fits you is on.")
        settle()
        snap(app, "77-recipes-fits-you-hidden")

        assertVisibleChange(app, "Show all lists the hidden recipe", .appears(hasMilk)) { showAll.tap() }
        settle()
        snap(app, "78-recipes-has-milk")
    }

    /// The chips above Recipes (SHIP_BAR F3, F8): with Vegan on, Clear all and the chip are 44 pt to hit. Clear all takes
    /// the bar away and brings a hidden recipe back within 1 s; set again, a tap on the chip does the same.
    @MainActor
    func testCaptureRecipesClearAll() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Recipes", shot: nil)
        // A built-in near the top of the list, so nothing is left behind for later tests.
        let nuggets = app.staticTexts["Air Fryer Chicken Nuggets"].firstMatch
        XCTAssertTrue(nuggets.waitForExistence(timeout: 10), "The built-in chicken recipe should be listed.")

        pickVegan(app)
        let clear = app.buttons["Clear all"], chip = app.buttons["Vegan"]
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "A filter should put Clear all above the list.")
        XCTAssertTrue(nuggets.waitForNonExistence(timeout: 5), "Vegan should hide the chicken recipe.")
        settle()
        snap(app, "79-recipes-filter-chips")
        // 0.01: a 44 pt frame can read back as 43.99999999999994 (Build & Test 51907807250).
        XCTAssertGreaterThanOrEqual(clear.frame.height + 0.01, 44, "Clear all should be 44 pt tall to hit, was \(clear.frame.height).")
        XCTAssertGreaterThanOrEqual(clear.frame.minY, app.buttons["recipes.filter"].frame.maxY, "Clear all shouldn't reach over the Filter button.")
        assertVisibleChange(app, "Clear all lists every recipe again", .disappears(clear), .appears(nuggets)) { tapNearTop(clear) }

        pickVegan(app)
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "The filter should be on again.")
        settle()
        guard chip.exists else { return XCTFail("The whole Vegan chip should be a button.") }
        XCTAssertGreaterThanOrEqual(chip.frame.height + 0.01, 44, "The chip should be 44 pt tall to hit, was \(chip.frame.height).")
        assertVisibleChange(app, "Tapping the chip removes its filter", .disappears(chip), .appears(nuggets)) { tapNearTop(chip) }
        XCTAssertFalse(clear.exists, "With no filter left, Clear all should go too.")
    }

    /// Recipes with nothing in the library (SHIP_BAR F11): it offers Add a recipe, which opens the add-recipe sheet
    /// within 1 s (F3), and still does with a search typed, where clearing the search would show nothing.
    @MainActor
    func testCaptureRecipesEmptyLibrary() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .emptyLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Recipes", shot: nil)

        // Its own identifier: the header's + and Discover's button are labelled "Add a recipe" too.
        let addRecipe = app.buttons["recipes.empty.addRecipe"]
        let found = addRecipe.waitForExistence(timeout: 10)
        settle()
        snap(app, "80-recipes-empty-library")
        guard found else { return XCTFail("An empty library's Recipes should offer Add a recipe (F11).") }
        XCTAssertTrue(app.staticTexts["No recipes yet"].exists, "The empty library should say there are no recipes yet.")

        XCTAssertFalse(app.buttons["recipes.addTip.dismiss"].exists, "The tip for + would repeat the button.")

        let field = app.textFields["recipes.search"]
        field.tap()
        field.typeText("pie")
        // Longer than the 250 ms the list waits after typing.
        settle()
        checkpoint(app, "a search in an empty library")
        XCTAssertFalse(app.buttons["Clear search"].exists, "Clearing a search can't fill an empty library.")
        guard addRecipe.exists else { return XCTFail("Add a recipe should stay while a search is typed.") }
        assertVisibleChange(app, "Add a recipe opens the add-recipe sheet", .appears(addInput(in: app))) { addRecipe.tap() }
        app.buttons["import.close"].firstMatch.tap()
        XCTAssertTrue(addInput(in: app).waitForNonExistence(timeout: 5), "The add-recipe sheet should close.")
        settle()
        snap(app, "81-recipes-empty-library-after-add")
        XCTAssertNotEqual(field.value as? String, "pie", "The search should be cleared, or it could hide the new recipe.")
    }

    /// A library that can't be read: Discover and Recipes say so and offer Try again, never "No recipes yet" (F3, F11).
    @MainActor
    func testCaptureUnreadLibrary() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .unreadLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)

        // Loading tries for 2.5 s before it says so.
        let onDiscover = app.buttons["discover.tryAgain"]
        let found = onDiscover.waitForExistence(timeout: 20)
        settle()
        snap(app, "84-discover-unread-library")
        XCTAssertTrue(found, "Discover should offer Try again when the library can't be read.")

        tab(app, "Recipes", shot: nil)
        let onRecipes = app.buttons["recipes.tryAgain"]
        guard onRecipes.waitForExistence(timeout: 10) else {
            return XCTFail("Recipes should offer Try again when the library can't be read.")
        }
        settle()
        snap(app, "85-recipes-unread-library")
        XCTAssertFalse(app.staticTexts["No recipes yet"].exists, "An unread library isn't an empty one.")
        assertVisibleChange(app, "Try again loads again", .disappears(onRecipes)) { onRecipes.tap() }
        XCTAssertTrue(onRecipes.waitForExistence(timeout: 20), "Try again should come back when loading fails again.")
    }

    /// A pull to refresh that fails keeps the recipes and says so with Try again, on Discover and Recipes (F3).
    @MainActor
    func testCaptureFailedRefresh() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .failedRefresh)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        settle()
        checkFailedRefresh(app, shot: "92-discover-failed-refresh")

        tab(app, "Recipes", shot: nil)
        XCTAssertTrue(app.buttons["recipes.filter"].waitForExistence(timeout: 5), "Recipes should open.")
        settle()
        checkFailedRefresh(app, shot: "93-recipes-failed-refresh")
    }

    /// Pulls the list in front down, then taps the toast's Try again, which fails again.
    @MainActor
    private func checkFailedRefresh(_ app: XCUIApplication, shot: String) {
        let window = app.windows.firstMatch, tryAgain = app.buttons["toast.action"]
        // Closing a badge sheet can drag the list too, which raises the toast early.
        XCTAssertTrue(tryAgain.waitForNonExistence(timeout: 12), "\(shot): no toast should be up before the pull.")
        checkpoint(app, "before the pull: \(shot)")
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
        let said = tryAgain.waitForExistence(timeout: 5)
        snap(app, shot)
        guard said else { return XCTFail("\(shot): a refresh that failed should say so.") }
        // The tap takes the toast away, so one there 1.5 s later is a new one.
        tryAgain.tap()
        settle()
        XCTAssertTrue(tryAgain.waitForExistence(timeout: 5), "\(shot): Try again should say so when it fails again.")
        XCTAssertTrue(app.staticTexts["Couldn't refresh your recipes"].exists, "\(shot): the toast should say what failed.")
        XCTAssertTrue(tryAgain.waitForNonExistence(timeout: 12), "\(shot): the toast should leave by itself.")
    }

    /// The same unread library where recipes are planned, picked or collected: Plan, its picker, a collection and its picker offer
    /// Try again, never "No recipes" (F3, F11).
    @MainActor
    func testCaptureUnreadLibraryInPickers() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .unreadLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        // Loading tries for 2.5 s before it says so.
        XCTAssertTrue(app.buttons["discover.tryAgain"].waitForExistence(timeout: 20), "The library should be unread.")

        tab(app, "Plan", shot: nil)
        checkUnreadLibrary(app, tryAgain: "plan.tryAgain", shot: "90-plan-unread-library")
        // The button keeps its place, spinning, on every week and in Month.
        let mode = app.buttons["plan.mode"], tryAgain = app.buttons["plan.tryAgain"]
        mode.tap()
        XCTAssertTrue(tryAgain.waitForExistence(timeout: 5), "Month should offer Try again too.")
        for _ in 0..<4 where !tryAgain.isHittable { app.swipeUp() }
        settle()
        snap(app, "91-plan-month-unread-library")
        assertVisibleChange(app, "Plan's Try again spins in place", .appears(app.buttons["plan.tryingAgain"])) { tryAgain.tap() }
        XCTAssertTrue(tryAgain.waitForExistence(timeout: 20), "Try again should come back in Month when loading fails again.")
        for _ in 0..<4 where !mode.isHittable { app.swipeDown() }
        mode.tap()
        // A free dinner: step through the days, a week on every 7.
        let add = app.buttons["plan.add.Dinner"], next = app.buttons["plan.next"]
        for attempt in 0..<28 where !add.waitForExistence(timeout: 1) {
            if attempt > 0, attempt % 7 == 0, next.exists { next.tap() }
            let cell = app.buttons["plan.day.\(attempt % 7)"]
            if cell.exists { cell.tap() }
        }
        checkpoint(app, "before Pick dinner")
        add.tap()
        checkUnreadLibrary(app, tryAgain: "mealPicker.tryAgain", shot: "87-plan-picker-unread-library")
        app.buttons["Cancel"].firstMatch.tap()

        tab(app, "Recipes", shot: nil)
        app.buttons["recipes.filter"].tap()
        let collections = app.buttons["filters.collections"]
        XCTAssertTrue(collections.waitForExistence(timeout: 5), "Filters should lead to all collections.")
        collections.tap()
        // An earlier run on this simulator may have made it already.
        let name = "Unread"
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        if !card.waitForExistence(timeout: 3) {
            app.buttons.matching(NSPredicate(format: "label == 'Create collection' OR label == 'New collection'")).firstMatch.tap()
            let field = app.textFields["Collection name"]
            XCTAssertTrue(field.waitForExistence(timeout: 5), "New collection should ask for a name.")
            field.tap()
            field.typeText(name)
            let create = app.buttons["Create"]
            assertVisibleChange(app, "Create closes the new-collection sheet", .disappears(create)) { create.tap() }
        }
        XCTAssertTrue(card.waitForExistence(timeout: 5), "The collection should be listed.")
        card.tap()
        checkUnreadLibrary(app, tryAgain: "collection.tryAgain", shot: "88-collection-unread-library")

        app.buttons["Add recipes"].firstMatch.tap()
        checkUnreadLibrary(app, tryAgain: "collectionPicker.tryAgain", shot: "89-collection-picker-unread-library")
    }

    /// The screen in front says the library couldn't be read, and Try again loads again before it comes back.
    @MainActor
    private func checkUnreadLibrary(_ app: XCUIApplication, tryAgain id: String, shot: String) {
        let tryAgain = app.buttons[id]
        let found = tryAgain.waitForExistence(timeout: 10)
        settle()
        snap(app, shot)
        XCTAssertFalse(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No recipes'")).firstMatch.exists,
            "\(shot): an unread library isn't an empty one."
        )
        guard found else { return XCTFail("\(shot) should offer Try again.") }
        assertVisibleChange(app, "\(shot): Try again loads again", .disappears(tryAgain)) { tryAgain.tap() }
        XCTAssertFalse(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'No recipes'")).firstMatch.exists,
            "\(shot): a library still loading isn't an empty one."
        )
        XCTAssertTrue(tryAgain.waitForExistence(timeout: 20), "\(shot): Try again should come back when loading fails again.")
    }

    /// Export backup with a library that can't be read says so and opens no save sheet: the file would hold 0 recipes.
    @MainActor
    func testCaptureExportOfUnreadLibrary() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .unreadLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        openSettings(app)
        let row = app.staticTexts["Backup & restore"].firstMatch
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        checkpoint(app, "before Backup & restore")
        row.tap()
        let export = app.buttons["Export backup"]
        XCTAssertTrue(export.waitForExistence(timeout: 5), "Backup & restore should offer Export backup.")
        checkpoint(app, "before Export backup")

        export.tap()
        let problem = app.alerts["Backup problem"]
        let found = problem.waitForExistence(timeout: 10)
        settle()
        snap(app, "86-backup-unread-library")
        guard found else { return XCTFail("An unread library should stop the export and say so.") }
        XCTAssertTrue(
            problem.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Couldn't load your recipes")).firstMatch.exists,
            "The alert should say the recipes couldn't be loaded."
        )
    }

    /// 4 pt in from the top of a 44 pt control, above the pill it draws: a tap in the middle would pass on the pill alone.
    @MainActor
    private func tapNearTop(_ element: XCUIElement) {
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 4)).tap()
    }

    /// Recipes' Filter sheet, Vegan on, closed again.
    @MainActor
    private func pickVegan(_ app: XCUIApplication) {
        app.buttons["recipes.filter"].tap()
        let vegan = app.buttons["filters.diet.vegan"]
        XCTAssertTrue(vegan.waitForExistence(timeout: 5), "Filters should offer Vegan.")
        for _ in 0..<4 where !vegan.isHittable { app.swipeUp() }
        checkpoint(app, "before Vegan")
        vegan.tap()
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(vegan.waitForNonExistence(timeout: 5), "Filters should close.")
    }

    /// Cooking timers (SHIP_BAR F3, F8): with "Rice" done and the recipe's own timer running, each control is 44 pt to
    /// hit, Clear takes the done one away and leaves the other, and Stop takes the last one and brings Start back.
    @MainActor
    func testCaptureCookingTimerClear() {
        let app = XCUIApplication()
        // Timer alerts off (a plist Bool, as in `testZZZZZZShowcaseFrames`): no permission prompt over the pills.
        app.launchArguments += LaunchArgument.list(.uiTesting, .light, .seedDoneTimer) + ["-timerNotifications", "<false/>"]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Recipes", shot: nil)
        // A built-in near the top of the list with a cook time (12 minutes).
        let recipe = app.staticTexts["Air Fryer Chicken Nuggets"].firstMatch
        guard recipe.waitForExistence(timeout: 10) else { return XCTFail("The built-in chicken recipe should be listed.") }
        recipe.tap()

        let start = app.buttons["Start 12-min timer"]
        let cook = app.buttons["Start cooking mode"]
        XCTAssertTrue(cook.waitForExistence(timeout: 10), "The recipe should open.")
        for _ in 0..<8 where !(start.exists && start.isHittable) { app.swipeUp(velocity: .slow) }
        guard start.exists else { return XCTFail("The recipe should offer its cook time as a timer.") }
        settle()
        assertTall(start, "The recipe's Start timer")
        let running = timer(app, named: "Air Fryer Chicken")
        assertVisibleChange(app, "Start shows the running timer", .disappears(start), .appears(running)) { start.tap() }
        settle()
        assertTall(running, "The recipe's running timer")
        snap(app, "80-recipe-timer-running")

        for _ in 0..<10 where !cook.isHittable { app.swipeDown(velocity: .slow) }
        cook.tap()
        XCTAssertTrue(app.buttons["cooking.done"].waitForExistence(timeout: 5), "Cook should open cooking mode.")
        let rice = timer(app, named: "Rice")
        guard rice.waitForExistence(timeout: 5) else { return XCTFail("The finished Rice timer should wait to be cleared.") }
        XCTAssertEqual(rice.label, "Rice timer, done")
        XCTAssertTrue(running.exists, "The recipe's timer should show beside it.")
        settle()
        assertTall(rice, "A done timer")
        assertTall(running, "A running timer")
        snap(app, "81-cooking-timer-done")

        openTimerMenu(app, rice, action: "Clear")
        XCTAssertFalse(app.buttons["Pause"].exists, "A finished timer has nothing to pause.")
        snap(app, "82-cooking-timer-clear")
        assertVisibleChange(app, "Clear takes the done timer away", .disappears(rice)) { app.buttons["Clear"].tap() }
        XCTAssertTrue(running.waitForExistence(timeout: 3), "Clearing Rice should leave the other timer running.")

        openTimerMenu(app, running, action: "Stop")
        assertVisibleChange(app, "Stop takes the running timer away", .disappears(running)) { app.buttons["Stop"].tap() }
        settle()
        snap(app, "83-cooking-no-timers")
        app.buttons["cooking.done"].tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5), "With its timer stopped, the recipe should offer Start again.")
    }

    /// A cooking timer's control, by the name VoiceOver reads ("Rice timer, done").
    @MainActor
    private func timer(_ app: XCUIApplication, named name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "\(name) timer, ")).firstMatch
    }

    /// 0.01: a 44 pt frame can read back as 43.99999999999994 (Build & Test 51907807250).
    @MainActor
    private func assertTall(_ element: XCUIElement, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        let height = element.frame.height
        XCTAssertGreaterThanOrEqual(height + 0.01, 44, "\(what) should be 44 pt tall to hit, was \(height).", file: file, line: line)
    }

    /// Taps 2 pt in from the top of a timer, above the pill it draws: a tap in the middle would pass on the pill alone.
    @MainActor
    private func openTimerMenu(_ app: XCUIApplication, _ timer: XCUIElement, action: String) {
        checkpoint(app, "timer menu for \(action)")
        timer.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 2)).tap()
        let item = app.buttons[action]
        guard item.waitForExistence(timeout: 5) else { return XCTFail("The timer's menu should offer \(action).") }
        settle(1)
        // The clock ticks behind the open menu. Rebuilding the menu on each tick moves its buttons under the finger, and
        // Clear was lost that way (Screenshots 51922943329), so for 5 ticks the button has to stay where it is.
        let resting = item.frame
        let end = Date().addingTimeInterval(5)
        var moved: [CGRect] = []
        while Date() < end {
            let frame = item.exists ? item.frame : .null
            // Half a point covers the end of the opening animation on a slow host.
            if !(abs(frame.midX - resting.midX) <= 0.5 && abs(frame.midY - resting.midY) <= 0.5) { moved.append(frame) }
        }
        XCTAssertTrue(moved.isEmpty, "\(action) should stay at \(resting) while the menu is open, was at \(moved).")
    }

    /// Made-it moment: cooking mode's last-step Finish closes straight into the sheet — dish picture, "First time
    /// making …", week count, photo nudge. Finishing again the same day shows the done screen (one cook a day).
    /// Skipped (not failed) when an earlier run already cooked this recipe today, which disables the button.
    /// Named to sort last: the cook it records would otherwise show up in later shots (streak, Today, badges).
    @MainActor
    func testZCaptureMadeIt() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Recipes", shot: nil)
        let recipe = app.descendants(matching: .any).matching(identifier: "recipe.row").firstMatch
        guard recipe.waitForExistence(timeout: 10) else { return }
        recipe.tap()
        let markCooked = app.buttons["recipe.markCooked"]
        guard markCooked.waitForExistence(timeout: 10), markCooked.isEnabled else { return }

        // Cooking flow slice 4: Next to the last step, then Finish closes cooking mode into Made it.
        let madeItDone = app.buttons["madeIt.done"]
        let doneCard = app.descendants(matching: .any).matching(identifier: "cooking.finished").firstMatch
        finishCooking(app)
        XCTAssertTrue(madeItDone.waitForExistence(timeout: 6), "Finish should open the Made it sheet.")
        XCTAssertFalse(doneCard.exists, "Finish should close cooking mode, not stop on a done screen.")
        settle(4)   // let the confetti fall away
        assertContentEndsAbove(madeItDone, around: app.descendants(matching: .any)["madeIt.rating"].firstMatch, in: app)
        snap(app, "41-made-it")
        madeItDone.tap()
        XCTAssertTrue(madeItDone.waitForNonExistence(timeout: 4), "Done should close the Made it sheet.")
        dismissBadgeSheet(app)   // a first cook can earn a badge, revealed once Made it closes
        XCTAssertFalse(markCooked.isEnabled, "Finishing cooking mode should count today's cook.")

        // Cooked already today: Finish has no sheet to open, so cooking mode says so on its done screen.
        finishCooking(app)
        XCTAssertTrue(doneCard.waitForExistence(timeout: 5), "A second cook today should show the done screen.")
        XCTAssertFalse(madeItDone.exists, "A second cook today shouldn't open Made it again.")
        app.buttons["cooking.done"].tap()
        XCTAssertTrue(markCooked.waitForExistence(timeout: 5), "Done should return to the recipe.")
    }

    /// From a recipe page: Start cooking, Next through every step, then Finish.
    @MainActor
    private func finishCooking(_ app: XCUIApplication) {
        let start = app.buttons["Start cooking mode"]
        checkpoint(app, "start cooking")
        XCTAssertTrue(start.waitForExistence(timeout: 5), "The recipe should offer cooking mode.")
        start.tap()
        let next = app.buttons["cooking.next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5), "Cooking mode should show Next.")
        for _ in 0..<40 where !next.label.hasPrefix("Finish") {
            next.tap()
            settle(0.5)
        }
        XCTAssertTrue(next.label.hasPrefix("Finish"), "Next should reach the last step's Finish.")
        checkpoint(app, "cooking finish")
        next.tap()
    }

    /// Plan — swipe to match: "Plan my week" deals one card per empty dinner; Plan it (button) and a right swipe each
    /// plan the night and move to the next, Not this one deals another dish for the same night. Sorts last: it
    /// plans dinners, which would fill the empty days earlier tests (Today's week strip) rely on.
    @MainActor
    func testZZZPlanMyWeek() throws {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Plan", shot: nil)
        let open = app.buttons["plan.planMyWeek"]
        // Earlier tests can fill this week (then Plan offers no button); "›" reaches a week with nights still
        // empty. Missing after that is the owner's "deck vanished" bug (2026-11-20) — fail, not skip.
        guard reachPlanMyWeek(app) else {
            XCTFail("Plan should offer Plan my week within four weeks.")
            return
        }
        checkpoint(app, "plan my week")
        open.tap()
        let card = app.descendants(matching: .any).matching(identifier: "planDeck.card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Plan my week should deal a card.")
        let night = app.staticTexts["planDeck.night"]
        XCTAssertTrue(night.exists, "The deck should say which night it's planning.")
        XCTAssertFalse(app.tabBars.firstMatch.isHittable, "The deck should cover the tab bar.")
        settle()
        snap(app, "52-plan-deck")

        // Not this one: another dish for the same night.
        let firstNight = night.label
        let firstCard = card.label
        checkpoint(app, "skip")
        app.buttons["planDeck.skip"].tap()
        settle(0.8)
        if card.exists {
            XCTAssertEqual(night.label, firstNight, "Not this one should stay on the same night.")
            XCTAssertNotEqual(card.label, firstCard, "Not this one should deal a different dish.")
        }

        // Busy night: marks this night (quick dishes) and stays on it.
        // `.isToggle` surfaces it as a switch, not a button, so query any element type.
        let busy = app.descendants(matching: .any).matching(identifier: "planDeck.busy").firstMatch
        if card.exists {
            let busyNight = night.label
            checkpoint(app, "busy night")
            XCTAssertTrue(busy.exists, "The deck should offer Busy night.")
            busy.tap()
            settle(0.8)
            // A switch may report its value as "1" rather than the accessibilityValue text.
            let busyValue = busy.value as? String
            XCTAssertTrue(busyValue == "On" || busyValue == "1", "Busy night should show it's on (value \(busyValue ?? "nil")).")
            XCTAssertEqual(night.label, busyNight, "Busy night should stay on the same night.")
            XCTAssertTrue(card.label.contains("busy night"), "The card should say it's picked for a busy night.")
            snap(app, "56-plan-deck-busy")
        }

        // Plan it (button), then a right swipe: each plans the night and moves on.
        let finished = app.staticTexts["planDeck.finished"]
        for path in ["button", "swipe"] where card.exists {
            let before = night.label
            checkpoint(app, "plan by \(path)")
            if path == "button" { app.buttons["planDeck.plan"].tap() } else { card.swipeRight(velocity: .fast) }
            dismissBadgeSheet(app)
            settle(0.8)
            XCTAssertTrue(finished.exists || night.label != before, "Planning by \(path) should move to the next night.")
        }

        let close = finished.exists ? app.buttons["planDeck.done"] : app.buttons["planDeck.close"]
        XCTAssertTrue(close.exists, "The deck should offer a way out.")
        if finished.exists { snap(app, "53-plan-deck-done") }
        close.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: card)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 5), "Closing the deck should bring back the tabs.")

        // The week as a day strip (owner 2026-12-07, option A): Monday to Sunday always on show, past days included.
        let days = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'plan.day.'"))
        XCTAssertTrue(app.descendants(matching: .any)["plan.day.6"].waitForExistence(timeout: 5),
                      "Plan should show Sunday.")
        XCTAssertEqual(days.count, 7, "Plan should show Monday to Sunday.")
        // The deck planned nights from today on: pick days until one shows a dinner ahead — Cook shows only there, so a
        // past (cooked, read-only) dinner is skipped. The deck may have filled next week.
        let planned = app.descendants(matching: .any).matching(identifier: "plan.meal.Dinner").firstMatch
        let cook = app.buttons["plan.cook"]
        checkpoint(app, "find a planned dinner")
        for attempt in 0..<14 where !cook.waitForExistence(timeout: 1) {
            if attempt == 7, app.buttons["plan.next"].exists { app.buttons["plan.next"].tap() }
            let cell = app.buttons["plan.day.\(attempt % 7)"]
            if cell.exists { cell.tap() }
        }
        XCTAssertTrue(cook.waitForExistence(timeout: 5) && planned.exists, "A planned day ahead should show its dinner.")
        settle()
        snap(app, "54-plan-week-dinners")

        // Tap = open (owner 2026-11-20): a planned dinner opens its recipe, not cooking mode; Cook is its own button.
        checkpoint(app, "tap to open")
        planned.tap()
        XCTAssertTrue(app.buttons["Start cooking mode"].waitForExistence(timeout: 10),
                      "Tapping a dinner should open its recipe.")
        XCTAssertFalse(app.buttons["cooking.done"].exists, "Tapping a dinner shouldn't start cooking.")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(planned.waitForExistence(timeout: 5), "Back should return to the week.")

        // Move: long-press › Move to… opens the next 14 days; picking one takes the dinner off its day. Dragging onto a
        // strip day is the bonus gesture (principle 2), so the test takes the menu.
        let heldLabel = planned.label
        checkpoint(app, "move to")
        planned.press(forDuration: 1.2)
        let moveTo = app.buttons["Move to…"]
        XCTAssertTrue(moveTo.waitForExistence(timeout: 5), "A planned dinner's long-press should offer Move to….")
        moveTo.tap()
        var farDay = app.buttons["planDay.13"]
        XCTAssertTrue(farDay.waitForExistence(timeout: 5), "Move to… should offer the next 14 days.")
        // The dinner's own day is greyed out; the deck may have planned two weeks on.
        if !farDay.isEnabled { farDay = app.buttons["planDay.12"] }
        settle()
        snap(app, "74-plan-move-to")
        farDay.tap()
        XCTAssertTrue(farDay.waitForNonExistence(timeout: 5), "Picking a day should close the sheet.")
        settle(0.8)
        XCTAssertTrue(!planned.exists || planned.label != heldLabel, "Moving should take the dinner off its day.")
    }

    /// Owner 2026-11-20: "the swipe planning works the first time, then never appears or works again". Opens the deck,
    /// closes it, opens it again; then plans every night it deals and checks Plan still offers the deck afterwards.
    /// Sorts after testZZZPlanMyWeek (both plan dinners).
    @MainActor
    func testZZZPlanMyWeekAgain() throws {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Plan", shot: nil)
        let open = app.buttons["plan.planMyWeek"]
        let card = app.descendants(matching: .any).matching(identifier: "planDeck.card").firstMatch
        let finished = app.staticTexts["planDeck.finished"]
        let gone = NSPredicate(format: "exists == false")

        for attempt in 1...2 {
            checkpoint(app, "open deck \(attempt)")
            XCTAssertTrue(reachPlanMyWeek(app), "Plan should offer Plan my week (open \(attempt)).")
            open.tap()
            XCTAssertTrue(card.waitForExistence(timeout: 5) || finished.waitForExistence(timeout: 1),
                          "Plan my week should open (open \(attempt)).")
            app.buttons["planDeck.close"].tap()
            expectation(for: gone, evaluatedWith: app.buttons["planDeck.close"])
            waitForExpectations(timeout: 5)
        }

        // Plan every night the deck deals, then the deck should still be there for the next go.
        checkpoint(app, "plan the whole deck")
        XCTAssertTrue(open.waitForExistence(timeout: 5), "Plan should offer Plan my week before the full run.")
        open.tap()
        for _ in 0..<8 where card.waitForExistence(timeout: 3) {
            app.buttons["planDeck.plan"].tap()
            dismissBadgeSheet(app)
            settle(0.8)
        }
        XCTAssertTrue(finished.waitForExistence(timeout: 5), "Planning every night should finish the deck.")
        app.buttons["planDeck.done"].tap()
        expectation(for: gone, evaluatedWith: app.buttons["planDeck.close"])
        waitForExpectations(timeout: 5)

        // A full week shows no main button: Get groceries left Plan (redesign slice 5, owner 2026-12-07) for
        // Groceries' "From your plan" card; "›" keeps the deck one tap away for the weeks after.
        checkpoint(app, "open after a full week")
        // If the deck planned a later week, this one was already full.
        let thisWeek = app.buttons["plan.today"]
        if thisWeek.exists {
            thisWeek.tap()
            settle(0.5)
        }
        XCTAssertTrue(app.buttons["plan.next"].waitForExistence(timeout: 5), "Plan should show its week header.")
        XCTAssertFalse(open.waitForExistence(timeout: 2), "A fully planned week shouldn't offer Fill the week for me.")
        snap(app, "64-plan-week-full")
        XCTAssertTrue(reachPlanMyWeek(app), "Next week should offer the deck once this week is planned.")
        open.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5), "The deck should deal again after a full week.")
        app.buttons["planDeck.close"].tap()
        expectation(for: gone, evaluatedWith: app.buttons["planDeck.close"])
        waitForExpectations(timeout: 5)


        // Today's meals show under the strip; swipe a planned meal left to take it off (owner 2026-11-20:
        // "can't clear old plans"). Back on this week, which the full run above planned, so tonight has one.
        if thisWeek.exists {
            thisWeek.tap()
            settle(0.5)
        }
        let tonight = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan.day.' AND label BEGINSWITH 'Today'"))
            .firstMatch
        XCTAssertTrue(tonight.waitForExistence(timeout: 5), "The strip should have today.")
        checkpoint(app, "open a day")
        tonight.tap()
        let dinner = app.descendants(matching: .any).matching(identifier: "plan.meal.Dinner").firstMatch
        XCTAssertTrue(dinner.waitForExistence(timeout: 5), "Today should show its planned dinner.")
        for _ in 0..<4 where !dinner.isHittable { app.swipeUp(velocity: .slow) }
        checkpoint(app, "swipe to remove")
        dinner.swipeLeft(velocity: .fast)
        expectation(for: gone, evaluatedWith: dinner)
        waitForExpectations(timeout: 5)
    }

    /// Plan is a calendar (vision reset 2026-11-29): a day's + opens the picker and one tap plans dinner; Month shows
    /// the month and a tapped day's meals; a recipe's Add to plan offers the next 14 days and confirms with Undo.
    /// Sorts just before testZZZPlanMyWeek: it plans one night (Undo puts the recipe page's back), which the deck tests
    /// step past if it filled their week.
    @MainActor
    func testZZZPlanCalendarAndAddToPlan() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Plan", shot: nil)

        // A free dinner's card: pick days ahead (stepping a week on) until one is free, then plan it in one tap.
        let add = app.buttons["plan.add.Dinner"]
        let next = app.buttons["plan.next"]
        checkpoint(app, "free dinner")
        for attempt in 0..<28 where !add.waitForExistence(timeout: 1) {
            if attempt > 0, attempt % 7 == 0, next.exists { next.tap() }
            let cell = app.buttons["plan.day.\(attempt % 7)"]
            if cell.exists { cell.tap() }
        }
        XCTAssertTrue(add.waitForExistence(timeout: 5), "A free day ahead should offer Pick dinner.")
        add.tap()
        let pick = app.buttons.matching(identifier: "mealPicker.recipe").firstMatch
        XCTAssertTrue(pick.waitForExistence(timeout: 5), "Pick dinner should open the recipe picker.")
        settle()
        snap(app, "71-plan-picker")
        // F3: the picker closes at once; F2 is the dinner label check below (the card under the sheet may be hidden
        // from the accessibility tree, so it can't be a before/after here).
        assertVisibleChange(app, "Picking a recipe closes the picker", .disappears(pick)) {
            pick.tap()
        }
        dismissBadgeSheet(app)
        let dinner = app.descendants(matching: .any).matching(identifier: "plan.meal.Dinner").firstMatch
        XCTAssertTrue(dinner.waitForExistence(timeout: 5))
        XCTAssertTrue(dinner.label.hasPrefix("Dinner · "), "One tap should plan that day's dinner: \(dinner.label)")
        // Breakfast and lunch sit under dinner on the same day, no tap needed (owner 2026-12-07).
        XCTAssertTrue(app.buttons["plan.add.Breakfast"].exists || app.descendants(matching: .any)["plan.meal.Breakfast"].exists,
                      "The day should show breakfast.")
        settle()
        snap(app, "70-plan-week")

        // A breakfast too, so Month draws a dot under the dinner photo (Month dots, 2026-12-08).
        checkpoint(app, "plan breakfast")
        let addBreakfast = app.buttons["plan.add.Breakfast"]
        if addBreakfast.exists {
            addBreakfast.tap()
            let breakfast = app.buttons.matching(identifier: "mealPicker.recipe").firstMatch
            XCTAssertTrue(breakfast.waitForExistence(timeout: 5), "Add breakfast should open the recipe picker.")
            breakfast.tap()
            dismissBadgeSheet(app)
        }
        XCTAssertTrue(app.descendants(matching: .any)["plan.meal.Breakfast"].waitForExistence(timeout: 5),
                      "The day should have a breakfast planned.")

        // Week / Month: the month grid, and a tapped day shows its meals below.
        checkpoint(app, "month")
        app.buttons["Month"].tap()
        let cell = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan.month.day.'")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 5), "Month should draw its days.")
        // VoiceOver reads every meal by name, not "meals planned".
        let named = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'plan.month.day.' AND label CONTAINS 'breakfast: '"))
        XCTAssertTrue(named.firstMatch.exists, "A month day should name its breakfast.")
        settle()
        snap(app, "72-plan-month")
        app.buttons["Week"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["plan.day.6"].waitForExistence(timeout: 5),
                      "Week should come back.")

        // Add to plan from a recipe page: a half sheet of 14 days, one tap, then an Undo toast.
        tab(app, "Recipes", shot: nil)
        let recipe = app.descendants(matching: .any).matching(identifier: "recipe.row").firstMatch
        checkpoint(app, "recipe for add to plan")
        guard recipe.waitForExistence(timeout: 10) else { return XCTFail("Recipes should list a recipe.") }
        recipe.tap()
        let addToPlan = app.buttons["recipe.addToPlan"]
        XCTAssertTrue(addToPlan.waitForExistence(timeout: 5), "A recipe page should offer Add to plan.")
        addToPlan.tap()
        let tomorrow = app.buttons["planDay.1"]
        XCTAssertTrue(tomorrow.waitForExistence(timeout: 5), "Add to plan should offer the next 14 days.")
        XCTAssertTrue(app.buttons["planDay.13"].exists, "Add to plan should reach two weeks ahead.")
        settle()
        snap(app, "73-add-to-plan")
        // The meal is a visible choice, not hidden in a menu (owner 2026-12-04).
        XCTAssertTrue(app.segmentedControls["planDay.mealTime"].exists, "Add to plan should show the meal choice.")
        // "Pick a night for X" (dinner) or "Pick a day for X" (a breakfast recipe).
        let lead = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Pick a '")).firstMatch.label
        let recipeName = lead.range(of: " for ").map { String(lead[$0.upperBound...]) } ?? lead
        // Pick a night that doesn't already hold this recipe, so the add changes the plan and offers Undo.
        var night = tomorrow
        for index in 1..<14 where app.buttons["planDay.\(index)"].label.contains(recipeName) == false {
            night = app.buttons["planDay.\(index)"]
            break
        }
        let before = night.label
        let nightID = night.identifier
        let undo = app.buttons["toast.action"]
        // F3: picking a day closes the sheet and confirms with an Undo toast.
        assertVisibleChange(app, "Picking a day adds to the plan", .disappears(night), .appears(undo)) {
            night.tap()
        }
        checkpoint(app, "undo toast")
        assertVisibleChange(app, "Undo closes the toast", .disappears(undo)) {
            undo.tap()
        }
        // Undo leaves the night as it was.
        addToPlan.tap()
        let again = app.buttons[nightID]
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        XCTAssertEqual(again.label, before, "Undo should put the night back as it was.")
        app.buttons["sheet.close"].firstMatch.tap()
    }

    /// Plan redesign (4): with spinach going off today and lemons in three days (`-seed-use-soon`), a free night
    /// from today to three days on shows one quiet "Use soon: … → <main>" line under the day, and a tap plans that
    /// main as the day's dinner. Sorts before testZZZPlanMyWeek, which fills those nights.
    @MainActor
    func testZZZPlanDayUseSoon() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedUseSoon)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        let allowPrompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        if allowPrompt.waitForExistence(timeout: 5) { allowPrompt.tap() }
        dismissBadgeSheet(app)
        tab(app, "Plan", shot: nil)

        checkpoint(app, "use soon line")
        let line = app.buttons["plan.useSoon"]
        let todayIndex = (Calendar.current.component(.weekday, from: Date()) + 5) % 7
        for offset in 0...3 where !line.waitForExistence(timeout: 1) {
            let index = todayIndex + offset
            if index == 7, app.buttons["plan.next"].exists { app.buttons["plan.next"].tap() }
            let cell = app.buttons["plan.day.\(index % 7)"]
            if cell.waitForExistence(timeout: 2) { cell.tap() }
        }
        XCTAssertTrue(line.waitForExistence(timeout: 5), "A free night before the food goes off should offer Use soon.")
        XCTAssertTrue(line.label.hasPrefix("Use soon: "), "The line should name what to use: \(line.label)")
        XCTAssertFalse(app.staticTexts["Cook Before They Expire"].exists, "The orange strip should be gone.")
        settle()
        snap(app, "75-plan-use-soon")

        line.tap()
        dismissBadgeSheet(app)
        let dinner = app.descendants(matching: .any).matching(identifier: "plan.meal.Dinner").firstMatch
        XCTAssertTrue(dinner.waitForExistence(timeout: 5), "Use soon should plan the day's dinner.")
        XCTAssertTrue(dinner.label.hasPrefix("Dinner · "), "The day should show its new dinner: \(dinner.label)")
        XCTAssertFalse(line.waitForExistence(timeout: 1), "With dinner planned, the line should go.")
    }

    /// Groceries writes itself, slice 1: with dinners planned, To buy offers what the plan still needs in one tap,
    /// and once added the card goes (adding again would double nothing). Sorts after testZZZPlanMyWeek, so the
    /// planned week reaches Groceries; `-seed-tonight-plan` also plans tonight on a shard that ran nothing before.
    @MainActor
    func testZZZZGroceriesFromPlan() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedTonightPlan)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Groceries", shot: nil)
        let toBuy = app.buttons["To buy"]
        if toBuy.waitForExistence(timeout: 5) { toBuy.tap() }
        // Start from an empty list: an earlier test on the shard (testCaptureScreenshots adds the first recipe's
        // ingredients) can already hold everything tonight's seeded dinner needs, which rightly hides the card.
        clearGroceries(app)
        let add = app.buttons["groceries.fromPlan.add"]
        checkpoint(app, "from your plan")
        XCTAssertTrue(add.waitForExistence(timeout: 10), "Groceries should offer what the planned meals still need.")
        settle()
        snap(app, "58-groceries-from-plan")
        add.tap()
        dismissBadgeSheet(app)
        XCTAssertTrue(add.waitForNonExistence(timeout: 5), "Once added, the plan's card should go.")
        XCTAssertFalse(app.staticTexts["Your groceries list is empty"].exists, "The plan's items should be on the list.")

        // Design pass: rows carry no stepper; tapping a name opens its amount.
        let rowName = app.staticTexts.matching(identifier: "groceries.row.name").firstMatch
        checkpoint(app, "row name")
        XCTAssertTrue(rowName.waitForExistence(timeout: 5), "To buy should list the plan's items.")
        rowName.tap()
        let stepper = app.descendants(matching: .any)["groceries.amount.stepper"]
        checkpoint(app, "amount sheet")
        XCTAssertTrue(stepper.waitForExistence(timeout: 5), "Tapping a row should open its amount.")
        // Design pass (8): a sheet that only closes has the shared ✕.
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(stepper.waitForNonExistence(timeout: 5), "The ✕ should close the amount sheet.")

        // Shop mode: big rows, tick one, Done puts it At home. "Shop" sits beside the To buy / At home switch.
        let shopMode = app.buttons["groceries.shopMode"]
        checkpoint(app, "shop mode button")
        XCTAssertTrue(shopMode.waitForExistence(timeout: 5), "To buy should offer shop mode.")
        shopMode.tap()
        let firstRow = app.buttons.matching(identifier: "shop.row").firstMatch
        checkpoint(app, "shop mode rows")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5), "Shop mode should list what's to buy.")
        settle()
        snap(app, "59-groceries-shop")
        let name = firstRow.label
        let progress = app.staticTexts["shop.progress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        // Earlier tests on the shard may have left ticks, so compare with what was in the basket before.
        let inBasket = { Int(progress.label.prefix { $0.isNumber }) ?? -1 }
        let before = inBasket()
        firstRow.tap()
        dismissBadgeSheet(app)
        let deadline = Date().addingTimeInterval(5)
        while inBasket() != before + 1 && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertEqual(inBasket(), before + 1, "Ticking a row should put it in the basket: \(progress.label)")
        let done = app.buttons["shop.done"]
        // Scrolled to the end, the last row sits clear of the Done bar, so it can be read and ticked.
        let rows = app.buttons.matching(identifier: "shop.row")
        scrollToEnd(app.scrollViews.firstMatch, rows: rows)
        settle()
        snap(app, "59b-groceries-shop-end")
        // The list stops above Done, so no row can sit under the button (one did in Screenshots 51796314877, cause
        // unconfirmed).
        let list = app.scrollViews.firstMatch
        XCTAssertLessThanOrEqual(list.frame.maxY, done.frame.minY + 1,
                                 "The list should end above Done: \(list.frame) vs \(done.frame)")
        let lastRow = rows.element(boundBy: rows.count - 1)
        XCTAssertLessThanOrEqual(lastRow.frame.maxY, done.frame.minY + 1,
                                 "Done should not cover the last row (\(lastRow.label)): \(lastRow.frame) vs \(done.frame)")
        checkpoint(app, "shop done")
        done.tap()
        dismissBadgeSheet(app)
        XCTAssertTrue(done.waitForNonExistence(timeout: 5), "Done should close shop mode.")
        // At home is a lazy list that earlier tests may have filled, so ask its search rather than scroll for the row.
        app.buttons["At home"].tap()
        let search = app.textFields["groceries.search"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText(name)
        checkpoint(app, "put away at home")
        // 15 s: At home's search results take ~5 s to appear on CI runners — the green 12-06 nightly (47601137962)
        // passed only on the final check after its 5 s wait, and 12-07 (47739479455) missed it by a poll.
        XCTAssertTrue(app.buttons["Already in kitchen"].firstMatch.waitForExistence(timeout: 15),
                      "What was ticked in the shop should be At home: \(name)")
    }

    /// Groceries writes itself, slice 4: something the plan counts on has been At home three weeks
    /// (`-seed-still-got`), so To buy asks "Still got the …?"; "No, add it" settles that question in one tap.
    @MainActor
    func testZZZZZGroceriesStillGot() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedTonightPlan, .seedStillGot)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Groceries", shot: nil)
        let toBuy = app.buttons["To buy"]
        if toBuy.waitForExistence(timeout: 5) { toBuy.tap() }
        // One card at a time, the plan's first: put it off so the question shows.
        let notNow = app.buttons["groceries.fromPlan.notNow"]
        checkpoint(app, "plan card first")
        if notNow.waitForExistence(timeout: 5) { notNow.tap() }
        let no = app.buttons["groceries.stillGot.no"]
        checkpoint(app, "still got question")
        XCTAssertTrue(no.waitForExistence(timeout: 10), "Groceries should ask about an old perishable the plan needs.")
        let question = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH 'Still got the'")).firstMatch
        XCTAssertTrue(question.waitForExistence(timeout: 5), "The card should say what it's asking about.")
        let asked = question.label
        settle()
        snap(app, "60-groceries-still-got")
        no.tap()
        dismissBadgeSheet(app)
        let same = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", asked)).firstMatch
        checkpoint(app, "still got answered")
        XCTAssertTrue(same.waitForNonExistence(timeout: 5), "Answering should settle that question: \(asked)")
    }

    /// A store with nothing to buy still asks To buy's questions: the plan's card, then "Still got the …?" above
    /// "Nothing to buy at …"; answering puts the food on that store's list. Ends with its own stores and items gone.
    @MainActor
    func testZZZZZGroceriesCardsAtAnEmptyStore() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedTonightPlan, .seedStillGot)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Groceries", shot: nil)
        let toBuy = app.buttons["To buy"]
        if toBuy.waitForExistence(timeout: 5) { toBuy.tap() }
        // Items an earlier test left have no store, so they would show at every store.
        clearAllGroceries(app)

        let full = "UITest Tesco", empty = "UITest Lidl"
        openStoresSheet(app)
        let addField = app.textFields["stores.add"]
        for name in [full, empty] where !app.buttons[name].exists {
            addField.tap()
            addField.typeText("\(name)\n")
            XCTAssertTrue(app.buttons[name].waitForExistence(timeout: 5), "Return should add \(name).")
        }
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(addField.waitForNonExistence(timeout: 5), "The stores sheet should close with ✕.")

        // A typed item has no store and shows at every one, so set it to the full store: the other then has nothing.
        checkpoint(app, "pick the store with an item")
        app.buttons[full].tap()
        let item = "Stores test item"
        let field = app.textFields["groceries.search"]
        field.tap()
        field.typeText("\(item)\n")
        dismissBadgeSheet(app)
        XCTAssertTrue(app.staticTexts[item].waitForExistence(timeout: 5), "\(full) should list what was typed there.")
        app.buttons["Store options"].tap()
        let choose = app.buttons["Choose items for \(full)…"]
        checkpoint(app, "choose the store's items")
        XCTAssertTrue(choose.waitForExistence(timeout: 5), "The store's ⋯ should offer to choose its items.")
        choose.tap()
        let sheetBar = app.navigationBars["Buy at \(full)"]
        XCTAssertTrue(sheetBar.waitForExistence(timeout: 5), "Choosing items should open its sheet.")
        // The list behind has a tick with the same label, so look inside the sheet alone (found by its footer).
        let sheetList = app.collectionViews
            .containing(NSPredicate(format: "label BEGINSWITH 'Unticked items with no store'")).firstMatch
        let assign = sheetList.buttons[item]
        XCTAssertTrue(assign.waitForExistence(timeout: 5), "The sheet should list the item.")
        let assigned = sheetList.buttons.matching(NSPredicate(format: "label == %@ AND isSelected == true", item)).firstMatch
        assertVisibleChange(app, "Tapping sets the item to \(full)", .appears(assigned)) { assign.tap() }
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(sheetBar.waitForNonExistence(timeout: 5), "The store's sheet should close with ✕.")
        app.buttons[empty].tap()

        let add = app.buttons["groceries.fromPlan.add"]
        checkpoint(app, "plan card at an empty store")
        XCTAssertTrue(add.waitForExistence(timeout: 5), "A store with nothing to buy should still offer the plan's food.")
        XCTAssertFalse(app.staticTexts[item].exists, "\(empty) should not list \(full)'s item.")
        settle()
        snap(app, "58b-groceries-empty-store-plan")

        let nothing = app.staticTexts["Nothing to buy at \(empty)"]
        assertVisibleChange(app, "Not now brings back the store's message", .disappears(add), .appears(nothing)) {
            app.buttons["groceries.fromPlan.notNow"].tap()
        }
        let no = app.buttons["groceries.stillGot.no"]
        checkpoint(app, "still got at an empty store")
        XCTAssertTrue(no.waitForExistence(timeout: 5), "A store with nothing to buy should still ask about old food.")
        settle()
        snap(app, "60b-groceries-empty-store-still-got")
        let row = app.staticTexts.matching(identifier: "groceries.row.name").firstMatch
        assertVisibleChange(app, "No, add it lists the food at the store", .disappears(nothing), .appears(row)) { no.tap() }
        dismissBadgeSheet(app)

        // Leave the shared simulator on All, without this test's stores and items.
        app.buttons["All"].firstMatch.tap()
        openStoresSheet(app)
        for name in [full, empty] {
            app.buttons["Delete \(name)"].tap()
            let confirm = app.buttons["Delete"].firstMatch
            XCTAssertTrue(confirm.waitForExistence(timeout: 5), "The delete button should ask to confirm.")
            assertVisibleChange(app, "Delete removes store \(name)", .disappears(app.buttons[name])) { confirm.tap() }
        }
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(addField.waitForNonExistence(timeout: 5), "The stores sheet should close with ✕.")
        clearAllGroceries(app)
    }

    /// Groceries › ⋯ › Stores.
    @MainActor
    private func openStoresSheet(_ app: XCUIApplication) {
        checkpoint(app, "open stores")
        app.buttons["groceries.more"].tap()
        let stores = app.buttons["Stores"]
        XCTAssertTrue(stores.waitForExistence(timeout: 5), "To buy's menu should offer Stores.")
        stores.tap()
        XCTAssertTrue(app.textFields["stores.add"].waitForExistence(timeout: 5), "Stores should open with its add field.")
    }

    /// Clears To buy whatever shows: `clearGroceries` stops at the plan's card, which can sit above a full list.
    @MainActor
    private func clearAllGroceries(_ app: XCUIApplication) {
        let confirm = askToClearGroceries(app)
        assertVisibleChange(app, "Clear all items closes its question", .disappears(confirm)) { confirm.tap() }
        XCTAssertTrue(app.staticTexts.matching(identifier: "groceries.row.name").firstMatch.waitForNonExistence(timeout: 5),
                      "Clearing should leave no items.")
    }

    /// App Store frames 1–6 (`docs/APP-STORE.md` › Screenshots); 2–6 from `-seed-showcase`: a full week of varied
    /// dinners, the list the plan writes with two ticked, five rated cooks. Sorts last, and runs only
    /// in the Screenshots workflow (`SCREENSHOT_DIR` set): the seed replaces a week of plans and the grocery list,
    /// which Build & Test's UI shards share with other tests.
    @MainActor
    func testZZZZZZShowcaseFrames() {
        guard ProcessInfo.processInfo.environment["SCREENSHOT_DIR"]?.isEmpty == false else { return }
        let app = XCUIApplication()
        // Timer alerts off (argument domain, not saved): frame 5's timer would otherwise ask for notifications and,
        // once denied, show the "Notifications are off" card above it. A plist Bool: "NO" arrives as a String, which
        // `CookingTimers`' `as? Bool` reads as unset (on) — run 49375144183 still showed the prompt.
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedShowcase) + ["-timerNotifications", "<false/>"]
        app.launch()
        XCTAssertTrue(mainTab(app, "Discover").waitForExistence(timeout: 15), "App should reach the main tabs.")
        // Five cooks and a planned week can unlock badges whose sheets would cover the shots.
        dismissBadgeSheet(app)
        let tonight = "Thai Green Curry Chicken"

        tab(app, "Discover", shot: nil)
        // The one-time "Tailor your suggestions" card would sit above tonight's line.
        let notNow = app.buttons["foodPreferences.card.dismiss"]
        if notNow.waitForExistence(timeout: 3) { notNow.tap() }
        let line = app.descendants(matching: .any).matching(identifier: "discover.tonight").firstMatch
        checkpoint(app, "showcase tonight line")
        XCTAssertTrue(line.waitForExistence(timeout: 10), "Discover should show tonight's planned dinner.")
        XCTAssertTrue(line.label.contains(tonight), "Tonight should be the showcase's first dinner: \(line.label)")
        settle()
        snap(app, "appstore-2-discover")

        tab(app, "Plan", shot: nil)
        let planned = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", tonight)).firstMatch
        checkpoint(app, "showcase plan")
        XCTAssertTrue(planned.waitForExistence(timeout: 10), "Plan should lead with tonight's showcase dinner.")
        // Every day on screen has its dinner and nothing an earlier test left, whatever weekday the frame is taken.
        for index in 0..<7 {
            let day = app.buttons["plan.day.\(index)"].label
            XCTAssertTrue(day.hasSuffix(", dinner planned"), "Day \(index) should have a dinner alone: \(day)")
        }
        settle()
        snap(app, "appstore-3-plan")

        tab(app, "Groceries", shot: nil)
        let toBuy = app.buttons["To buy"]
        if toBuy.waitForExistence(timeout: 5) { toBuy.tap() }
        // An old perishable At home (left by the use-soon tests) can bring up "Still got …?" above the list.
        let later = app.buttons["groceries.stillGot.later"]
        for _ in 0..<3 where later.waitForExistence(timeout: 2) { later.tap() }
        XCTAssertFalse(app.buttons["groceries.fromPlan.add"].exists, "The list should already hold the whole plan.")
        let row = app.staticTexts.matching(identifier: "groceries.row.name").firstMatch
        checkpoint(app, "showcase groceries")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Groceries should list the showcase dinners' ingredients.")
        settle()
        snap(app, "appstore-4-groceries")

        dismissBadgeSheet(app)
        openProfile(app)
        let pages = app.descendants(matching: .any).matching(identifier: "cookbook.pages").firstMatch
        checkpoint(app, "showcase cookbook")
        XCTAssertTrue(pages.waitForExistence(timeout: 10), "The showcase cooks should fill My Cookbook.")
        // Latest first, and only the showcase's cooks: earlier tests' cooks are cleared by the seed.
        let firstPages = app.buttons.matching(identifier: "cookbook.page")
        XCTAssertEqual(firstPages.element(boundBy: 0).label, "Chicken Pad Thai", "The latest cook should lead.")
        XCTAssertEqual(firstPages.element(boundBy: 1).label, "Lemon Drizzle Cake", "Only showcase cooks should show.")
        // `ShowcaseSeed.cookName`.
        XCTAssertEqual(app.staticTexts["me.name"].label, "Maya", "Profile should carry the showcase cook's name.")
        settle()
        snap(app, "appstore-6-cookbook")

        // Frame 5 last, so its running timer can't show on the other frames: tonight's Cook → "Step 5 of 8" (the
        // simmer, `ShowcaseSeed.cookingFrameStep`) with its timer started. Each launch opens cooking mode on the
        // ingredient list (resume memory is per session; `-ui-testing` clears saved timers).
        dismissBadgeSheet(app)
        tab(app, "Discover", shot: nil)
        let cook = app.buttons["discover.tonight.cook"]
        checkpoint(app, "showcase cook")
        XCTAssertTrue(cook.waitForExistence(timeout: 10), "Tonight's line should offer Cook.")
        cook.tap()
        XCTAssertTrue(app.buttons["cooking.done"].waitForExistence(timeout: 10), "Cook should open cooking mode.")
        let frameStep = "Step 5 of 8"
        let position = app.descendants(matching: .any).matching(identifier: "cooking.progress").firstMatch
        XCTAssertTrue(position.waitForExistence(timeout: 5), "Cooking mode should show its position.")
        // Step 0, the ingredient checklist: on iPad it should share the steps' large type (CookingModeLayout).
        settle(1)
        snap(app, "66-cooking-checklist")
        for _ in 0..<8 where position.value as? String != frameStep {
            checkpoint(app, "showcase step \(position.value as? String ?? "")")
            app.buttons["cooking.next"].tap()
            settle(1)
        }
        XCTAssertEqual(position.value as? String, frameStep, "Frame 5 should be the simmer step.")
        let startTimer = app.buttons["cooking.startTimer"]
        XCTAssertTrue(startTimer.waitForExistence(timeout: 3), "The simmer step should offer a timer.")
        checkpoint(app, "showcase start timer")
        startTimer.tap()
        let pill = app.descendants(matching: .any).matching(identifier: "cooking.timer").firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 3), "The started timer should show as a pill.")
        settle(2)
        // Timer alerts are off for this launch, so no permission prompt and no "Notifications are off" card.
        XCTAssertFalse(app.descendants(matching: .any)["notificationsOff.note"].exists,
                       "Nothing should sit above the timer in frame 5.")
        let prompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        XCTAssertFalse(prompt.exists, "No notification prompt should cover frame 5.")
        snap(app, "appstore-5-cooking")

        // Frame 1 on a fresh launch (no timer running): paste a link, it opens as a clean recipe ready to save.
        // `-import-fixture` answers any link with a local blog page (`ShowcaseImportFixture`); nothing is saved, so
        // the other frames and later runs never see it.
        app.terminate()
        app.launchArguments += LaunchArgument.list(.importFixture)
        app.launch()
        XCTAssertTrue(mainTab(app, "Discover").waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Recipes", shot: nil)
        let add = app.buttons["recipes.add"]
        checkpoint(app, "showcase add")
        XCTAssertTrue(add.waitForExistence(timeout: 5), "Recipes should offer +.")
        add.tap()
        let field = addInput(in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 5), "The + sheet should lead with the paste box.")
        field.tap()
        field.typeText("https://www.example.com/recipes/weeknight-lasagne")
        checkpoint(app, "showcase paste link")
        app.buttons["add.continue"].tap()
        // `continueAfterFailure` is on and Screenshots publishes even on failure, so a broken import (error card,
        // "Reading…", banner) must not be snapped over the good frame: every check gates the snap.
        let name = app.buttons["draft.name"]
        guard name.waitForExistence(timeout: 10) else {
            return XCTFail("The link should open as a recipe ready to check and save.")
        }
        dismissBadgeSheet(app)
        let checks: [(Bool, String)] = [
            (name.label.contains("Weeknight Lasagne"), "The draft should carry the page's name: \(name.label)"),
            (app.buttons["draft.photo"].label == "Change photo", "The page's picture should come with it."),
            (!app.descendants(matching: .any)["import.lowConfidenceBanner"].exists,
             "A clean page shouldn't warn that it was read poorly."),
            (app.buttons["draft.save"].exists, "Save should be pinned under the recipe.")
        ]
        let failed = checks.filter { !$0.0 }
        guard failed.isEmpty else { return failed.forEach { XCTFail($0.1) } }
        settle()
        snap(app, "appstore-1-import")
    }

    /// Me's hero above My Cookbook: one page (the cook testZCaptureMadeIt just recorded), then many (`-seed-cookbook`).
    /// The empty cookbook is 17-me on a fresh simulator. Named to sort after testZCaptureMadeIt for the same reason.
    @MainActor
    func testZZCaptureCookbook() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        openProfile(app)
        let pages = app.descendants(matching: .any).matching(identifier: "cookbook.pages").firstMatch
        if pages.waitForExistence(timeout: 5) {
            settle()
            snap(app, "42-cookbook-one")
        }
        app.terminate()

        app.launchArguments += LaunchArgument.list(.seedCookbook)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        // The seeded cooks can unlock a badge once the library loads; it waits while You is up, so clear it first.
        dismissBadgeSheet(app)
        openProfile(app)
        XCTAssertTrue(pages.waitForExistence(timeout: 10), "Cooked recipes should fill My Cookbook.")
        settle()
        snap(app, "43-cookbook-many")
        // Profile's stats row sits above the cookbook: with cooks recorded, it counts them.
        let stats = app.descendants(matching: .any).matching(identifier: "profile.stats").firstMatch
        XCTAssertTrue(stats.waitForExistence(timeout: 5), "Profile's stats row should count the cooks.")
        let value = stats.label
        // The seeded cooks are a week apart up to this week, so the streak is above zero ("0 …" is never shown).
        XCTAssertNotNil(value.range(of: #"[1-9]\d* weeks? in a row"#, options: .regularExpression),
                        "Profile's stats row should count the seeded weeks: \(value)")
        XCTAssertTrue(app.staticTexts["me.cookingSince"].exists, "With cooks recorded the header says since when.")
        // Cooking counts live once, in Profile's stats row (Screen rule 4): not again under the cookbook's title.
        XCTAssertFalse(app.staticTexts["cookbook.headline"].exists, "My Cookbook shouldn't repeat the cook count.")
        // Badges sit on Profile once, as medals (Welcome Aboard at least), not as a separate row.
        let medal = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'profile.medal.'")).firstMatch
        XCTAssertTrue(medal.exists, "Profile should show the latest badges as medals.")
        // Profile shows small photo cards; See all opens every page full size, each with its share button.
        let seeAll = app.buttons["cookbook.seeAll"]
        XCTAssertTrue(seeAll.waitForExistence(timeout: 5), "My Cookbook should offer See all.")
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "cookbook.page").firstMatch.exists,
                      "Profile should show the cookbook's photo cards.")
        checkpoint(app, "cookbook see all")
        seeAll.tap()
        XCTAssertTrue(app.navigationBars["My Cookbook"].waitForExistence(timeout: 5), "See all should open My Cookbook.")
        settle()
        snap(app, "45-cookbook-all")
        // A page shares as a picture: the share button on the page opens a preview of exactly what gets sent.
        let share = app.buttons["cookbook.page.share"].firstMatch
        checkpoint(app, "cookbook share button")
        XCTAssertTrue(share.waitForExistence(timeout: 5), "Each cookbook page should have a share button.")
        share.tap()
        let preview = app.descendants(matching: .any).matching(identifier: "cookbook.share.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "Sharing a page should show the picture that gets sent.")
        XCTAssertTrue(app.buttons["cookbook.share.send"].exists, "The share preview should offer Share.")
        settle()
        snap(app, "44-cookbook-share")
        app.buttons["sheet.close"].firstMatch.tap()
        XCTAssertTrue(preview.waitForNonExistence(timeout: 5), "The ✕ should close the share preview.")
        checkpoint(app, "back to Profile from My Cookbook")
        app.navigationBars.buttons.firstMatch.tap()
        // A card opens its recipe, to cook it again.
        let cookbookCard = app.descendants(matching: .any).matching(identifier: "cookbook.page").firstMatch
        XCTAssertTrue(cookbookCard.waitForExistence(timeout: 5), "Back on Profile, the cookbook cards should show.")
        cookbookCard.tap()
        XCTAssertTrue(app.buttons["Start cooking mode"].waitForExistence(timeout: 10),
                      "Tapping a cookbook page should open the recipe.")

        // Below the cookbook: "Your taste" from the seeded cooks; a trait row opens the recipes behind it.
        checkpoint(app, "back to Me for taste")
        app.navigationBars.buttons.firstMatch.tap()
        let card = app.descendants(matching: .any).matching(identifier: "taste.card").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "Cooked meals should show Your taste on Me.")
        // Scroll until the card's bottom clears the tab bar, so the shot shows the whole card (hittable alone
        // stops as soon as the card's top edge peeks in).
        let tabBarTop = app.tabBars.firstMatch.frame.minY
        for _ in 0..<6 where card.frame.maxY > tabBarTop { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(app.staticTexts["taste.headline"].exists, "Your taste should say what the cook leans towards.")
        // Bars only, the top three, and never an empty 0% row.
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'taste.row.'"))
        XCTAssertTrue((1...3).contains(rows.count), "Your taste should show one to three bars, not \(rows.count).")
        XCTAssertFalse(rows.allElementsBoundByIndex.contains { ($0.value as? String ?? "").hasPrefix("0 percent") },
                       "Your taste shouldn't show a 0% row.")
        settle()
        snap(app, "48-me-taste")
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'taste.row.'")).firstMatch
        checkpoint(app, "taste row")
        XCTAssertTrue(row.waitForExistence(timeout: 5), "A trait the cook has cooked should open its recipes.")
        // "taste.row.spicy" → the list is titled "Spicy", so the row opened its own trait.
        let trait = row.identifier.replacingOccurrences(of: "taste.row.", with: "").capitalized
        row.tap()
        XCTAssertTrue(app.navigationBars[trait].waitForExistence(timeout: 10),
                      "The \(trait) row should open the \(trait) recipes.")
        XCTAssertTrue(app.buttons["recipe.row"].firstMatch.waitForExistence(timeout: 5),
                      "A taste row should list the recipes behind it.")
        settle()
        snap(app, "48a-me-taste-recipes")

        // Below Your taste: Milestones from the seeded cooks (a week apart) — the latest three, no badges (they're
        // the medals); See all opens every milestone, back to the first cook.
        checkpoint(app, "back to Me for milestones")
        app.navigationBars.buttons.firstMatch.tap()
        let story = app.descendants(matching: .any).matching(identifier: "story.card").firstMatch
        let firstCook = app.descendants(matching: .any).matching(identifier: "story.row.first-cook").firstMatch
        let tabTop = app.tabBars.firstMatch.frame.minY
        for _ in 0..<6 where !story.exists || story.frame.maxY > tabTop { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(story.waitForExistence(timeout: 5), "Cooked meals should show Milestones on Profile.")
        XCTAssertFalse(app.descendants(matching: .any)
                        .matching(NSPredicate(format: "identifier BEGINSWITH 'story.row.badge'")).firstMatch.exists,
                       "Milestones shouldn't repeat badges.")
        // Food preferences comes last, under Milestones.
        let preferences = app.buttons["you.foodPreferences"]
        XCTAssertTrue(preferences.exists, "Profile should end with Food preferences.")
        XCTAssertGreaterThan(preferences.frame.minY, story.frame.maxY, "Food preferences should sit under Milestones.")
        settle()
        snap(app, "49a-me-milestones")
        let showAll = app.buttons["story.showAll"]
        checkpoint(app, "milestones see all")
        if showAll.exists {
            showAll.tap()
            XCTAssertTrue(app.navigationBars["Milestones"].waitForExistence(timeout: 5),
                          "See all should open every milestone.")
        }
        for _ in 0..<8 where !firstCook.exists || firstCook.frame.maxY > tabTop { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(firstCook.exists, "Milestones should go back to the first cook.")
        settle()
        snap(app, "49-me-story")

        // Food preferences: one-tap common dislikes above the typed field (owner #29).
        checkpoint(app, "back to Me for food preferences")
        if app.navigationBars["Milestones"].exists { app.navigationBars.buttons.firstMatch.tap() }
        for _ in 0..<6 where !preferences.isHittable { app.swipeUp(velocity: .slow) }
        preferences.tap()
        XCTAssertTrue(app.navigationBars["Food preferences"].waitForExistence(timeout: 5),
                      "The Food preferences row should open its screen.")
        // A grid's first row once never reached accessibility (drawn but unfindable, Build & Test 49272649002).
        XCTAssertTrue(app.buttons["foodPreferences.diet.vegetarian"].waitForExistence(timeout: 5),
                      "The first diet chip should be reachable by VoiceOver.")
        let mushrooms = app.buttons["foodPreferences.dislike.mushrooms"]
        let field = app.textFields["foodPreferences.dislikeField"]
        // Short held drags (a third of the screen, no fling) stop with the chips and the field both on screen.
        let window = app.windows.firstMatch
        for _ in 0..<10 where !(mushrooms.isHittable && field.isHittable) {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)),
                       withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTAssertTrue(mushrooms.isHittable, "Food preferences should offer common dislikes.")
        checkpoint(app, "tap a common dislike")
        mushrooms.tap()
        XCTAssertTrue(mushrooms.isSelected, "A tapped dislike chip should show as chosen.")
        settle()
        snap(app, "49b-food-preferences")

        // Discover's chip says what the preferences hide and opens them (owner #30).
        checkpoint(app, "Discover with a dislike")
        tab(app, "Discover", shot: nil)
        let chip = app.buttons["foodPreferences.chip"]
        for _ in 0..<4 where !chip.waitForExistence(timeout: 2) { app.swipeDown(velocity: .fast) }
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "Discover's chip should say how many recipes are hidden.")
        XCTAssertTrue(chip.label.contains("hidden"), "The chip should count the hidden recipes: \(chip.label)")
        snap(app, "49c-discover-hidden-chip")
        chip.tap()
        XCTAssertTrue(app.buttons["discover.hidden.row"].firstMatch.waitForExistence(timeout: 5),
                      "The chip should list the hidden recipes.")
        settle()
        snap(app, "49d-discover-hidden")
    }

    /// The Settings tab, scrolled past the profile until the settings' first row clears the tab bar.
    @MainActor
    private func openSettings(_ app: XCUIApplication) {
        openSettingsTab(app)
        checkpoint(app, "Settings tab before its rows")
        let first = app.staticTexts["Appearance & theme"].firstMatch
        let tabTop = app.tabBars.firstMatch.frame.minY
        for _ in 0..<8 where !(first.exists && first.isHittable && first.frame.maxY < tabTop) { app.swipeUp() }
        XCTAssertTrue(first.isHittable, "The Settings tab should list the settings under the profile.")
        settle()
    }

    @MainActor
    private func tab(_ app: XCUIApplication, _ name: String, shot: String?) {
        let button = mainTab(app, name)
        guard button.waitForExistence(timeout: 5) else { return }
        button.tap()
        settle()
        if let shot { snap(app, shot) }
    }

    /// Plan my week shows while the shown week has an empty night ahead; earlier tests (and runs on a reused simulator)
    /// can fill them, so step "›" up to four times, as a cook would. True once the button is there and can be tapped.
    @MainActor
    private func reachPlanMyWeek(_ app: XCUIApplication) -> Bool {
        let open = app.buttons["plan.planMyWeek"]
        let next = app.buttons["plan.next"]
        for _ in 0..<4 where !open.waitForExistence(timeout: 3) {
            guard next.exists else { return false }
            checkpoint(app, "next week")
            next.tap()
            settle(0.5)
        }
        guard open.waitForExistence(timeout: 3) else { return false }
        // It waits, disabled, while the recipes load.
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isEnabled == true"), object: open)
        return XCTWaiter().wait(for: [enabled], timeout: 10) == .completed
    }

    /// Shop mode at the end of a list many screens long (the showcase week): the last row sits clear of Done. A short
    /// list never scrolls, so `testZZZZGroceriesFromPlan` run alone can't see this.
    @MainActor
    func testZZZZZZZShopModeEndsAboveDone() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedShowcase)
        app.launch()
        XCTAssertTrue(mainTab(app, "Discover").waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        tab(app, "Groceries", shot: nil)
        let toBuy = app.buttons["To buy"]
        if toBuy.waitForExistence(timeout: 5) { toBuy.tap() }
        let shopMode = app.buttons["groceries.shopMode"]
        checkpoint(app, "shop mode button, long list")
        XCTAssertTrue(shopMode.waitForExistence(timeout: 10), "To buy should offer shop mode.")
        assertShopModeEndsAboveDone(app, openedBy: shopMode)
        snap(app, "59c-groceries-shop-long-end")
    }

    /// The scroll area holding `content` stops where the pinned button starts, so nothing shows behind the button.
    @MainActor
    private func assertContentEndsAbove(_ button: XCUIElement, around content: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(content.waitForExistence(timeout: 5), "The screen should show its content.")
        // The screen underneath a sheet has scroll views too, so take the one that holds this content.
        let holders = app.scrollViews.containing(NSPredicate(format: "identifier == %@", content.identifier))
        let scroll = holders.firstMatch
        XCTAssertTrue(scroll.exists, "\(content.identifier) should sit in a scroll view.")
        XCTAssertLessThanOrEqual(scroll.frame.maxY, button.frame.minY + 1,
                                 "\(button.label) should sit below the content: \(scroll.frame) vs \(button.frame)")
    }

    /// Swipes until the last row keeps both its name and its place: the name alone repeats while the list still moves.
    @MainActor
    private func scrollToEnd(_ list: XCUIElement, rows: XCUIElementQuery) {
        var end = (label: "", bottom: CGFloat.zero)
        for _ in 0..<40 {
            list.swipeUp(velocity: .fast)
            let row = rows.element(boundBy: rows.count - 1)
            let now = (label: row.label, bottom: row.frame.maxY)
            if now == end { break }
            end = now
        }
    }

    /// Opens shop mode, ticks a row, scrolls to the end and checks the last row against Done.
    @MainActor
    private func assertShopModeEndsAboveDone(_ app: XCUIApplication, openedBy shopMode: XCUIElement) {
        shopMode.tap()
        let rows = app.buttons.matching(identifier: "shop.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10), "Shop mode should list what's to buy.")
        settle()
        let first = rows.firstMatch.label
        rows.firstMatch.tap()
        dismissBadgeSheet(app)
        let list = app.scrollViews.firstMatch
        let done = app.buttons["shop.done"]
        scrollToEnd(list, rows: rows)
        settle()
        let last = rows.element(boundBy: rows.count - 1)
        XCTAssertNotEqual(rows.firstMatch.label, first, "The list should be long enough to scroll its first row away.")
        XCTAssertLessThanOrEqual(last.frame.maxY, done.frame.minY + 1,
                                 "Done should not cover the last row (\(last.label)): \(last.frame) vs \(done.frame)")
    }

    /// Empties To buy through its own menu (More options › Clear groceries › Clear all items) unless the plan's card
    /// or the empty list already shows. Once empty, the plan's card takes the empty message's place.
    @MainActor
    private func clearGroceries(_ app: XCUIApplication) {
        if app.buttons["groceries.fromPlan.add"].waitForExistence(timeout: 3)
            || app.staticTexts["Your groceries list is empty"].exists
            || app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Nothing to buy at'")).firstMatch.exists { return }
        let confirm = askToClearGroceries(app)
        // F3: the list empties — the plan's card, the empty message or a store's "Nothing to buy at …" takes its place.
        let emptied = app.descendants(matching: .any).matching(NSPredicate(format:
            "identifier == 'groceries.fromPlan.add' OR label == 'Your groceries list is empty' OR label BEGINSWITH 'Nothing to buy at'"
        )).firstMatch
        assertVisibleChange(app, "Clear all items empties To buy", .disappears(confirm), .appears(emptied)) {
            confirm.tap()
        }
    }

    /// To buy's ⋯ › Clear groceries; returns the question's "Clear all items" button, on screen.
    @MainActor
    private func askToClearGroceries(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["groceries.more"].tap()
        let clear = app.buttons["Clear groceries"]
        checkpoint(app, "clear groceries")
        XCTAssertTrue(clear.waitForExistence(timeout: 5), "To buy's menu should offer Clear groceries.")
        clear.tap()
        let confirm = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Clear all items'")).firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Clearing should ask to confirm.")
        return confirm
    }

    /// Lets images load and any toast fade before the shot.
    private func settle(_ seconds: TimeInterval = 1.5) {
        _ = XCTWaiter().wait(for: [XCTestExpectation(description: "settle")], timeout: seconds)
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        if let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty {
            let url = URL(fileURLWithPath: dir).appendingPathComponent("\(name).png")
            try? screenshot.pngRepresentation.write(to: url)
        }
    }
}
