import Testing
import SwiftUI
import ViewInspector
@testable import RecipeFinder

/// Plan's free nights ahead: one tap to plan dinner. A missed night is only its quiet date in the week calendar
/// (vision reset 2026-11-29; the rolling week's `pastEmptyNightsAreHidden` went with that view).
@MainActor
@Suite struct WeekDinnerEmptyTileTests {

    /// Single-threaded under `@MainActor`; holds the date a tap planned.
    private final class Box: @unchecked Sendable { var planned: Date? }

    private let date = Date(timeIntervalSince1970: 1_795_000_000)

    private func tile(_ box: Box = Box()) -> WeekDinnerEmptyTile {
        WeekDinnerEmptyTile(
            night: WeekDinners.Night(date: date, plan: nil, recipe: nil, isToday: false, isPast: false),
            spokenDay: "Sunday 22", onPlan: { box.planned = $0 }
        )
    }

    @Test func voiceOverNamesANightAhead() throws {
        let spoken = try tile().inspect().button().accessibilityLabel().string()
        #expect(spoken == "Sunday 22, no dinner planned")
    }

    @Test func nightAheadPlansItsDateOnTap() throws {
        let box = Box()
        let view = try tile(box).inspect()
        _ = try view.find(text: "Add dinner")
        try view.find(ViewType.Button.self).tap()
        #expect(box.planned == date)
    }
}
