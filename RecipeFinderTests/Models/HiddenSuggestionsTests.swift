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
        #expect(HiddenSuggestions.countLabel(1) == "1 hidden")
        #expect(HiddenSuggestions.spokenCountLabel(1) == "1 recipe hidden")
        #expect(HiddenSuggestions.countLabel(4) == "4 hidden")
        #expect(HiddenSuggestions.spokenCountLabel(4) == "4 recipes hidden")
        #expect(HiddenSuggestions.countLabel(0) == nil)
        #expect(HiddenSuggestions.spokenCountLabel(0) == nil)
    }

    /// On an Arabic phone the chip read "٣ hidden" (device digits inside English words).
    @Test("counts use Latin digits and a British thousands comma on every device (SHIP_BAR F10)",
          arguments: ["ar_EG", "fr_FR", "en_US"])
    func countLabelDigits(device: String) {
        let deviceLocale = Locale(identifier: device)
        #expect(HiddenSuggestions.countLabel(1_234, deviceLocale: deviceLocale) == "1,234 hidden")
        #expect(HiddenSuggestions.spokenCountLabel(1_234, deviceLocale: deviceLocale) == "1,234 recipes hidden")
        #expect(HiddenSuggestions.countLabel(3, deviceLocale: deviceLocale) == "3 hidden")
    }

    @Test("no preferences hide nothing")
    func noPreferencesHideNothing() {
        #expect(HiddenSuggestions(recipes: Self.library, preferences: .empty).entries.isEmpty)
        #expect(HiddenSuggestions.none.entries.isEmpty)
    }

    @MainActor @Test("the chip's count, from the feed's own pass, is the sheet's list length", arguments: [
        FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["mushrooms"]),
        FoodPreferences(dislikes: ["beef"]),
        FoodPreferences(dislikes: ["anchovies"]),
        FoodPreferences.empty
    ])
    func feedCountMatchesSheet(preferences: FoodPreferences) {
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: Self.library, kitchenItemNames: [], preferences: preferences)
        #expect(feed.leftOutCount == HiddenSuggestions(recipes: Self.library, preferences: preferences).count)
    }

    @MainActor @Test("show everything hides nothing: the count drops to zero")
    func showEverythingZeroesTheCount() {
        let feed = DiscoveryFeedModel(seed: 7)
        feed.update(recipes: Self.library, kitchenItemNames: [], preferences: FoodPreferences(dislikes: ["beef"]))
        #expect(feed.leftOutCount == 1)
        feed.update(recipes: Self.library, kitchenItemNames: [], preferences: .empty)
        #expect(feed.leftOutCount == 0)
    }
}
