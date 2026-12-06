import Testing
import Foundation
@testable import RecipeFinder

/// Plan my week counts weekly (repeating) dinners not yet copied into the shown nights, the way `openPlanDeck` builds
/// them (`weeklyCopies`, as propagation would): a weekly dish isn't dealt again for another night, and its night is taken.
@Suite struct PlanDeckWeeklyTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        return cal
    }()

    /// Monday 16 Nov 2026 + `offset` days (Sun = 6, previous Sunday = -1).
    private func day(_ offset: Int) -> Date {
        let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 16)) ?? Date()
        return cal.date(byAdding: .day, value: offset, to: monday) ?? monday
    }

    private func recipe(_ name: String) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "0 min",
            cookingTime: "25 min", baseServings: 2, ingredients: [],
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private func weekly(_ recipe: RecipeModel, on date: Date) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: date, mealTime: .dinner, isRecurring: true)
    }

    /// What `openPlanDeck` passes the deck: the shown plans plus the weekly copies propagation would add.
    private func weekPlans(_ plans: [MealPlanModel], recurring: [MealPlanModel]) -> [MealPlanModel] {
        plans + MealPlanningManager.weeklyCopies(of: plans + recurring, forWeekStarting: day(0), calendar: cal)
    }

    @Test func aWeeklyDinnersDishIsNotDealtForAnotherNight() {
        let bread = recipe("Banana bread")
        let curry = recipe("Curry")
        let plans = weekPlans([], recurring: [weekly(bread, on: day(-1))])
        var deck = PlanDeck(days: [day(0), day(1)], recipes: [bread, curry], plannedThisWeek: plans,
                            expiringItemNames: [], seed: 7, calendar: cal)
        var dealt: [String] = []
        while let card = deck.current {
            dealt.append(card.recipe.name)
            deck.skipNight()
        }
        #expect(!dealt.contains("Banana bread"))
        #expect(dealt.contains("Curry"))
    }

    @Test func aWeeklyDinnerLandsOnItsWeekdayInTheShownWeek() {
        let bread = recipe("Banana bread")
        let plans = weekPlans([], recurring: [weekly(bread, on: day(-1))])
        #expect(plans.map(\.date) == [day(6)])
        #expect(plans.map(\.recipeId) == [bread.id])
    }

    @Test func aWeeklyDinnerStartingAfterTheWeekDoesNotCount() {
        let bread = recipe("Banana bread")
        let plans = weekPlans([], recurring: [weekly(bread, on: day(13))])
        #expect(plans.isEmpty)
    }

    @Test func aWeeklyDinnerAlreadyOnTheWeekIsNotCountedTwice() {
        let bread = recipe("Banana bread")
        let copy = MealPlanModel(recipeId: bread.id, recipeName: bread.name, date: day(6), mealTime: .dinner)
        let plans = weekPlans([copy], recurring: [weekly(bread, on: day(-1))])
        #expect(plans.count == 1)
    }

    @Test func aNightWithAnotherDinnerKeepsIt() {
        let bread = recipe("Banana bread")
        let curry = recipe("Curry")
        let sunday = MealPlanModel(recipeId: curry.id, recipeName: curry.name, date: day(6), mealTime: .dinner)
        let plans = weekPlans([sunday], recurring: [weekly(bread, on: day(-1))])
        #expect(plans.map(\.recipeId) == [curry.id])
    }

    @Test func theSameDishAtLunchStillLeavesTheWeeklyDinner() {
        let bread = recipe("Banana bread")
        let lunch = MealPlanModel(recipeId: bread.id, recipeName: bread.name, date: day(6), mealTime: .lunch)
        let plans = weekPlans([lunch], recurring: [weekly(bread, on: day(-1))])
        #expect(PlanDeck.emptyDinnerDays(week: (0..<7).map(day), plans: plans, today: day(0), calendar: cal)
            == (0..<6).map(day))
    }
}
