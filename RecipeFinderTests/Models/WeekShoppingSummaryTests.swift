import Foundation
import Testing
@testable import RecipeFinder

/// The sums behind Groceries' "From your plan": which meals count, how amounts add up, and in what order.
@Suite("Week shopping summary")
struct WeekShoppingSummaryTests {
    private func summary(_ meals: [MealPlanModel], _ recipes: [RecipeModel]) -> WeekShoppingSummary {
        WeekShoppingSummary(meals: meals, recipes: recipes)
    }

    private func recipe(_ name: String, baseServings: Int = 2, _ grams: [(String, Double)]) -> RecipeModel {
        TestFixtures.recipe(
            name: name, baseServings: baseServings,
            ingredients: grams.map { Ingredient(baseQuantity: $0.1, unit: "g", name: $0.0) }
        )
    }

    /// The date is fixed: these sums never read it (the manager picks the week).
    private func dinner(_ recipe: RecipeModel, servings: Int = 2, cooked: Bool = false) -> MealPlanModel {
        MealPlanModel(
            recipeId: recipe.id, recipeName: recipe.name, date: Date(timeIntervalSince1970: 0), mealTime: .dinner,
            servings: servings, isCompleted: cooked
        )
    }

    @Test func amountsAddUpInTheOrderFirstNeeded() {
        let cake = recipe("Cake", [("flour", 200), ("sugar", 50)])
        let icing = recipe("Icing", [("sugar", 25), ("butter", 100)])
        let result = summary([dinner(cake), dinner(icing)], [icing, cake])
        #expect(result.items.map(\.quantity) == [200, 75, 100])
        #expect(result.items.map(\.unit) == ["g", "g", "g"])
        #expect(result.mealsCovered == 2)
    }

    @Test func eachMealScalesToItsOwnServingsBeforeAdding() {
        let cake = recipe("Cake", baseServings: 2, [("flour", 200)])
        let result = summary([dinner(cake, servings: 4), dinner(cake, servings: 1)], [cake])
        #expect(result.items.map(\.quantity) == [500])
    }

    @Test("Spoonfuls ask for one, and leave a count of the same food alone, in either order",
          arguments: [(["tbsp", "tbsp"], 1), (["", "tbsp"], 3), (["tbsp", ""], 3), (["tbsp", "", "tsp", ""], 6)]
              as [([String], Int)])
    func spoonfulsAskForOne(units: [String], needed: Int) {
        let recipes = units.map { unit in
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: 3, unit: unit, name: "Garlic")])
        }
        let result = summary(recipes.map { dinner($0, servings: $0.baseServings) }, recipes)
        #expect(result.items.map(\.quantity) == [needed])
        #expect(result.items.map(\.unit) == [""])
    }

    @Test func pickledOnionsDoNotAddUpWithFreshOnes() {
        let recipes = [("onions, pickled", 4.0), ("onions", 1)].map { name, count in
            TestFixtures.recipe(ingredients: [Ingredient(baseQuantity: count, unit: "", name: name)])
        }
        let result = summary(recipes.map { dinner($0, servings: $0.baseServings) }, recipes)
        #expect(result.items.map(\.name) == ["Pickled Onions", "Onions"])
        #expect(result.items.map(\.quantity) == [4, 1])
    }

    @Test func aGoneRecipeIsNamedOnceAndTheRestStillCounts() {
        let cake = recipe("Cake", [("flour", 200)])
        let gone = recipe("Trifle", [("custard", 300)])
        let alsoGone = recipe("Crumble", [("apples", 300)])
        let result = summary(
            [dinner(gone), dinner(cake), dinner(alsoGone), dinner(gone)], [cake]
        )
        #expect(result.missingRecipeNames == ["Trifle", "Crumble"])
        #expect(result.items.map(\.quantity) == [200])
        #expect(result.mealsCovered == 1)
    }

    @Test func aCookedMealIsNeitherShoppedForNorMissing() {
        let cake = recipe("Cake", [("flour", 200)])
        let gone = recipe("Trifle", [("custard", 300)])
        let result = summary([dinner(cake, cooked: true), dinner(gone, cooked: true)], [cake])
        #expect(result == WeekShoppingSummary(items: [], mealsCovered: 0, missingRecipeNames: []))
    }
}
