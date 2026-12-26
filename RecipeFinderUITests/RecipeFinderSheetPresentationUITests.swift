import XCTest

/// Regression guard: data-carrying sheets must open at the correct content on *first* present (`.sheet(item:)`),
/// not a stale full form — proven here via the recipe-detail cook-time editor opening focused on "Details".
/// Drives the real app because the defect is SwiftUI presentation timing that unit tests structurally can't exercise.
final class RecipeFinderSheetPresentationUITests: XCTestCase {

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Launches the app and waits for the main tab bar.
    @MainActor
    private func launchApp(_ extraArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting) + extraArguments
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
    /// coordinate tap. Not masking — a wrong tap (e.g. a real overlay) still fails the later assertions.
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

    /// Bug class A: the FIRST tap of the cook-time card must open the editor focused on "Details", not the full
    /// unfocused "Edit recipe" form. The old `.sheet(isPresented:)` + separate state rendered the full editor on
    /// first present; `.sheet(item:)` fixes it. This is the exact user-reported symptom.
    @MainActor
    func testCookTimeEditorOpensFocusedOnFirstPresent() {
        let app = launchApp()

        tapWhenReady(element(app, id: "recipe.row"), "Recipes home should list at least one recipe.")

        let timeCard = element(app, id: "recipe.card.time")
        XCTAssertTrue(timeCard.waitForExistence(timeout: 10), "Recipe detail should show the editable time card.")
        timeCard.tap()
        checkpoint(app, "after tapping cook time")

        XCTAssertTrue(app.navigationBars["Details"].waitForExistence(timeout: 5),
                      "First tap of cook time should open the editor focused on Details.")
        XCTAssertFalse(app.navigationBars["Edit recipe"].exists,
                       "First present must not show the full unfocused editor (the stale-first-render bug).")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Cook-time editor — focused Details on first open"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Tester feedback 1: cuisine is edited with the other facts (Details), shows as a chip under the title, and the
    /// chip opens the Recipes list filtered to that cuisine. Uses the seed's first row, so later shots may show it.
    @MainActor
    func testCuisineChipOpensRecipesFilteredToThatCuisine() {
        let app = launchApp()

        tapWhenReady(element(app, id: "recipe.row"), "Recipes home should list at least one recipe.")
        tapWhenReady(element(app, id: "recipe.card.time"), "Recipe detail should show the editable facts card.")
        XCTAssertTrue(app.navigationBars["Details"].waitForExistence(timeout: 5), "Facts card should open Details.")

        let field = app.textFields["wizard.cuisine"]
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Details should include the cuisine field.")
        for _ in 0..<3 where !field.isHittable { app.swipeUp() }
        tapWhenReady(field, "Cuisine field should be reachable.")
        // A rerun on the same simulator finds last run's cuisine saved; clear it rather than append.
        if let existing = field.value as? String, !existing.isEmpty, existing != field.placeholderValue {
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
        }
        field.typeText("American")
        checkpoint(app, "after typing cuisine")
        tapWhenReady(app.navigationBars["Details"].buttons["Update"], "Focused editor should offer Update.")

        let chip = app.buttons["recipe.cuisineChip"]
        tapWhenReady(chip, "Recipe should show its cuisine as a chip after saving.")
        checkpoint(app, "after tapping cuisine chip")

        XCTAssertTrue(chip.waitForNonExistence(timeout: 5), "The chip should leave the recipe for the Recipes list.")
        let activeFilter = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "American")).firstMatch
        XCTAssertTrue(activeFilter.waitForExistence(timeout: 5),
                      "Recipes should show the cuisine as an active filter.")
        XCTAssertTrue(element(app, id: "recipe.row").waitForExistence(timeout: 5),
                      "The filtered list should include the recipe just tagged.")
    }

    /// Kitchen you can find (owner 2026-11-17): the kitchen is one tap from Groceries, and the header field adds to it.
    @MainActor
    func testGroceriesReachesAtHomeInOneTap() {
        let app = launchApp()
        app.tabBars.buttons["Groceries"].tap()
        // A run that failed midway leaves its item on the shared simulator; clear it so this run starts clean.
        removeRow(app, named: "Saffron threads", timeout: 1)

        let atHome = app.buttons["At home"]
        tapWhenReady(atHome, "Groceries should offer an At home switch at the top.")
        checkpoint(app, "after tapping At home")
        XCTAssertTrue(element(app, id: "groceries.atHome").waitForExistence(timeout: 5),
                      "One tap on At home should show the kitchen.")
        removeRow(app, named: "Saffron threads", timeout: 1)

        // A name unique to this test, so a rerun on a shared simulator finds it already there rather than toggled off.
        let field = app.textFields["groceries.search"]
        tapWhenReady(field, "The header field should be there on At home.")
        // F2/F3: the new item is listed in the kitchen straight away, on the screen it was added from. Return alone is
        // timed: typed at machine speed, the keystrokes were still being handled when the clock started (first look
        // 1.4–2.6 s in jobs 151575156942, 151614852501), so typing waits for its "Add" suggestion first.
        field.typeText("Saffron threads")
        XCTAssertTrue(app.staticTexts["Add \"Saffron threads\""].waitForExistence(timeout: 5),
                      "Typing should offer to add the name as typed.")
        assertVisibleChange(app, "Return adds Saffron threads to the kitchen", .appears(app.staticTexts["Saffron threads"])) {
            field.typeText("\n")
        }
        checkpoint(app, "after adding to the kitchen")
        // The suggestions echo what was typed ("Add \"Saffron threads\""); they close only once the add went through.
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on At home should add the item and close the suggestions.")
        XCTAssertTrue(app.staticTexts["Saffron threads"].exists, "The new item should stay listed once the suggestions close.")

        tapWhenReady(app.buttons["To buy"], "The switch should lead back to the shopping list.")
        XCTAssertTrue(element(app, id: "groceries.atHome").waitForNonExistence(timeout: 5),
                      "To buy should show the shopping list, not the kitchen.")

        // Slice 2: a groceries item you already have is tagged "In kitchen", and the tag opens At home.
        tapWhenReady(field, "The header field should be there on To buy.")
        field.typeText("Saffron threads\n")
        checkpoint(app, "after adding the kitchen item to groceries")
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on To buy should add the item and close the suggestions.")
        let tag = app.buttons["groceries.inKitchen"].firstMatch
        // An earlier test in the same shard (Plan my week) can fill the list, leaving the new row below the fold.
        for _ in 0..<6 where !tag.exists { app.swipeUp() }
        tapWhenReady(tag, "An item that's also at home should carry an In kitchen tag.")
        checkpoint(app, "after tapping In kitchen")
        XCTAssertTrue(element(app, id: "groceries.atHome").waitForExistence(timeout: 5),
                      "The In kitchen tag should open At home.")

        // Leave the shared simulator as it was (later screenshots and Today read the kitchen and list).
        removeRow(app, named: "Saffron threads")
        checkpoint(app, "after removing the kitchen test item")
        tapWhenReady(app.buttons["To buy"], "The switch should lead back to the shopping list.")
        removeRow(app, named: "Saffron threads")
        checkpoint(app, "after removing the groceries test item")
    }

    /// F4: a Use soon row's Remove is a visible ⋯ › Remove, not swipe-only. `-seed-use-soon` re-adds the lemons
    /// (a tracked item three days out, so a plain row, not a "still good?" one) on every launch.
    @MainActor
    func testUseSoonRowRemovesWithoutASwipe() {
        let app = launchApp(LaunchArgument.list(.seedUseSoon))
        // Seeding kitchen items schedules expiry reminders, which asks for notification permission.
        let allowPrompt = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Don’t Allow"]
        if allowPrompt.waitForExistence(timeout: 5) { allowPrompt.tap() }
        dismissBadgeSheet(app)
        app.tabBars.buttons["Groceries"].tap()
        tapWhenReady(app.buttons["At home"], "Groceries should offer At home.")
        let lemons = app.buttons.matching(NSPredicate(format: "identifier == 'useBy.row' AND label CONTAINS 'Lemons'"))
            .firstMatch
        XCTAssertTrue(lemons.waitForExistence(timeout: 5), "Use soon should list the seeded lemons.")
        checkpoint(app, "Use soon with lemons")
        tapWhenReady(app.buttons["More for Lemons"], "A Use soon row should show its ⋯ menu (F4).")
        // At home's − quantity buttons are also read as "Remove" (identifier 'minus'), so leave them out.
        let removeAction = NSPredicate(format: "label == 'Remove' AND identifier != 'minus'")
        let remove = app.buttons.matching(removeAction).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "The row's menu should offer Remove.")
        assertVisibleChange(app, "Remove takes the lemons off Use soon", .disappears(lemons)) { remove.tap() }

        // The swipe twin still works: the spinach (due today) goes with a swipe.
        let spinach = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Spinach'")).firstMatch
        XCTAssertTrue(spinach.waitForExistence(timeout: 5), "Use soon should list the seeded spinach.")
        assertVisibleChange(app, "A swipe takes the spinach off Use soon", .disappears(spinach)) {
            spinach.swipeLeft()
            let swipeRemove = app.buttons.matching(removeAction).firstMatch
            if swipeRemove.waitForExistence(timeout: 2) { swipeRemove.tap() }
        }
        keepShot(app, "Use soon after removing the lemons")
    }

    /// F4 slice 2: a Groceries row's Pin (swipe-only until now) is in its ⋯ menu, and the ⋯ on a To buy row and an
    /// At home row is 44 × 44 pt to hit (Screen rule 2), named "More for <item>" so VoiceOver and this test find it.
    @MainActor
    func testGroceriesRowPinsWithoutASwipe() {
        let app = launchApp()
        app.tabBars.buttons["Groceries"].tap()
        // Not in the food catalog, so typing offers "Add …" (a catalog name such as Star Anise never does).
        let name = "Pin test crumble"
        // A run that failed midway leaves its item on the shared simulator; clear it so this run starts clean.
        removeRow(app, named: name, timeout: 1)
        let field = app.textFields["groceries.search"]
        tapWhenReady(field, "The header field should be there on To buy.")
        field.typeText(name)
        XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5),
                      "Typing should offer to add the name as typed.")
        field.typeText("\n")
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on To buy should add the item and close the suggestions.")

        let more = app.buttons["More for \(name)"]
        scrollClearOfTabBar(more, in: app)
        XCTAssertTrue(more.waitForExistence(timeout: 10), "A To buy row should show its ⋯ menu.")
        assertHitTarget(more, "To buy row ⋯")
        // Near the corner, outside the 18 × 36 glyph: the whole 44 pt square takes the tap, not only the dots.
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1)).tap()
        let pin = app.buttons["Pin"]
        XCTAssertTrue(pin.waitForExistence(timeout: 5), "The row's menu should offer Pin (F4).")
        pin.tap()
        checkpoint(app, "after pinning from the menu")
        tapWhenReady(more, "The ⋯ menu should still be there after pinning.")
        let unpin = app.buttons["Unpin"]
        XCTAssertTrue(unpin.waitForExistence(timeout: 5), "A pinned row's menu should offer Unpin.")
        unpin.tap()
        removeRow(app, named: name)

        // At home's rows (KitchenItemRow): the same ⋯, named and 44 pt.
        tapWhenReady(app.buttons["At home"], "Groceries should offer At home.")
        removeRow(app, named: name, timeout: 1)
        tapWhenReady(field, "The header field should be there on At home.")
        field.typeText(name)
        XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5),
                      "Typing should offer to add the name as typed.")
        field.typeText("\n")
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on At home should add the item and close the suggestions.")
        scrollClearOfTabBar(more, in: app)
        tapWhenReady(more, "An At home row should show a ⋯ named for its item.")
        assertHitTarget(more, "At home row ⋯")
        let row = app.staticTexts[name]
        let remove = app.buttons.matching(NSPredicate(format: "label == 'Remove' AND identifier != 'minus'")).firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "The At home row's menu should offer Remove.")
        assertVisibleChange(app, "Remove takes \(name) off At home", .disappears(row)) { remove.tap() }
        tapWhenReady(app.buttons["To buy"], "The switch should lead back to the shopping list.")
    }

    /// F4 slice 3: a planned dinner's Repeat weekly, reminders and Take off (long-press only until now) are in a
    /// visible 44 pt ⋯ named "More for <dish>", and Take off from it frees the night again.
    @MainActor
    func testPlannedDinnerMenuWithoutALongPress() {
        let app = launchApp()
        app.tabBars.buttons["Plan"].tap()

        // A free dinner ahead: step through the days (a week on every 7) until one offers Pick dinner.
        let add = app.buttons["plan.add.Dinner"]
        let next = app.buttons["plan.next"]
        for attempt in 0..<28 where !add.waitForExistence(timeout: 1) {
            if attempt > 0, attempt % 7 == 0, next.exists { next.tap() }
            let cell = app.buttons["plan.day.\(attempt % 7)"]
            if cell.exists { cell.tap() }
        }
        tapWhenReady(add, "A free day ahead should offer Pick dinner.")
        let pick = app.buttons.matching(identifier: "mealPicker.recipe").firstMatch
        tapWhenReady(pick, "Pick dinner should open the recipe picker.")
        dismissBadgeSheet(app)

        let more = app.buttons["plan.meal.Dinner.more"]
        scrollClearOfTabBar(more, in: app)
        XCTAssertTrue(more.waitForExistence(timeout: 10), "A planned dinner should show its ⋯ menu (F4).")
        assertHitTarget(more, "Planned dinner ⋯")
        XCTAssertTrue(more.label.hasPrefix("More for "), "VoiceOver should name the dish: \(more.label)")

        more.tap()
        let repeatWeekly = app.buttons["Repeat weekly"]
        XCTAssertTrue(repeatWeekly.waitForExistence(timeout: 5), "The dinner's menu should offer Repeat weekly.")
        XCTAssertTrue(app.buttons["Remind me…"].exists, "The dinner's menu should offer a reminder.")
        repeatWeekly.tap()
        dismissBadgeSheet(app)
        tapWhenReady(more, "The ⋯ should still be there after Repeat weekly.")
        let stop = app.buttons["Take off and stop repeating"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "A repeating dinner's menu should offer to take it off and stop.")
        assertVisibleChange(app, "Take off from the ⋯ frees the night", .appears(add)) { stop.tap() }

        // The slim rows under dinner: their ⋯ sits beside the row, so it opens the menu, not the recipe.
        let addBreakfast = app.buttons["plan.add.Breakfast"]
        if addBreakfast.exists {  // else an earlier test on this simulator already planned one
            addBreakfast.tap()
            tapWhenReady(app.buttons.matching(identifier: "mealPicker.recipe").firstMatch,
                         "Add breakfast should open the recipe picker.")
            dismissBadgeSheet(app)
        }
        let rowMore = app.buttons["plan.meal.Breakfast.more"]
        scrollClearOfTabBar(rowMore, in: app)
        tapWhenReady(rowMore, "A planned breakfast should show its ⋯ menu (F4).")
        assertHitTarget(rowMore, "Planned breakfast ⋯")
        XCTAssertTrue(app.buttons["Remind me…"].waitForExistence(timeout: 5), "The breakfast's menu should offer a reminder.")
        let takeOff = app.buttons["Take off the plan"]
        XCTAssertTrue(takeOff.exists, "The breakfast's menu should offer Take off.")
        assertVisibleChange(app, "Take off from the row ⋯ frees breakfast", .appears(addBreakfast)) { takeOff.tap() }
    }

    /// F4 / Swipes (2): the swipe twins of the ⋯ menus still work — a To buy row pins with a swipe right (VoiceOver
    /// then reads "pinned") and goes with a swipe left; an At home aisle row goes with a swipe left.
    @MainActor
    func testGroceriesRowSwipesPinAndDelete() {
        let app = launchApp()
        app.tabBars.buttons["Groceries"].tap()
        // Not in the food catalog, so typing offers "Add …".
        let name = "Swipe test crumble"
        // Earlier tests can leave a list longer than `scrollClearOfTabBar` reaches.
        emptyToBuy(app)
        let field = app.textFields["groceries.search"]
        tapWhenReady(field, "The header field should be there on To buy.")
        field.typeText(name)
        XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5),
                      "Typing should offer to add the name as typed.")
        field.typeText("\n")
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on To buy should add the item and close the suggestions.")

        // A new item can land below the fold of a lazy list: scroll its ⋯ (known by name) into reach first.
        let more = app.buttons["More for \(name)"]
        scrollClearOfTabBar(more, in: app)
        XCTAssertTrue(more.waitForExistence(timeout: 10), "The new item should be on To buy.")
        // The tick is the row's one VoiceOver stop, labelled with the name; its value says "pinned" once pinned.
        let named = NSPredicate(format: "label == %@", name)
        let row = app.descendants(matching: .any).matching(named).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The row should carry the item's name.")
        let pinnedTick = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@ AND value CONTAINS 'pinned'", name)).firstMatch
        XCTAssertFalse(pinnedTick.exists, "A new item should start unpinned.")
        checkpoint(app, "before the pin swipe")
        assertVisibleChange(app, "A swipe right pins \(name)", .appears(pinnedTick)) {
            // From mid-row, not the element: the tick (first `label == name` match) sits at the left edge, and a swipe
            // from there never revealed Pin on CI (dispatch 50014592403 shard 3).
            dragRow(of: more, in: app, from: 0.3, to: 0.9)
            // A full swipe may pin before the button shows.
            let pin = app.buttons["Pin"]
            if pin.waitForExistence(timeout: 2) { pin.tap() }
        }
        assertVisibleChange(app, "A swipe left deletes \(name) from To buy", .disappears(row)) {
            dragRow(of: more, in: app, from: 0.7, to: 0.1)
            let delete = app.buttons["Delete"]
            if delete.waitForExistence(timeout: 2) { delete.tap() }
        }

        tapWhenReady(app.buttons["At home"], "Groceries should offer At home.")
        removeRow(app, named: name, timeout: 1)
        tapWhenReady(field, "The header field should be there on At home.")
        field.typeText(name)
        XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5),
                      "Typing should offer to add the name as typed.")
        field.typeText("\n")
        XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                      "Return on At home should add the item and close the suggestions.")
        let homeRow = app.staticTexts[name]
        XCTAssertTrue(homeRow.waitForExistence(timeout: 10), "The new item should be on At home.")
        scrollClearOfTabBar(homeRow, in: app)
        checkpoint(app, "before the At home delete swipe")
        removeRow(app, named: name)
        tapWhenReady(app.buttons["To buy"], "The switch should lead back to the shopping list.")
    }

    /// F4 / Swipes (2): Profile › My Cookbook's strip of pages scrolls sideways with a swipe — the first page slides
    /// off to the left and a page that was off screen comes into view; two swipes right bring the first page back.
    @MainActor
    func testCookbookPagesSwipeSideways() {
        // Not `launchApp`: its Recipes tap can land under the Badge earned cover the seeded cooks raise.
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedCookbook)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        openProfile(app)
        dismissBadgeSheet(app)
        let strip = element(app, id: "cookbook.pages")
        XCTAssertTrue(strip.waitForExistence(timeout: 10), "Seeded cooks should fill My Cookbook.")
        scrollClearOfTabBar(strip, in: app)
        let pages = app.buttons.matching(identifier: "cookbook.page")
        XCTAssertTrue(pages.firstMatch.waitForExistence(timeout: 5), "My Cookbook should show its pages.")
        let firstName = pages.firstMatch.label
        let before = fullyOnScreen(pages, in: app)
        XCTAssertTrue(before.contains(firstName), "The newest page should start fully on screen: \(before)")
        checkpoint(app, "before the cookbook swipe")
        strip.swipeLeft()
        strip.swipeLeft()
        let after = settledPages(pages, in: app)
        XCTAssertFalse(after.contains(firstName), "Swiping left should slide the newest page off: \(after)")
        XCTAssertFalse(after.subtracting(before).isEmpty,
                       "Swiping left should bring a page into view that wasn't before: \(before) → \(after)")
        strip.swipeRight()
        strip.swipeRight()
        let back = settledPages(pages, in: app)
        XCTAssertTrue(back.contains(firstName), "Swiping right should bring the newest page back: \(back)")
    }

    /// A fling keeps decelerating (and bounces at the ends) after the swipe returns, and a lazy stack swaps pages in and
    /// out as it goes: wait until every loaded page holds the same position on two reads 0.3 s apart (≤ 6 s), then
    /// return the pages wholly on screen.
    @MainActor
    private func settledPages(_ pages: XCUIElementQuery, in app: XCUIApplication) -> Set<String> {
        func positions() -> [String: CGFloat] {
            Dictionary(pages.allElementsBoundByIndex.filter(\.exists).map { ($0.label, $0.frame.minX) },
                       uniquingKeysWith: { first, _ in first })
        }
        var last = positions()
        for _ in 0..<20 {
            Thread.sleep(forTimeInterval: 0.3)
            let now = positions()
            if now == last { break }
            last = now
        }
        return fullyOnScreen(pages, in: app)
    }

    /// A quick horizontal drag across the row holding `anchor` (its ⋯), between fractions of the window's width, so the
    /// swipe starts mid-row whatever element sits there.
    @MainActor
    private func dragRow(of anchor: XCUIElement, in app: XCUIApplication, from start: CGFloat, to end: CGFloat) {
        let window = app.windows.firstMatch.frame
        let y = anchor.frame.midY
        let origin = app.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(CGVector(dx: window.width * start, dy: y))
            .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: window.width * end, dy: y)),
                   withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Labels of the pages wholly inside the window's width (a page half off either side doesn't count).
    @MainActor
    private func fullyOnScreen(_ pages: XCUIElementQuery, in app: XCUIApplication) -> Set<String> {
        let window = app.windows.firstMatch.frame
        return Set(pages.allElementsBoundByIndex
            .filter { $0.exists && $0.frame.minX >= window.minX && $0.frame.maxX <= window.maxX }
            .map(\.label))
    }

    /// Drags in short, held steps until `element` is hittable and above the tab bar: a flick can throw a row past the top, and a lazy list
    /// keeps a row under the tab bar that `exists` (see testDeletingStoresLeavesNoBlankCell).
    @MainActor
    private func scrollClearOfTabBar(_ element: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch
        for _ in 0..<10 {
            if element.exists, element.isHittable, isAboveTabBar(element, in: app) { return }
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                       withVelocity: .slow, thenHoldForDuration: 0.1)
        }
    }

    /// A row behind the see-through tab bar still reads as hittable, but a swipe there moves the tab bar's selection:
    /// it opened Discover in Build & Test 51923350124.
    @MainActor
    private func isAboveTabBar(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        let bar = app.tabBars.firstMatch
        return !bar.exists || element.frame.maxY <= bar.frame.minY
    }

    /// Screen rule 2: every tap target is at least 44 × 44 pt.
    @MainActor
    private func assertHitTarget(_ element: XCUIElement, _ what: String) {
        let size = element.frame.size
        // 0.01: a 44 pt frame can read back as 43.99999999999994 (Build & Test 51907807250).
        XCTAssertGreaterThanOrEqual(size.width + 0.01, 44, "\(what) should be 44 pt wide to hit, was \(size.width).")
        XCTAssertGreaterThanOrEqual(size.height + 0.01, 44, "\(what) should be 44 pt tall to hit, was \(size.height).")
    }

    /// Swipes a Groceries row away by its visible name; a full swipe may delete before the button shows.
    @MainActor
    private func removeRow(_ app: XCUIApplication, named name: String, timeout: TimeInterval = 5) {
        let row = app.staticTexts[name]
        guard row.waitForExistence(timeout: timeout) else { return }
        scrollClearOfTabBar(row, in: app)
        // F3: the row is gone within a second of Delete.
        assertVisibleChange(app, "Delete removes \(name)", .disappears(row)) {
            row.swipeLeft()
            let delete = app.buttons["Delete"]
            if delete.waitForExistence(timeout: 2) { delete.tap() }
        }
        // The row also goes from view if the swipe opened another tab.
        XCTAssertTrue(app.tabBars.buttons["Groceries"].isSelected, "Removing \(name) should stay on Groceries.")
    }

    /// Discover's one slim line: tonight's planned dinner, and Cook opens cooking mode straight away.
    @MainActor
    func testTonightLineCooksTonightsDinner() throws {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .seedTonightPlan)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        let line = element(app, id: "discover.tonight")
        // A shared simulator may already have cooked tonight's seeded dinner (an earlier test cooks the first recipe),
        // and a cooked dinner rightly shows no line.
        try XCTSkipUnless(line.waitForExistence(timeout: 10), "Tonight's dinner is already cooked on this simulator.")
        checkpoint(app, "Discover with tonight's dinner")
        tapWhenReady(app.buttons["discover.tonight.cook"], "The Tonight line should offer Cook.")
        XCTAssertTrue(element(app, id: "cooking.progress").waitForExistence(timeout: 10),
                      "Cook should open cooking mode.")
    }

    /// Settings is the fifth and last tab (owner 2026-12-10), and no tab's title row carries an avatar.
    @MainActor
    func testSettingsIsTheLastTab() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        let tabs = app.tabBars.firstMatch.buttons
        XCTAssertEqual(tabs.count, 5, "Five tabs: Discover, Recipes, Plan, Groceries, Settings.")
        XCTAssertEqual(tabs.element(boundBy: tabs.count - 1).label, "Settings", "Settings should be the last tab.")
        for tab in ["Discover", "Recipes", "Plan", "Groceries", "Settings"] {
            app.tabBars.buttons[tab].tap()
            checkpoint(app, "\(tab) title row")
            guard let title = firstHittable(app.descendants(matching: .any).matching(identifier: "screen.title")) else {
                XCTFail("\(tab) should show its title.")
                return
            }
            // The title row is the title alone: no button (an avatar, a menu) sits beside it. One snapshot of the tree,
            // not a query per button (Discover has dozens). Nothing is scrolled yet, so no row is tucked under the title.
            guard let tree = try? app.snapshot() else {
                XCTFail("\(tab): couldn't read the screen.")
                return
            }
            let row = title.frame
            let beside = buttons(in: tree).filter { $0.frame.midY > row.minY && $0.frame.midY < row.maxY && !$0.frame.isEmpty }
            XCTAssertTrue(beside.isEmpty,
                          "\(tab)'s title row should hold only its title, found \(beside.map { $0.identifier + " " + $0.label }).")
        }
    }

    /// Title row = the title alone on every tab (owner 2026-12-03/10): each tab's actions sit below it, on its own controls
    /// row — Filter beside search (Collections inside Filters), ⋯ ending Groceries' switch row, Plan's week arrows under its switch.
    @MainActor
    func testTabActionsSitBelowTheTitleRow() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        for (tab, id) in [("Recipes", "recipes.filter"), ("Groceries", "groceries.more"), ("Plan", "plan.previous")] {
            app.tabBars.buttons[tab].tap()
            checkpoint(app, "\(tab) controls row")
            // A tab builds on first select, and every tab's title stays in the tree: poll for the shown ones.
            let action = firstHittable(app.buttons.matching(identifier: id))
            let title = firstHittable(app.descendants(matching: .any).matching(identifier: "screen.title"))
            guard let action, let title else {
                XCTFail("\(tab) should show its actions (\(id)) and its title.")
                return
            }
            XCTAssertGreaterThanOrEqual(action.frame.minY, title.frame.maxY,
                                        "\(tab)'s actions should sit below the title row, not beside it.")
        }

        app.tabBars.buttons["Recipes"].tap()
        tapWhenReady(element(app, id: "recipes.filter"), "Recipes should offer Filter beside search.")
        XCTAssertTrue(element(app, id: "filters.collections").waitForExistence(timeout: 5),
                      "Filters should lead to all collections.")
        // A lazy grid's first row once never reached accessibility (drawn but unfindable, Build & Test 49272649002).
        let vegetarian = app.buttons["filters.diet.vegetarian"]
        XCTAssertTrue(vegetarian.waitForExistence(timeout: 5), "The first diet chip in Filters should be reachable by VoiceOver.")
        tapWhenReady(app.buttons["sheet.close"].firstMatch, "Filters should close with ✕.")

        app.tabBars.buttons["Plan"].tap()
        // Clear past plans went (owner 2026-12-07): Plan tidies uncooked past plans on open, so no ⋯ is left.
        XCTAssertTrue(element(app, id: "plan.mode").waitForExistence(timeout: 5), "Plan should offer Month beside the week's dates.")
        XCTAssertFalse(element(app, id: "plan.more").exists, "Plan should have no ⋯ menu.")
        // A week ahead: the dates, Today and Month all fit (one line, or two at large text sizes).
        tapWhenReady(element(app, id: "plan.next"), "Plan should step to next week.")
        for id in ["plan.title", "plan.today", "plan.mode"] {
            XCTAssertTrue(element(app, id: id).waitForExistence(timeout: 5) && element(app, id: id).isHittable,
                          "Plan's header should show \(id) a week ahead.")
        }
        XCTAssertFalse(app.buttons["Clear past plans"].exists, "Plan should not offer Clear past plans.")
    }

    /// Every button in a snapshot of the tree.
    private func buttons(in element: any XCUIElementSnapshot) -> [any XCUIElementSnapshot] {
        (element.elementType == .button ? [element] : []) + element.children.flatMap { buttons(in: $0) }
    }

    /// The first hittable match within `timeout`, or nil.
    @MainActor
    private func firstHittable(_ query: XCUIElementQuery, timeout: TimeInterval = 10) -> XCUIElement? {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let hit = query.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) { return hit }
            _ = query.firstMatch.waitForExistence(timeout: 0.5)
        }
        return nil
    }

    /// The Settings tab is a grouped list: Profile first (it opens the profile), then the settings (no gear, no
    /// Settings row).
    @MainActor
    func testSettingsTabShowsTheSettings() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        checkpoint(app, "before Settings tab")
        openSettingsTab(app)
        XCTAssertFalse(app.buttons["you.settings.bar"].exists, "No gear: Settings is the tab.")
        XCTAssertFalse(app.buttons["me.settings"].exists, "No Settings row: Settings is the tab.")
        XCTAssertFalse(app.buttons["me.profile"].exists, "The profile sits under Profile, not on the Settings root.")
        let profileRow = app.buttons["settings.profile"]
        let appearanceRow = app.staticTexts["Appearance & theme"].firstMatch
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: 5), "Settings should list its groups.")
        XCTAssertLessThan(profileRow.frame.minY, appearanceRow.frame.minY, "Profile should come first.")
        profileRow.tap()
        XCTAssertTrue(app.buttons["me.profile"].waitForExistence(timeout: 5), "Profile should open the profile.")
        XCTAssertTrue(app.buttons["you.foodPreferences"].exists, "Profile should offer Food preferences.")
        app.navigationBars["Profile"].buttons.firstMatch.tap()
        XCTAssertTrue(profileRow.waitForExistence(timeout: 5), "Back should return to Settings.")
        let appearance = app.staticTexts["Appearance & theme"].firstMatch
        for _ in 0..<8 where !(appearance.exists && appearance.isHittable) { app.swipeUp() }
        checkpoint(app, "before Appearance & theme")
        appearance.tap()
        XCTAssertTrue(app.buttons["theme.Teal"].waitForExistence(timeout: 5), "A settings row should open its screen.")
        XCTAssertTrue(app.buttons["theme.Tomato"].exists, "The first colour swatch should be reachable by VoiceOver.")
    }

    /// A badge earned at launch (seeding a plan can unlock one) would cover the tabs; drag it away if it shows.
    @MainActor
    private func dismissBadgeSheet(_ app: XCUIApplication) {
        let badgeSheet = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Badge earned!'")).firstMatch
        // 5 s: the reveal now waits for the sheet under it to finish closing, then 2 clear looks 300 ms apart.
        if badgeSheet.waitForExistence(timeout: 5) {
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            XCTAssertTrue(badgeSheet.waitForNonExistence(timeout: 5), "The badge sheet should close.")
        }
    }

    /// Delete must be reachable from the detail screen, not only via the list's long-press. Asserts the menu item
    /// exists only — tapping it could delete a real recipe if "don't ask again" was persisted.
    @MainActor
    func testRecipeDetailMenuOffersDelete() {
        let app = launchApp()

        tapWhenReady(element(app, id: "recipe.row"), "Recipes home should list at least one recipe.")
        tapWhenReady(app.buttons["More actions"], "Recipe detail should show the overflow menu.")
        checkpoint(app, "after More actions")

        XCTAssertTrue(app.buttons["Delete recipe"].waitForExistence(timeout: 5),
                      "Detail overflow menu should offer Delete recipe.")
    }

    /// Owner #45: swiping a store away in Groceries › Stores left a blank cell, sharpest when the last store went (its
    /// Section vanished mid-animation). After each delete the sheet lists exactly the stores left, every cell shows
    /// something, and the last delete leaves "No stores yet".
    @MainActor
    func testDeletingStoresLeavesNoBlankCell() {
        let app = launchApp()
        app.tabBars.buttons["Groceries"].tap()
        dismissBadgeSheet(app)
        let itemName = "Stores test item"
        // A run stopped midway can leave Groceries on At home, whose rows have no Stores menu.
        tapWhenReady(app.buttons["To buy"], "Groceries should offer the To buy side.")
        let field = app.textFields["groceries.search"]
        if !app.staticTexts[itemName].waitForExistence(timeout: 1) {
            tapWhenReady(field, "Groceries should show its header field.")
            field.typeText("\(itemName)\n")
            XCTAssertTrue(app.staticTexts["Suggested ingredients"].waitForNonExistence(timeout: 5),
                          "Return on To buy should add the item and close the suggestions.")
            dismissBadgeSheet(app)
        }

        // The row's menu reaches the sheet whether or not this simulator already has stores. An earlier test in the
        // shard can fill the list, leaving the new row below the fold or behind the tab bar (shard 3 after
        // testZZZZGroceriesFromPlan: the ⋯ existed but sat under the tab bar, so the tap never opened its menu).
        let more = app.buttons["More for \(itemName)"]
        scrollClearOfTabBar(more, in: app)
        XCTAssertTrue(more.exists && more.isHittable && isAboveTabBar(more, in: app),
                      "The new item's ⋯ should scroll clear of the tab bar.")
        tapWhenReady(more, "The new item should have a More menu.")
        tapWhenReady(app.buttons["Stores"], "The item menu should offer Stores.")
        let manage = app.buttons.matching(NSPredicate(format: "label IN %@", ["Add a store…", "Manage stores…"])).firstMatch
        tapWhenReady(manage, "The Stores menu should open the stores sheet.")
        let addField = app.textFields["stores.add"]
        XCTAssertTrue(addField.waitForExistence(timeout: 5), "The stores sheet should open with its add field.")
        let sheetList = app.collectionViews.containing(.textField, identifier: "stores.add").firstMatch
        // Only this test's stores: others on a shared simulator are left alone.
        let rows = sheetList.buttons.matching(NSPredicate(format: "identifier == 'stores.row' AND label BEGINSWITH 'UITest'"))
        let allRows = sheetList.buttons.matching(identifier: "stores.row")

        for name in ["UITest Lidl", "UITest Aldi"] where !sheetList.buttons[name].exists {
            tapWhenReady(addField, "The add field should take a store name.")
            addField.typeText("\(name)\n")
            XCTAssertTrue(sheetList.buttons[name].waitForExistence(timeout: 5), "Return should add \(name).")
        }
        checkpoint(app, "stores sheet with stores")

        // Delete this test's stores (earlier runs' too), checking the sheet after each one. F4: the first goes by its
        // visible delete button (no swipe needed), the rest by the swipe twin.
        var usedButton = false
        while rows.count > 0 {
            let before = rows.count
            let row = rows.firstMatch
            let name = row.label
            assertVisibleChange(app, "Delete removes store \(name)", .disappears(sheetList.buttons[name])) {
                if !usedButton {
                    usedButton = true
                    let visibleDelete = sheetList.buttons["Delete \(name)"]
                    XCTAssertTrue(visibleDelete.exists && visibleDelete.isHittable,
                                  "Each store should show a delete button without a swipe (F4).")
                    visibleDelete.tap()
                    // A tap is easier to make by mistake than a swipe, so the button asks first.
                    tapWhenReady(app.buttons["Delete"].firstMatch, "The delete button should ask to confirm.")
                } else {
                    row.swipeLeft()
                    let delete = app.buttons["Delete"]
                    if delete.waitForExistence(timeout: 2) { delete.tap() }
                }
            }
            checkpoint(app, "after deleting \(name)")
            XCTAssertEqual(rows.count, before - 1, "The sheet should list one store fewer after deleting \(name).")
            assertNoBlankCell(sheetList, after: "deleting \(name)")
            keepShot(app, "Stores sheet after deleting \(name) — \(rows.count) test stores left")
        }
        // CI's fresh simulator has no other stores, so the last delete empties the Section (the sharpest case).
        if allRows.count == 0 {
            XCTAssertTrue(sheetList.staticTexts["No stores yet"].waitForExistence(timeout: 2),
                          "Deleting the last store should leave the empty-state row.")
            assertNoBlankCell(sheetList, after: "deleting the last store")
        }

        // Leave the shared simulator as it was.
        tapWhenReady(app.buttons["sheet.close"].firstMatch, "The stores sheet should close with ✕.")
        removeRow(app, named: itemName)
    }

    /// F11: an empty To buy list offers a button that fills it — Add items opens Quick add, and what's picked there
    /// shows on the list (F2). Clears the list first and again at the end, so the shared simulator ends empty.
    @MainActor
    func testEmptyGroceriesOffersAddItems() {
        let app = launchApp()
        app.tabBars.buttons["Groceries"].tap()
        dismissBadgeSheet(app)
        tapWhenReady(app.buttons["To buy"], "Groceries should offer the To buy side.")
        emptyToBuy(app)

        let empty = app.staticTexts["Your groceries list is empty"]
        XCTAssertTrue(empty.waitForExistence(timeout: 5), "A cleared To buy list should show its empty state.")
        let addItems = app.buttons["Add items"]
        XCTAssertTrue(addItems.waitForExistence(timeout: 2), "The empty list should offer Add items (F11).")
        keepShot(app, "Groceries empty with Add items")

        // F5: while Add items shows, the menu leaves out Quick add (the same sheet).
        tapWhenReady(app.buttons["groceries.more"], "To buy should have its More options button.")
        let stores = app.buttons["Stores"]
        XCTAssertTrue(stores.waitForExistence(timeout: 5), "The menu should open.")
        XCTAssertFalse(app.buttons["Quick add"].exists, "An empty list's menu shouldn't repeat Add items.")
        app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.08)).tap()
        XCTAssertTrue(stores.waitForNonExistence(timeout: 5), "The menu should close.")

        let quickAdd = app.staticTexts["Quick add"]
        assertVisibleChange(app, "Add items opens Quick add", .appears(quickAdd)) { addItems.tap() }
        tapWhenReady(app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Apples'")).firstMatch,
                     "Quick add should list Apples.")
        dismissBadgeSheet(app)
        tapWhenReady(app.buttons["sheet.close"].firstMatch, "Quick add should close with ✕.")
        XCTAssertTrue(quickAdd.waitForNonExistence(timeout: 5), "Quick add should close.")
        dismissBadgeSheet(app)

        XCTAssertTrue(app.staticTexts["Apples"].waitForExistence(timeout: 5), "Apples should be on the list (F2).")
        XCTAssertFalse(empty.exists, "The empty state should give way to the list.")
        emptyToBuy(app)
    }

    /// F4: a recipe in a collection comes out through a visible 44 pt ⋯ named "More for <recipe>" (long-press only
    /// until now); Remove from collection takes its row off the screen within 1 s (F3).
    @MainActor
    func testCollectionRecipeRemovesWithoutALongPress() {
        let app = launchApp()
        dismissBadgeSheet(app)
        // A badge sheet at launch swallows launchApp's Recipes tap; tap it again once the sheet is gone.
        app.tabBars.buttons["Recipes"].tap()
        tapWhenReady(element(app, id: "recipes.filter"), "Recipes should offer Filter beside search.")
        tapWhenReady(element(app, id: "filters.collections"), "Filters should lead to all collections.")
        // A fresh name each run, so a collection left by an earlier run on this simulator can't be the one tested.
        let name = "F4 Remove \(UUID().uuidString.prefix(8))"
        let newCollection = app.buttons.matching(NSPredicate(format: "label == 'Create collection' OR label == 'New collection'"))
        tapWhenReady(newCollection.firstMatch, "Collections should offer a new collection.")
        let field = app.textFields["Collection name"]
        tapWhenReady(field, "New collection should ask for a name.")
        field.typeText(name)
        let create = app.buttons["Create"]
        XCTAssertTrue(create.waitForExistence(timeout: 5), "New collection should offer Create.")
        assertVisibleChange(app, "Create closes the new-collection sheet", .disappears(create)) { create.tap() }
        let cards = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name))
        guard let card = firstHittable(cards) else { return XCTFail("The new collection should be listed.") }
        card.tap()

        tapWhenReady(app.buttons.matching(NSPredicate(format: "label == 'Add recipes'")).firstMatch,
                     "An empty collection should offer Add recipes.")
        tapWhenReady(app.buttons.matching(identifier: "collectionPicker.recipe").firstMatch,
                     "Add recipes should list the library.")
        dismissBadgeSheet(app)
        tapWhenReady(app.buttons["sheet.close"].firstMatch, "Add recipes should close with ✕.")
        dismissBadgeSheet(app)

        let more = app.buttons["collection.recipe.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 10), "A recipe in the collection should show its ⋯ (F4).")
        assertHitTarget(more, "Collection recipe ⋯")
        XCTAssertTrue(more.label.hasPrefix("More for "), "VoiceOver should name the recipe: \(more.label)")
        keepShot(app, "Collection recipe with its menu")
        // The ⋯ sits over the row's link: a tap opens the menu, not the recipe.
        more.tap()
        let remove = app.buttons["Remove from collection"]
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "The recipe's menu should offer Remove from collection.")
        checkpoint(app, "collection recipe menu")
        assertVisibleChange(app, "Remove from collection takes the row off", .disappears(more),
                            .appears(app.staticTexts["No recipes yet"])) { remove.tap() }
    }

    /// F11: with an empty library, Plan's recipe picker offers Add a recipe, which opens the add-recipe sheet once the
    /// picker has closed (a sheet presented mid-dismissal is dropped). `-ui-empty-library` empties what the app shows,
    /// never the store, so later tests on this simulator keep their recipes.
    @MainActor
    func testEmptyLibraryPlanPickerOffersAddARecipe() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .emptyLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)
        app.tabBars.buttons["Plan"].tap()

        // A free dinner's card: step through the days (a week on every 7) until one offers Pick dinner.
        let add = app.buttons["plan.add.Dinner"]
        let next = app.buttons["plan.next"]
        for attempt in 0..<28 where !add.waitForExistence(timeout: 1) {
            if attempt > 0, attempt % 7 == 0, next.exists { next.tap() }
            let cell = app.buttons["plan.day.\(attempt % 7)"]
            if cell.exists { cell.tap() }
        }
        tapWhenReady(add, "A free day ahead should offer Pick dinner.")

        let addRecipe = emptyStateAddRecipe(app)
        XCTAssertTrue(addRecipe.waitForExistence(timeout: 5), "An empty library's picker should offer Add a recipe (F11).")
        XCTAssertFalse(app.buttons.matching(identifier: "mealPicker.recipe").firstMatch.exists,
                       "An empty library's picker should list no recipes.")
        XCTAssertFalse(app.buttons["picker.clearSearch"].exists, "A blank search has nothing to clear.")
        keepShot(app, "Plan picker with an empty library")

        assertVisibleChange(app, "Add a recipe opens the add-recipe sheet", .appears(element(app, id: "add.input"))) {
            addRecipe.tap()
        }
        XCTAssertFalse(addRecipe.exists, "The picker should have closed under the add-recipe sheet.")
        keepShot(app, "Add a recipe from Plan's empty picker")
    }

    /// F11: a collection's Add recipes picker with nothing in the library offers Add a recipe, which opens the
    /// add-recipe sheet.
    @MainActor
    func testEmptyLibraryCollectionPickerOffersAddARecipe() {
        let app = launchApp(LaunchArgument.list(.emptyLibrary))
        dismissBadgeSheet(app)
        // A badge sheet at launch swallows launchApp's Recipes tap; tap it again once the sheet is gone.
        app.tabBars.buttons["Recipes"].tap()
        tapWhenReady(element(app, id: "recipes.filter"), "Recipes should offer Filter beside search.")
        tapWhenReady(element(app, id: "filters.collections"), "Filters should lead to all collections.")
        // One collection to open; an earlier run on this device may have made it already.
        let name = "F11 Empty"
        // Card or chip, whichever is in front; the first hittable one, so a duplicate from a slow run can't fail it.
        let cards = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name))
        if firstHittable(cards, timeout: 5) == nil {
            let newCollection = app.buttons.matching(NSPredicate(format: "label == 'Create collection' OR label == 'New collection'"))
            tapWhenReady(newCollection.firstMatch, "Collections should offer a new collection.")
            let field = app.textFields["Collection name"]
            tapWhenReady(field, "New collection should ask for a name.")
            field.typeText(name)
            let create = app.buttons["Create"]
            XCTAssertTrue(create.waitForExistence(timeout: 5), "New collection should offer Create.")
            assertVisibleChange(app, "Create closes the new-collection sheet", .disappears(create)) { create.tap() }
        }
        guard let card = firstHittable(cards) else { return XCTFail("The new collection should be listed.") }
        card.tap()
        checkpoint(app, "empty collection")
        tapWhenReady(app.buttons.matching(NSPredicate(format: "label == 'Add recipes'")).firstMatch,
                     "An empty collection should offer Add recipes.")
        XCTAssertTrue(app.staticTexts["No recipes yet"].waitForExistence(timeout: 5),
                      "An empty library's picker should say there are no recipes yet.")
        let addRecipe = emptyStateAddRecipe(app)
        XCTAssertTrue(addRecipe.waitForExistence(timeout: 2), "The empty picker should offer Add a recipe (F11).")
        keepShot(app, "Collection picker, empty library")
        checkpoint(app, "collection picker Add a recipe")
        assertVisibleChange(app, "Add a recipe closes the picker and Filters, then opens the add-recipe sheet",
                            .appears(element(app, id: "add.input"))) {
            addRecipe.tap()
        }
        XCTAssertFalse(addRecipe.exists, "The picker should have closed under the add-recipe sheet.")
    }

    /// F4: a collection's Rename / Recolour and Delete (long-press only on the collections grid until now) are in a
    /// visible 44 pt ⋯ on the collection's own screen, named "More for <collection>"; Delete asks first, then closes
    /// the screen and the card is gone from the grid.
    @MainActor
    func testCollectionMenuRenamesAndDeletesWithoutALongPress() {
        let app = launchApp()
        dismissBadgeSheet(app)
        // A badge sheet at launch swallows launchApp's Recipes tap; tap it again once the sheet is gone.
        app.tabBars.buttons["Recipes"].tap()
        tapWhenReady(element(app, id: "recipes.filter"), "Recipes should offer Filter beside search.")
        tapWhenReady(element(app, id: "filters.collections"), "Filters should lead to all collections.")
        // A fresh name each run, so a collection left by an earlier run on this simulator can't be the one tested.
        let name = "F4 Menu \(UUID().uuidString.prefix(8))"
        let newCollection = app.buttons.matching(NSPredicate(format: "label == 'Create collection' OR label == 'New collection'"))
        tapWhenReady(newCollection.firstMatch, "Collections should offer a new collection.")
        let field = app.textFields["Collection name"]
        tapWhenReady(field, "New collection should ask for a name.")
        field.typeText(name)
        let create = app.buttons["Create"]
        XCTAssertTrue(create.waitForExistence(timeout: 5), "New collection should offer Create.")
        assertVisibleChange(app, "Create closes the new-collection sheet", .disappears(create)) { create.tap() }
        let cards = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", name))
        guard let card = firstHittable(cards) else { return XCTFail("The new collection should be listed.") }
        checkpoint(app, "new collection in the grid")
        card.tap()

        let more = app.buttons["collection.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 10), "A collection should show its ⋯ menu (F4).")
        XCTAssertEqual(more.label, "More for \(name)", "VoiceOver should name the collection.")
        // Screen rule 2 asks 44 × 44, but the nav bar sizes its items 36 pt tall whatever their frame (36.0 in Build &
        // Test 49952660316) and a tap 3 pt above that missed (49960229453) — every toolbar item has this (BACKLOG
        // Inbox), so the width is what this screen can hold to.
        XCTAssertGreaterThanOrEqual(more.frame.width, 44, "Collection ⋯ should be 44 pt wide, was \(more.frame.width).")
        checkpoint(app, "collection screen with its menu")
        more.tap()
        tapWhenReady(app.buttons["Rename / Recolour"], "The collection's menu should offer Rename / Recolour.")
        let editField = app.textFields["Collection name"]
        XCTAssertTrue(editField.waitForExistence(timeout: 5), "Rename should show the collection's name.")
        // Tap the field's far end so the cursor lands after the name, not inside it.
        editField.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        let renamed = name + " Renamed"
        editField.typeText(" Renamed")
        let save = app.buttons["Save"]
        XCTAssertTrue(save.waitForExistence(timeout: 5), "Rename should offer Save.")
        checkpoint(app, "renaming the collection")
        assertVisibleChange(app, "Save shows the new name", .appears(app.staticTexts[renamed])) { save.tap() }
        XCTAssertEqual(more.label, "More for \(renamed)", "The ⋯ should follow the new name.")

        tapWhenReady(more, "The ⋯ should still be there after a rename.")
        tapWhenReady(app.buttons["Delete collection"], "The collection's menu should offer Delete collection.")
        let confirm = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "Delete should ask first.")
        checkpoint(app, "delete collection confirmation")
        assertVisibleChange(app, "Delete closes the collection's screen", .disappears(more)) { confirm.tap() }
        let left = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", renamed))
        XCTAssertFalse(left.firstMatch.waitForExistence(timeout: 2), "The deleted collection should be gone from the grid.")
    }

    /// F11: Discover with nothing in the library shows one invitation, Add a recipe, which opens the add-recipe sheet
    /// (F3: within the 1 s budget) — never a blank feed.
    @MainActor
    func testEmptyLibraryDiscoverOffersAddARecipe() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .emptyLibrary)
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "App should reach the main tabs.")
        dismissBadgeSheet(app)

        // Discover is the launch tab.
        let addRecipe = app.buttons["discover.addRecipe"]
        XCTAssertTrue(addRecipe.waitForExistence(timeout: 10), "An empty library's Discover should offer Add a recipe (F11).")
        XCTAssertTrue(app.staticTexts["Add a recipe and Discover fills with ideas"].exists,
                      "Discover's empty state should say what Add a recipe brings.")
        keepShot(app, "Discover with an empty library")
        checkpoint(app, "Discover Add a recipe")
        assertVisibleChange(app, "Add a recipe opens the add-recipe sheet", .appears(element(app, id: "add.input"))) {
            addRecipe.tap()
        }
        keepShot(app, "Add a recipe from Discover's empty state")
    }

    /// The picker's Add a recipe, not Discover's or the Recipes header's (labelled the same, still in the tree).
    @MainActor
    private func emptyStateAddRecipe(_ app: XCUIApplication) -> XCUIElement {
        app.buttons["picker.addRecipe"]
    }

    /// Clears To buy through More options › Clear groceries, and sets aside the plan's card ("Not now") so the empty
    /// message shows.
    @MainActor
    private func emptyToBuy(_ app: XCUIApplication) {
        let empty = app.staticTexts["Your groceries list is empty"]
        let notNow = app.buttons["groceries.fromPlan.notNow"]
        // The plan's card sits above a full list too, and takes the empty message's place on an empty one.
        if notNow.waitForExistence(timeout: 2) { notNow.tap() }
        if !empty.waitForExistence(timeout: 2) {
            tapWhenReady(app.buttons["groceries.more"], "To buy should have its More options button.")
            tapWhenReady(app.buttons["Clear groceries"], "To buy's menu should offer Clear groceries.")
            tapWhenReady(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Clear all items'")).firstMatch,
                         "Clearing should ask to confirm.")
            if notNow.waitForExistence(timeout: 2) { notNow.tap() }
        }
    }

    /// A screenshot kept on success too, for the owner's look at the screen (#45).
    @MainActor
    private func keepShot(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Every cell of `list` shows a label or holds a labelled element: a swiped-away row left behind is a blank cell.
    @MainActor
    private func assertNoBlankCell(_ list: XCUIElement, after step: String, file: StaticString = #filePath, line: UInt = #line) {
        let labelled = NSPredicate(format: "label != '' OR placeholderValue != nil")
        let cells = list.cells.allElementsBoundByIndex
        XCTAssertFalse(cells.isEmpty, "The stores sheet should have cells after \(step).", file: file, line: line)
        for (index, cell) in cells.enumerated() where cell.label.isEmpty {
            XCTAssertGreaterThan(cell.descendants(matching: .any).matching(labelled).count, 0,
                                 "Cell \(index) is blank after \(step).", file: file, line: line)
        }
    }
}

