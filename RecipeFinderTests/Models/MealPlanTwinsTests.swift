import Foundation
import Testing
@testable import RecipeFinder

/// Two devices planning the same night make two rows for one slot: which one every device keeps, and what it takes
/// from the other.
@Suite("Same-night plans from two devices")
struct MealPlanTwinsTests {
    private func rank(_ plan: MealPlanModel) -> String { plan.twinRank }
    private func fold(_ kept: MealPlanModel, _ others: [MealPlanModel]) -> MealPlanModel {
        kept.foldingIn(others)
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

    /// Planned at 0 s the rank's number has 14 digits, later ones 13: unpadded, they'd sort the wrong way round as text.
    @Test(arguments: [(older: 1_000.0, newer: 1_000.01), (older: 0.0, newer: 1_790_000_000.0)])
    func theMostRecentlyPlannedIsKept(older: TimeInterval, newer: TimeInterval) {
        #expect(rank(plan(planned: newer)) < rank(plan(planned: older)))
    }

    @Test func theIdBreaksATie() throws {
        let low = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001"))
        let high = try #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002"))
        #expect(rank(plan(id: low)) < rank(plan(id: high)))
    }

    /// The usual fold: the cooked plan is the one kept, so an uncooked twin mustn't clear its Made it.
    @Test func aCookedKeptPlanStaysCooked() {
        #expect(fold(plan(cooked: true), [plan()]).isCompleted)
    }

    @Test func aWeeklyKeptPlanStaysWeekly() {
        #expect(fold(plan(weekly: true), [plan()]).isRecurring)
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
