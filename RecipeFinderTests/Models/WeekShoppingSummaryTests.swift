import Foundation
import Testing
@testable import RecipeFinder

/// The sums behind Groceries' "From your plan": which meals count, how amounts add up, and in what order.
@MainActor
@Suite("Week shopping summary")
struct WeekShoppingSummaryTests {
    /// Monday 16 June 2025, so no weekday, first weekday or clock change moves a meal out of the week.
    private let monday = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_750_075_200))

    private func summary(_ meals: [MealPlanModel], _ recipes: [RecipeModel]) throws -> WeekShoppingSummary {
        let planner = TestManagers.mealPlanning(storage: try TestFixtures.storage())
        for meal in meals { planner.addMealPlan(meal) }
        return planner.weekShoppingSummary(forWeekStarting: monday, recipes: recipes)
    }

    private func recipe(_ name: String, baseServings: Int = 2, _ grams: [(String, Double)]) -> RecipeModel {
        TestFixtures.recipe(
            name: name, baseServings: baseServings,
            ingredients: grams.map { Ingredient(baseQuantity: $0.1, unit: "g", name: $0.0) }
        )
    }

    /// `night` counts days from the first; one dinner a night, so no meal replaces another.
    private func dinner(_ recipe: RecipeModel, night: Int, servings: Int = 2, cooked: Bool = false) throws -> MealPlanModel {
        let date = try #require(Calendar.current.date(byAdding: .day, value: night, to: monday))
        return MealPlanModel(
            recipeId: recipe.id, recipeName: recipe.name, date: date, mealTime: .dinner,
            servings: servings, isCompleted: cooked
        )
    }

    @Test func amountsAddUpInTheOrderFirstNeeded() throws {
        let cake = recipe("Cake", [("flour", 200), ("sugar", 50)])
        let icing = recipe("Icing", [("sugar", 25), ("butter", 100)])
        let result = try summary([dinner(cake, night: 0), dinner(icing, night: 1)], [icing, cake])
        #expect(result.items.map(\.quantity) == [200, 75, 100])
        #expect(result.items.map(\.unit) == ["g", "g", "g"])
        #expect(result.mealsCovered == 2)
    }

    @Test func eachMealScalesToItsOwnServingsBeforeAdding() throws {
        let cake = recipe("Cake", baseServings: 2, [("flour", 200)])
        let result = try summary([dinner(cake, night: 0, servings: 4), dinner(cake, night: 1, servings: 1)], [cake])
        #expect(result.items.map(\.quantity) == [500])
    }

    @Test func aGoneRecipeIsNamedOnceAndTheRestStillCounts() throws {
        let cake = recipe("Cake", [("flour", 200)])
        let gone = recipe("Trifle", [("custard", 300)])
        let alsoGone = recipe("Crumble", [("apples", 300)])
        let result = try summary(
            [dinner(gone, night: 0), dinner(cake, night: 1), dinner(alsoGone, night: 2), dinner(gone, night: 3)], [cake]
        )
        #expect(result.missingRecipeNames == ["Trifle", "Crumble"])
        #expect(result.items.map(\.quantity) == [200])
        #expect(result.mealsCovered == 1)
    }

    @Test func aCookedMealIsNeitherShoppedForNorMissing() throws {
        let cake = recipe("Cake", [("flour", 200)])
        let gone = recipe("Trifle", [("custard", 300)])
        let result = try summary([dinner(cake, night: 0, cooked: true), dinner(gone, night: 1, cooked: true)], [cake])
        #expect(result == WeekShoppingSummary(items: [], mealsCovered: 0, missingRecipeNames: []))
    }
}
