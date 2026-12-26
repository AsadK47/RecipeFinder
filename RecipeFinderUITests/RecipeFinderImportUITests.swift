import XCTest

/// Critical-flow UI tests: each Recipes "+" entry point opens its expected sheet.
final class RecipeFinderImportUITests: XCTestCase {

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

    // MARK: - Create manually (wizard)

    @MainActor
    func testCreateManuallyOpensWizard() {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        XCTAssertTrue(
            app.staticTexts["Add a recipe"].waitForExistence(timeout: 5),
            "Recipes + should open the Add a recipe sheet."
        )

        app.buttons["import.wizard"].tap()
        checkpoint(app, "after Create manually")

        XCTAssertTrue(
            app.buttons["draft.name"].waitForExistence(timeout: 5),
            "Tapping 'Create manually' should open the new-recipe screen."
        )

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Import — Wizard open"
        shot.lifetime = .keepAlways
        add(shot)
    }

    // MARK: - Other apps

    @MainActor
    func testOtherAppsOpensImportScreen() {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        checkpoint(app, "Add a recipe before other apps")
        app.buttons["import.otherApp"].tap()
        checkpoint(app, "after other apps")

        XCTAssertTrue(
            app.buttons["settings.importOtherApp"].waitForExistence(timeout: 5),
            "Bring recipes from another app should open the export-file import."
        )
    }

    // MARK: - New recipe photo

    /// Tapping the photo on a new recipe goes straight to the camera/library choice — not the name editor again.
    @MainActor
    func testDraftPhotoOpensPhotoChoiceNotNameEditor() {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        app.buttons["import.wizard"].tap()
        let photo = app.buttons["draft.photo"]
        XCTAssertTrue(photo.waitForExistence(timeout: 5), "Start blank should open the new-recipe screen.")
        photo.tap()
        checkpoint(app, "after tapping the draft photo")

        XCTAssertTrue(app.staticTexts["Add photo"].waitForExistence(timeout: 5),
                      "The photo should offer Take photo / Choose from library straight away.")
        XCTAssertFalse(app.descendants(matching: .any)["wizard.recipeName"].exists,
                       "The photo must not reopen the recipe-name editor.")
    }

    // MARK: - Paste box

    /// Add flow 2/3: recipe text typed into the "+" sheet's box goes straight to the text reader — no second paste.
    @MainActor
    func testPastedTextGoesStraightToReview() {
        let app = launchApp()

        app.buttons["recipes.add"].tap()
        XCTAssertTrue(
            app.staticTexts["Add a recipe"].waitForExistence(timeout: 5),
            "Recipes + should open the Add a recipe sheet."
        )

        // A multi-line SwiftUI TextField surfaces as a text view or a text field depending on the OS.
        let box = app.descendants(matching: .any).matching(identifier: "add.input").firstMatch
        XCTAssertTrue(box.waitForExistence(timeout: 5), "The Add a recipe sheet should lead with the paste box.")
        box.tap()
        box.typeText("Pancakes\nIngredients\n200 g flour\n2 eggs\nMethod\nWhisk and fry.")
        checkpoint(app, "pasted text before Continue")
        app.buttons["add.continue"].tap()

        // The text is read straight away: either the recipe screen or (if nothing was found) the paste sheet's fallback.
        let reviewed = NSPredicate { _, _ in
            app.buttons["draft.name"].exists || app.buttons["import.startFromText"].exists
        }
        let wait = XCTNSPredicateExpectation(predicate: reviewed, object: nil)
        XCTAssertEqual(XCTWaiter().wait(for: [wait], timeout: 15), .completed,
                       "Continue should read the pasted text without asking for it again.")

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Import — Pasted text reviewed"
        shot.lifetime = .keepAlways
        add(shot)
    }

    // MARK: - Shared file on first run

    /// A recipe file opened before onboarding finished survives the app being closed, and shows once onboarding
    /// ends (owner #44). `-ui-shared-file` keeps a file as the open would; the relaunch passes only `-ui-onboarding`.
    @MainActor
    func testSharedFileSurvivesClosingTheAppDuringOnboarding() {
        let app = XCUIApplication()
        app.launchArguments += LaunchArgument.list(.uiTesting, .onboarding, .sharedFile)
        app.launch()
        checkpoint(app, "first run before onboarding")
        XCTAssertTrue(app.buttons["Next"].firstMatch.waitForExistence(timeout: 10), "First run should open on onboarding.")
        app.terminate()

        app.launchArguments = LaunchArgument.list(.uiTesting, .onboarding)
        app.launch()
        checkpoint(app, "relaunch before onboarding")
        XCTAssertTrue(app.buttons["Next"].firstMatch.waitForExistence(timeout: 10), "Onboarding should show again.")
        finishOnboarding(app)

        XCTAssertTrue(
            app.staticTexts["UI Test Soup"].waitForExistence(timeout: 10),
            "The shared recipe kept through the relaunch should open once onboarding ends."
        )
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "Import — Shared file after first run"
        shot.lifetime = .keepAlways
        add(shot)

        // Cancelled means done: the next launch must not offer it again.
        app.buttons["Cancel"].firstMatch.tap()
        app.terminate()
        app.launch()
        checkpoint(app, "relaunch before onboarding")
        XCTAssertTrue(app.buttons["Next"].firstMatch.waitForExistence(timeout: 10), "Onboarding should show again.")
        finishOnboarding(app)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 10), "Onboarding should end on the tabs.")
        XCTAssertFalse(app.staticTexts["UI Test Soup"].waitForExistence(timeout: 5),
                       "A cancelled shared file should not come back on the next launch.")
    }

    /// Pages through onboarding: a paged TabView can keep a neighbour's "Next" in the tree, so it's bounded and uses
    /// the first match.
    @MainActor
    private func finishOnboarding(_ app: XCUIApplication) {
        let getStarted = app.buttons["Get Started"].firstMatch
        for _ in 0..<6 where !(getStarted.exists && getStarted.isHittable) {
            app.buttons["Next"].firstMatch.tap()
        }
        checkpoint(app, "last onboarding slide")
        XCTAssertTrue(getStarted.waitForExistence(timeout: 5), "Onboarding should end on Get Started.")
        getStarted.tap()
    }
}
