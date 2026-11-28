import Testing
import SwiftUI
import ViewInspector
@testable import RecipeFinder

/// Plan's empty dinner nights ahead. Missed nights aren't drawn any more (design pass 2026-11-28, Screen rule 5):
/// `PlanWeekTests.pastEmptyNightsAreHidden` pins that, replacing the old missed-night tile tests.
@MainActor
@Suite struct WeekDinnerEmptyTileTests {

    /// Single-threaded under `@MainActor`; holds the date a tap planned.
    private final class Box: @unchecked Sendable { var planned: Date? }

    private let date = Date(timeIntervalSince1970: 1_795_000_000)

    private func tile(_ box: Box = Box()) -> WeekDinnerEmptyTile {
        WeekDinnerEmptyTile(
            night: WeekDinners.Night(date: date, plan: nil, recipe: nil, isToday: false, isPast: false),
            spokenDay: "Sunday 22", photoHeight: 96, onPlan: { box.planned = $0 }
        )
    }

    @Test func voiceOverNamesANightAhead() throws {
        let spoken = try tile().inspect().button().accessibilityLabel().string()
        #expect(spoken == "Sunday 22, no dinner planned")
    }

    @Test func nightAheadPlansItsDateOnTap() throws {
        let box = Box()
        let view = try tile(box).inspect()
        _ = try view.find(text: "Plan dinner")
        try view.find(ViewType.Button.self).tap()
        #expect(box.planned == date)
    }
}
