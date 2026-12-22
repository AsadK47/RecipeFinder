import Foundation
import Testing
@testable import RecipeFinder

/// Two devices planning the same night make two rows for one slot: which one every device keeps, and what it takes
/// from the other.
@Suite("Same-night plans from two devices")
struct MealPlanTwinsTests {
    private func rank(_ plan: MealPlanModel) -> String { MealPlanningManager.foldRank(plan) }
    private func fold(_ kept: MealPlanModel, _ others: [MealPlanModel]) -> MealPlanModel {
        MealPlanningManager.foldTwins(kept, others)
    }

    /// Dates are fixed: neither rule reads today.
    private func plan(id: UUID = UUID(), planned: TimeInterval = 0, cooked: Bool = false, weekly: Bool = false,
                      reminder: TimeInterval? = nil) -> MealPlanModel {
        MealPlanModel(
            id: id, recipeId: UUID(), recipeName: "Curry", date: Date(timeIntervalSince1970: 0), mealTime: .dinner,
            isCompleted: cooked, isRecurring: weekly, createdDate: Date(timeIntervalSince1970: planned),
            reminderTime: reminder.map(Date.init(timeIntervalSince1970:))
        )
    }

    @Test func aCookedPlanIsKeptOverANewerUncookedOne() {
        #expect(rank(plan(planned: 1_000, cooked: true)) < rank(plan(planned: 2_000)))
    }

    @Test func aPickedPlanIsKeptOverACookedWeeklyCopy() {
        #expect(rank(plan(planned: 1_000)) < rank(plan(planned: 2_000, cooked: true, weekly: true)))
    }

    /// 9 s and 1,790,000,000 s differ in digits, so an unpadded number would sort them the wrong way round as text.
    @Test(arguments: [(older: 1_000.0, newer: 1_000.01), (older: 9.0, newer: 1_790_000_000.0)])
    func theMostRecentlyPlannedIsKept(older: TimeInterval, newer: TimeInterval) {
        #expect(rank(plan(planned: newer)) < rank(plan(planned: older)))
    }

    @Test func theIdBreaksATie() throws {
        let low = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        let high = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
        #expect(rank(plan(id: low)) < rank(plan(id: high)))
    }

    @Test func theKeptPlanStaysWeeklyIfAnyTwinWas() {
        #expect(fold(plan(), [plan(), plan(weekly: true)]).isRecurring)
    }

    @Test func theKeptPlansOwnReminderStays() {
        let folded = fold(plan(reminder: 200), [plan(reminder: 100)])
        #expect(folded.reminderTime == Date(timeIntervalSince1970: 200))
    }

    /// The order rows arrive in differs per device, so it can't decide the reminder.
    @Test(arguments: [[300.0, 100.0], [100.0, 300.0]])
    func theEarliestTwinReminderIsTakenInAnyOrder(times: [TimeInterval]) {
        let folded = fold(plan(), times.map { plan(reminder: $0) })
        #expect(folded.reminderTime == Date(timeIntervalSince1970: 100))
    }

    @Test func twinsWithNothingToAddLeaveTheKeptPlanAsItWas() {
        let kept = plan()
        #expect(fold(kept, [plan()]) == kept)
    }
}
