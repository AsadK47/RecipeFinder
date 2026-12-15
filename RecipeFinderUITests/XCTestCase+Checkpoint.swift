import XCTest
import UIKit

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
    /// A main tab's button: the tab bar's on iPhone. On iPad the tabs sit in a sidebar down the left edge, which is
    /// neither a tab bar nor button/cell rows (Screenshots `device=ipad` runs 49421040591, 49423870275), so take the
    /// first element named like the tab in the left third of the window (the screen's own title sits to its right).
    @MainActor
    func mainTab(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return app.tabBars.buttons[name] }
        let named = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", name))
        let edge = app.windows.firstMatch.frame.width / 3
        for index in 0..<min(named.count, 12) {
            let element = named.element(boundBy: index)
            if element.frame.midX < edge, element.isHittable { return element }
        }
        if named.count > 0 { print("mainTab \(name): no sidebar match\n\(app.debugDescription)") }
        return named.firstMatch
    }

    /// Opens the Settings tab at its first screen (Profile row, then the settings): a screen left pushed there earlier
    /// is popped with Back.
    @MainActor
    func openSettingsTab(_ app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        mainTab(app, "Settings").tap()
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

/// What a tap must visibly do on screen (SHIP_BAR F2/F3).
enum VisibleChange {
    /// Not on screen before the action, on screen after it (a new row, a toast).
    case appears(XCUIElement)
    /// On screen before the action, gone after it (a deleted row, a closed card).
    case disappears(XCUIElement)
}

extension XCTestCase {
    /// SHIP_BAR F3 "Action with no visible result": runs `action`, then fails unless every `change` shows within
    /// `budget` (1 s). The clock starts when `action` returns — XCUITest's tap and typeText return once the app is
    /// idle — and stops, per change, at the start of the look that first sees it, so a slow accessibility query on a
    /// loaded simulator isn't counted as the app's delay. Work that blocks the main thread inside the tap is F9's
    /// (`PerformanceBudgetTests`), not this budget's. A change seen after the budget but within 5 s fails as slow; one
    /// never seen fails as missing. `.appears` / `.disappears` also fail when the element was already in that state
    /// before the action: no change happened.
    @MainActor
    func assertVisibleChange(_ app: XCUIApplication, _ what: String, _ changes: VisibleChange...,
                             budget: TimeInterval = 1, file: StaticString = #filePath, line: UInt = #line,
                             action: () -> Void) {
        for change in changes {
            switch change {
            case .appears(let element):
                XCTAssertFalse(element.exists, "F3 \(what): already on screen before the action.", file: file, line: line)
            case .disappears(let element):
                XCTAssertTrue(element.exists, "F3 \(what): not on screen before the action.", file: file, line: line)
            }
        }
        action()
        let start = Date()
        // Each change keeps the start of its own first look that saw it: one change's slow query isn't billed to another.
        var seenAt = [TimeInterval?](repeating: nil, count: changes.count)
        while Date().timeIntervalSince(start) <= 5 {
            for index in changes.indices where seenAt[index] == nil {
                let lookStart = Date().timeIntervalSince(start)
                let holds = switch changes[index] {
                case .appears(let element): element.exists
                case .disappears(let element): !element.exists
                }
                if holds { seenAt[index] = lookStart }
            }
            if !seenAt.contains(where: { $0 == nil }) { break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        let slowest = seenAt.compactMap { $0 }.max() ?? 0
        guard !seenAt.contains(where: { $0 == nil }) else {
            checkpoint(app, "F3 no change: \(what)")
            return XCTFail("F3 \(what): no visible change within 5 s.", file: file, line: line)
        }
        if slowest > budget {
            checkpoint(app, "F3 slow: \(what)")
            XCTFail(String(format: "F3 %@: visible change took %.1f s, budget %.1f s.", what, slowest, budget),
                    file: file, line: line)
        }
    }
}
