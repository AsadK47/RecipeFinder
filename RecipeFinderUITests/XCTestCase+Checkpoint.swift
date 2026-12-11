import XCTest

extension XCTestCase {
    /// Screenshot just before a critical step, kept only when the test fails: a red run shows the screens that led
    /// to the failure, a green run carries no extra attachments. Use at the taps and waits a flow depends on, not
    /// every step (per-step capture cost ~40% of UI test time).
    @MainActor
    func checkpoint(_ app: XCUIApplication, _ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "checkpoint: \(name)"
        shot.lifetime = .deleteOnSuccess
        add(shot)
    }
}

extension XCTestCase {
    /// Opens the Settings tab at its first screen (Profile row, then the settings): a screen left pushed there earlier
    /// is popped with Back.
    @MainActor
    func openSettingsTab(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.tabBars.buttons["Settings"].tap()
        let profile = app.buttons["settings.profile"]
        for _ in 0..<5 where !profile.waitForExistence(timeout: 1.5) {
            let back = app.navigationBars.buttons.firstMatch
            guard back.exists, back.isHittable else { break }
            back.tap()
        }
        XCTAssertTrue(profile.waitForExistence(timeout: 5), "The Settings tab should start with Profile.", file: file, line: line)
    }

    /// Settings › Profile: photo and name, Food preferences, cooking history, then Badges' See all.
    @MainActor
    func openProfile(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        openSettingsTab(app, file: file, line: line)
        checkpoint(app, "Settings before Profile")
        app.buttons["settings.profile"].tap()
        XCTAssertTrue(app.buttons["me.profile"].waitForExistence(timeout: 5), "Profile should open with its Badges link.",
                      file: file, line: line)
    }
}
