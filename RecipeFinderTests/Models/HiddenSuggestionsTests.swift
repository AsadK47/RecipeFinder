import Testing
import Foundation
@testable import RecipeFinder

/// Diet D (owner #30): Discover's chip says how many recipes the cook's food preferences hide ("12 hidden") and opens
/// them, each with its reason. A recipe is listed exactly when `FoodPreferenceMatcher.fits` leaves it out of the feed.
@Suite("HiddenSuggestions")
struct HiddenSuggestionsTests {

    private static func recipe(_ name: String, _ ingredients: [String]) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes", cookingTime: "20 minutes",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private static let library = [
        recipe("Pancakes", ["milk", "2 eggs", "plain flour"]),
        recipe("Mushroom Risotto", ["arborio rice", "chestnut mushrooms", "olive oil"]),
        recipe("Carrot Salad", ["carrots", "olive oil", "lemon"]),
        recipe("Beef Stew", ["beef", "carrots", "onion"]),
        recipe("Mystery Dish", [])
    ]

    @Test("lists exactly the recipes the feed leaves out")
    func listsExactlyTheLeftOut() {
        let preferences = FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["mushrooms"])
        let hidden = HiddenSuggestions(recipes: Self.library, preferences: preferences)
        let shown = Set(FoodPreferenceMatcher.suggestions(from: Self.library, for: preferences).map(\.id))
        let expected = Set(Self.library.map(\.id)).subtracting(shown)
        #expect(Set(hidden.entries.map(\.id)) == expected)
        #expect(hidden.count == 4)
        #expect(!hidden.entries.contains { $0.recipe.name == "Carrot Salad" })
    }

    @Test("each entry says why, in the Recipes card's words")
    func eachEntrySaysWhy() {
        let preferences = FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["mushrooms"])
        let reasons = Dictionary(
            uniqueKeysWithValues: HiddenSuggestions(recipes: Self.library, preferences: preferences)
                .entries.map { ($0.recipe.name, $0.reason) }
        )
        #expect(reasons["Pancakes"] == "Has milk")
        #expect(reasons["Mushroom Risotto"] == "Has mushrooms")
        #expect(reasons["Beef Stew"] == "Not vegetarian")
        #expect(reasons["Mystery Dish"] == "Can't check")
    }

    @Test("listed by name, so the sheet reads like an index")
    func sortedByName() {
        let preferences = FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["mushrooms"])
        let names = HiddenSuggestions(recipes: Self.library, preferences: preferences).entries.map(\.recipe.name)
        #expect(names == ["Beef Stew", "Mushroom Risotto", "Mystery Dish", "Pancakes"])
    }

    @Test("the chip's words: \"1 hidden\", \"4 hidden\"; nothing when none are hidden")
    func countLabel() {
        let one = HiddenSuggestions(recipes: Self.library, preferences: FoodPreferences(dislikes: ["beef"]))
        #expect(one.countLabel == "1 hidden")
        #expect(one.spokenCountLabel == "1 recipe hidden")
        let four = HiddenSuggestions(
            recipes: Self.library,
            preferences: FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["mushrooms"])
        )
        #expect(four.countLabel == "4 hidden")
        #expect(four.spokenCountLabel == "4 recipes hidden")
        let none = HiddenSuggestions(recipes: Self.library, preferences: FoodPreferences(dislikes: ["anchovies"]))
        #expect(none.entries.isEmpty)
        #expect(none.countLabel == nil)
        #expect(none.spokenCountLabel == nil)
    }

    @Test("no preferences hide nothing")
    func noPreferencesHideNothing() {
        let hidden = HiddenSuggestions(recipes: Self.library, preferences: .empty)
        #expect(hidden.entries.isEmpty)
        #expect(hidden.countLabel == nil)
        #expect(HiddenSuggestions.none.entries.isEmpty)
    }
}
