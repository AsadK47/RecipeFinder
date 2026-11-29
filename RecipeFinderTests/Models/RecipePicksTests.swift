import Testing
import Foundation
@testable import RecipeFinder

/// Shared picking rules: quick recipes and kitchen matches (Discover's chapters, Plan my week, taste).
@Suite struct RecipePicksTests {

    private func recipe(_ name: String, ingredients: [String] = [], prepTime: String = "5 min",
                        cookingTime: String = "10 min") -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: prepTime, cookingTime: cookingTime,
            baseServings: 2, ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    @Test func kitchenMatchesNeedHalfTheIngredientsBestCoverageFirst() {
        let best = recipe("Toast", ingredients: ["bread", "butter"])
        let half = recipe("Sandwich", ingredients: ["bread", "ham"])
        let tooFew = recipe("Stew", ingredients: ["bread", "beef", "carrot"])
        let matches = RecipePicks.kitchenMatches(recipes: [tooFew, half, best], kitchenItemNames: ["bread", "butter"])
        #expect(matches == [.init(recipe: best, have: 2, total: 2), .init(recipe: half, have: 1, total: 2)])
    }

    @Test func anEmptyKitchenMatchesNothing() {
        #expect(RecipePicks.kitchenMatches(recipes: [recipe("Toast", ingredients: ["bread"])], kitchenItemNames: [" "])
            .isEmpty)
    }

    @Test(arguments: [("5 min", "10 min", 15), ("10 min", "20 min", 30)])
    func upToHalfAnHourIsQuick(prep: String, cook: String, minutes: Int) {
        #expect(RecipePicks.quickMinutes(of: recipe("Q", prepTime: prep, cookingTime: cook)) == minutes)
    }

    @Test(arguments: [("10 min", "25 min"), ("", "")])
    func longerOrUntimedIsNotQuick(prep: String, cook: String) {
        #expect(RecipePicks.quickMinutes(of: recipe("Slow", prepTime: prep, cookingTime: cook)) == nil)
    }
}
