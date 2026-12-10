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
    /// Opens the Settings tab (profile, badges, then the settings) at its first screen: a screen left pushed there
    /// earlier is popped with Back.
    @MainActor
    func openSettingsTab(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        app.tabBars.buttons["Settings"].tap()
        let badges = app.buttons["me.profile"]
        for _ in 0..<4 where !badges.waitForExistence(timeout: 1.5) {
            let back = app.navigationBars.buttons.firstMatch
            guard back.exists, back.isHittable else { break }
            back.tap()
        }
        XCTAssertTrue(badges.waitForExistence(timeout: 5), "The Settings tab should show the profile.", file: file, line: line)
    }
}
