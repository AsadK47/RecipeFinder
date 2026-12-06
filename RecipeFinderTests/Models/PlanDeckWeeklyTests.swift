import Testing
import Foundation
@testable import RecipeFinder

/// Plan my week counts weekly (repeating) dinners: a weekly dish from an earlier week isn't dealt again for another
/// night, and only weekly dinners whose weekday falls on the shown week count.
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

    @Test func aWeeklyDinnersDishIsNotDealtForAnotherNight() {
        let bread = recipe("Banana bread")
        let curry = recipe("Curry")
        let week = (0..<7).map(day)
        let plans = PlanDeck.weekPlans([], recurring: [weekly(bread, on: day(-1))], week: week, calendar: cal)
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
        let plans = PlanDeck.weekPlans([], recurring: [weekly(bread, on: day(-1))], week: (0..<7).map(day), calendar: cal)
        #expect(plans.map(\.date) == [day(6)])
        #expect(plans.map(\.recipeId) == [bread.id])
    }

    @Test func aWeeklyDinnerStartingAfterTheWeekDoesNotCount() {
        let bread = recipe("Banana bread")
        let plans = PlanDeck.weekPlans([], recurring: [weekly(bread, on: day(13))], week: (0..<7).map(day), calendar: cal)
        #expect(plans.isEmpty)
    }

    @Test func aWeeklyDinnerAlreadyOnTheWeekIsNotCountedTwice() {
        let bread = recipe("Banana bread")
        let copy = MealPlanModel(recipeId: bread.id, recipeName: bread.name, date: day(6), mealTime: .dinner)
        let plans = PlanDeck.weekPlans([copy], recurring: [weekly(bread, on: day(-1))], week: (0..<7).map(day),
                                       calendar: cal)
        #expect(plans.count == 1)
    }

    @Test func aNightWithAnotherDinnerKeepsIt() {
        let bread = recipe("Banana bread")
        let curry = recipe("Curry")
        let sunday = MealPlanModel(recipeId: curry.id, recipeName: curry.name, date: day(6), mealTime: .dinner)
        let plans = PlanDeck.weekPlans([sunday], recurring: [weekly(bread, on: day(-1))], week: (0..<7).map(day),
                                       calendar: cal)
        #expect(plans.map(\.recipeId) == [curry.id])
    }

    @Test func theSameDishAtLunchStillLeavesTheWeeklyDinner() {
        let bread = recipe("Banana bread")
        let lunch = MealPlanModel(recipeId: bread.id, recipeName: bread.name, date: day(6), mealTime: .lunch)
        let plans = PlanDeck.weekPlans([lunch], recurring: [weekly(bread, on: day(-1))], week: (0..<7).map(day),
                                       calendar: cal)
        #expect(PlanDeck.emptyDinnerDays(week: (0..<7).map(day), plans: plans, today: day(0), calendar: cal)
            == (0..<6).map(day))
    }
}