/// Throwaway proof (never merged): the same At home row behind the tab bar, swiped after the old check and the new one.
extension RecipeFinderScreenshotTests {
    @MainActor
    func testRowBehindTabBarOldThenNew() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .light)
        app.launch()
        let bar = app.tabBars.firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 15))
        let groceries = app.tabBars.buttons["Groceries"]
        groceries.tap()
        XCTAssertTrue(app.buttons["At home"].waitForExistence(timeout: 10))
        app.buttons["At home"].tap()
        let field = app.textFields["groceries.search"]
        func add(_ name: String) {
            XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tap()
            field.typeText(name)
            XCTAssertTrue(app.staticTexts["Add \"\(name)\""].waitForExistence(timeout: 5))
            field.typeText("\n")
            XCTAssertTrue(app.staticTexts[name].waitForExistence(timeout: 10))
        }
        // Rows until one sits behind the bar.
        var row = app.staticTexts["none"]
        for index in 0..<16 {
            let name = "Swipe test \(Character(UnicodeScalar(UInt8(97 + index)))) crumble"
            add(name)
            // Any order: whichever row's middle is behind the bar will do.
            let behind = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Swipe test'")).allElementsBoundByIndex
                .first { $0.exists && $0.frame.midY > bar.frame.minY + 6 && $0.frame.midY < bar.frame.maxY - 6 }
            if let behind { row = app.staticTexts[behind.label]; break }
        }
        XCTAssertTrue(row.exists, "A row should end up behind the tab bar.")
        // As in 51923350124: the row's top edge shows above the bar, its middle is behind it.
        let goal = bar.frame.minY - 11
        for _ in 0..<8 where abs(row.frame.minY - goal) > 6 {
            let by = row.frame.minY - goal
            let from = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 200, dy: 600))
            // The first 10 pt of a drag only start the scroll.
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -(by + (by > 0 ? 10 : -10)))),
                       withVelocity: .slow, thenHoldForDuration: 0.3)
            print("PROOF placed row \(row.frame)")
        }
        XCTAssertLessThanOrEqual(abs(row.frame.minY - goal), 6, "The row should straddle the bar's top edge.")
        print("PROOF start row \(row.frame) bar \(bar.frame) hittable \(row.isHittable)")

        // Old check: exists and hittable, so no drag.
        drag(row, in: app) { row.exists && row.isHittable }
        print("PROOF old check row \(row.frame)")
        row.swipeLeft()
        Thread.sleep(forTimeInterval: 1)
        let oldStayed = groceries.isSelected
        print("PROOF old check stayed on Groceries: \(oldStayed)")
        if !oldStayed { groceries.tap() }
        XCTAssertTrue(row.waitForExistence(timeout: 5), "The old swipe should have left the row.")

        // New check: above the bar too.
        drag(row, in: app) { row.exists && row.isHittable && row.frame.maxY <= bar.frame.minY }
        print("PROOF new check row \(row.frame) bar \(bar.frame)")
        row.swipeLeft()
        let delete = app.buttons["Delete"]
        if delete.waitForExistence(timeout: 2) { delete.tap() }
        let gone = row.waitForNonExistence(timeout: 5)
        print("PROOF new check stayed on Groceries: \(groceries.isSelected), row gone: \(gone)")
        XCTAssertTrue(groceries.isSelected && gone, "The new check should delete the row and stay on Groceries.")
        XCTAssertFalse(oldStayed, "The old check should have changed tab.")
    }

    @MainActor
    private func drag(_ element: XCUIElement, in app: XCUIApplication, until clear: () -> Bool) {
        let window = app.windows.firstMatch
        for _ in 0..<10 {
            if clear() { return }
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)),
                       withVelocity: .slow, thenHoldForDuration: 0.1)
        }
    }
}
