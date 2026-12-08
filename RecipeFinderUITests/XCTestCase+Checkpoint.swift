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
    /// Taps the You avatar on the tab on screen. TabView keeps other tabs' headers in the hierarchy, so the hittable
    /// one is picked, not `firstMatch`.
    @MainActor
    func openYou(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let avatars = app.buttons.matching(identifier: "you.open")
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline {
            if let avatar = avatars.allElementsBoundByIndex.first(where: { $0.exists && $0.isHittable }) {
                avatar.tap()
                XCTAssertTrue(app.buttons["you.settings.bar"].waitForExistence(timeout: 5), "The avatar should open You.",
                              file: file, line: line)
                return
            }
            _ = avatars.firstMatch.waitForExistence(timeout: 0.5)
        }
        XCTFail("The tab on screen should show the You avatar.", file: file, line: line)
    }
}
