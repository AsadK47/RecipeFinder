import Foundation
import os
import Testing
@testable import RecipeFinder

/// Groceries' "From your plan" card counts a weekly meal before Discover or Plan has copied it into the week, and hears
/// about a plan that arrives from iCloud.
@MainActor
@Suite("The week's shopping counts weekly meals and new plans")
struct WeekShoppingWeeklyMealsTests {
    private let recipe = RecipeModel(
        name: "Dal", category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "20 min",
        baseServings: 2, ingredients: [Ingredient(baseQuantity: 200, unit: "g", name: "lentils")],
        prePrepInstructions: [], instructions: [], notes: ""
    )

    /// A fixed afternoon (26 December 2026), away from any clock change.
    private let now = Date(timeIntervalSinceReferenceDate: 820_000_000)

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: now)) ?? .distantPast
    }

    private func dinner(on offset: Int, weekly: Bool = false, servings: Int = 2, cooked: Bool = false) -> MealPlanModel {
        var plan = MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: day(offset), mealTime: .dinner,
                                 servings: servings, isRecurring: weekly)
        plan.isCompleted = cooked
        return plan
    }

    private func manager(_ store: InMemoryMealPlanStore) throws -> MealPlanningManager {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        // iCloud on, so a reload takes what the store holds, as it does after an import.
        storage.set(true, forKey: SyncPreference.key)
        return TestManagers.mealPlanning(storage: storage, mealPlanStore: store)
    }

    private func grams(_ plans: [MealPlanModel]) throws -> Int {
        let summary = try manager(InMemoryMealPlanStore(plans)).weekShoppingSummary(forWeekStarting: now, recipes: [recipe])
        return summary.items.reduce(0) { $0 + $1.quantity }
    }

    /// Six days back is tomorrow's weekday; one day back is the seventh day's, the one a new morning brings in.
    @Test("A weekly dinner not copied in yet is shopped for, whichever day it falls on", arguments: [-7, -6, -3, -1])
    func aWeeklyDinnerCountsBeforeItsCopy(offset: Int) throws {
        #expect(try grams([dinner(on: offset, weekly: true, servings: 4, cooked: true)]) == 400)
    }

    @Test("A weekly dinner already copied in counts once")
    func aCopiedWeeklyDinnerCountsOnce() throws {
        #expect(try grams([dinner(on: -7, weekly: true), dinner(on: 0, weekly: true)]) == 200)
    }

    @Test("A weekly dinner whose copy is cooked isn't shopped for again")
    func aCookedCopyIsNotShoppedFor() throws {
        #expect(try grams([dinner(on: -7, weekly: true), dinner(on: 0, weekly: true, cooked: true)]) == 0)
    }

    /// Made it marks stored plans only; a copy not stored yet knows it was cooked from the recipe's last cook.
    @Test("A weekly dinner cooked today before its copy is stored isn't shopped for")
    func aWeeklyDinnerCookedBeforeItsCopyIsNotShoppedFor() throws {
        var cooked = recipe
        cooked.lastCookedAt = now
        let sut = try manager(InMemoryMealPlanStore([dinner(on: -7, weekly: true)]))
        #expect(sut.weekShoppingSummary(forWeekStarting: now, recipes: [cooked]).mealsCovered == 0)
    }

    @Test("A dish cooked today and planned again for tonight is shopped for")
    func aDishPlannedAgainAfterCookingIsShoppedFor() throws {
        var cooked = recipe
        cooked.lastCookedAt = now
        let sut = try manager(InMemoryMealPlanStore([dinner(on: 0)]))
        #expect(sut.weekShoppingSummary(forWeekStarting: now, recipes: [cooked]).mealsCovered == 1)
    }

    @Test("A past dinner that isn't weekly isn't shopped for")
    func aPastOneOffIsNotShoppedFor() throws {
        #expect(try grams([dinner(on: -7)]) == 0)
    }

    /// Looking must not plan anything: mid-import it could bring back a weekly meal taken off on another device.
    @Test("Working out the shopping stores no plan")
    func lookingStoresNothing() throws {
        let store = InMemoryMealPlanStore([dinner(on: -7, weekly: true)])
        let sut = try manager(store)
        let writes = store.writeCount
        let summary = sut.weekShoppingSummary(forWeekStarting: now, recipes: [recipe])
        #expect(summary.mealsCovered == 1)
        #expect(sut.mealPlans.count == 1)
        #expect(store.writeCount == writes)
    }

    /// A one-off in two days and a weekly meal from the past: both come from another device while Groceries is open.
    @Test("A plan arriving from iCloud changes what a screen showing the shopping watches", arguments: [(2, false), (-3, true)])
    func anArrivingPlanIsHeard(offset: Int, weekly: Bool) throws {
        let store = InMemoryMealPlanStore()
        let sut: any MealPlanningManaging = try manager(store)
        let changed = OSAllocatedUnfairLock(initialState: false)
        let before = withObservationTracking {
            sut.weekShoppingPlans(from: now)
        } onChange: { changed.withLock { $0 = true } }

        store.plans.append(dinner(on: offset, weekly: weekly))
        (sut as? MealPlanningManager)?.reload()

        #expect(changed.withLock { $0 })
        #expect(before.isEmpty)
        #expect(sut.weekShoppingPlans(from: now).count == 1)
    }
}
