import Testing
import Foundation
@testable import RecipeFinder

@Suite("PantryExpirySuggestions")
struct PantryExpirySuggestionsTests {

    // MARK: - Fixtures

    private func recipe(name: String = "Test Recipe", ingredientNames: [String]) -> RecipeModel {
        RecipeModel(
            name: name,
            category: "Test",
            difficulty: "Easy",
            prepTime: "10 min",
            cookingTime: "20 min",
            baseServings: 4,
            currentServings: 4,
            ingredients: ingredientNames.map { Ingredient(baseQuantity: 1.0, unit: "", name: $0) },
            prePrepInstructions: [],
            instructions: [],
            notes: ""
        )
    }

    private func inventoryItem(name: String, daysUntilExpiry: Int) -> KitchenInventoryModel {
        KitchenInventoryModel(
            name: name,
            category: .produce,
            quantity: 1,
            unit: "piece",
            expiryDate: Calendar.current.date(byAdding: .day, value: daysUntilExpiry, to: Date())
        )
    }

    // MARK: - No expiring items

    @Test("Returns empty when no inventory items expire within 3 days")
    func returnsEmptyWhenNoExpiringItems() {
        let r = recipe(ingredientNames: ["chicken", "tomato"])
        let farAway = inventoryItem(name: "Chicken", daysUntilExpiry: 30)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [farAway], preferences: .empty)
        #expect(results.isEmpty)
    }

    @Test("Returns empty when inventory is empty")
    func returnsEmptyWhenInventoryIsEmpty() {
        let r = recipe(ingredientNames: ["chicken"])
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [], preferences: .empty)
        #expect(results.isEmpty)
    }

    @Test("Returns empty when no recipe uses an expiring item")
    func returnsEmptyWhenNoRecipeMatchesExpiringItems() {
        let r = recipe(ingredientNames: ["pasta", "cheese"])
        let expiring = inventoryItem(name: "Salmon", daysUntilExpiry: 1)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [expiring], preferences: .empty)
        #expect(results.isEmpty)
    }

    // MARK: - Matching recipes

    @Test("Returns recipe whose ingredient matches an expiring item")
    func returnsMatchingRecipeForExpiringItem() {
        let r = recipe(name: "Chicken Stir Fry", ingredientNames: ["chicken breast", "peppers"])
        let expiring = inventoryItem(name: "Chicken Breast", daysUntilExpiry: 1)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [expiring], preferences: .empty)
        #expect(results.count == 1)
        #expect(results.first?.recipe.name == "Chicken Stir Fry")
    }

    @Test("Populates expiringItems with the matched inventory name")
    func populatesExpiringItemsCorrectly() {
        let r = recipe(ingredientNames: ["chicken breast", "peppers"])
        let expiring = inventoryItem(name: "Chicken Breast", daysUntilExpiry: 2)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [expiring], preferences: .empty)
        #expect(results.first?.expiringItems == ["Chicken Breast"])
    }

    @Test("Excludes non-matching recipes when one expiring item is present")
    func excludesNonMatchingRecipes() {
        let matching = recipe(name: "Salmon Bowl", ingredientNames: ["salmon", "rice"])
        let nonMatching = recipe(name: "Pasta", ingredientNames: ["pasta", "cheese"])
        let expiring = inventoryItem(name: "Salmon", daysUntilExpiry: 2)
        let results = PantryExpirySuggestions.matches(
            recipes: [matching, nonMatching],
            inventoryItems: [expiring],
            preferences: .empty
        )
        #expect(results.count == 1)
        #expect(results.first?.recipe.name == "Salmon Bowl")
    }

    @Test("Only lists expiring items in the match, not items with distant expiry")
    func expiringItemsExcludesNonExpiringInventory() {
        let r = recipe(ingredientNames: ["salmon", "tomato", "pasta"])
        let expiringSalmon = inventoryItem(name: "Salmon", daysUntilExpiry: 1)
        let freshPasta = inventoryItem(name: "Pasta", daysUntilExpiry: 100)
        let results = PantryExpirySuggestions.matches(
            recipes: [r],
            inventoryItems: [expiringSalmon, freshPasta],
            preferences: .empty
        )
        #expect(results.first?.expiringItems == ["Salmon"])
    }

    // MARK: - Cap

    @Test("Returns at most maxSuggestions results")
    func capsAtMaxSuggestions() {
        let recipes = (0..<10).map { recipe(name: "Recipe \($0)", ingredientNames: ["chicken"]) }
        let expiring = inventoryItem(name: "Chicken", daysUntilExpiry: 1)
        let results = PantryExpirySuggestions.matches(recipes: recipes, inventoryItems: [expiring], preferences: .empty)
        #expect(results.count <= PantryExpirySuggestions.maxSuggestions)
    }

    // MARK: - Edge cases

    @Test("Item expiring today (0 days) is included")
    func includesItemExpiringToday() {
        let r = recipe(ingredientNames: ["beef"])
        let expiringToday = inventoryItem(name: "Beef", daysUntilExpiry: 0)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [expiringToday], preferences: .empty)
        #expect(results.count == 1)
    }

    @Test("Already-expired item (negative days) is excluded from suggestions")
    func excludesAlreadyExpiredItems() {
        let r = recipe(ingredientNames: ["beef"])
        let expired = inventoryItem(name: "Beef", daysUntilExpiry: -1)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [expired], preferences: .empty)
        #expect(results.isEmpty)
    }

    @Test("Item expiring in exactly 3 days is included")
    func includesItemExpiringInThreeDays() {
        let r = recipe(ingredientNames: ["milk"])
        let threeDays = inventoryItem(name: "Milk", daysUntilExpiry: 3)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [threeDays], preferences: .empty)
        #expect(results.count == 1)
    }

    @Test("Item expiring in 4 days is excluded")
    func excludesItemExpiringInFourDays() {
        let r = recipe(ingredientNames: ["milk"])
        let fourDays = inventoryItem(name: "Milk", daysUntilExpiry: 4)
        let results = PantryExpirySuggestions.matches(recipes: [r], inventoryItems: [fourDays], preferences: .empty)
        #expect(results.isEmpty)
    }

    // MARK: - Food preferences

    @Test("Leaves out a recipe that clashes with the cook's food preferences")
    func leavesOutRecipeClashingWithPreferences() {
        let satay = recipe(name: "Chicken Satay", ingredientNames: ["chicken", "peanuts"])
        let stirFry = recipe(name: "Chicken Stir Fry", ingredientNames: ["chicken", "peppers"])
        let expiring = inventoryItem(name: "Chicken", daysUntilExpiry: 1)
        let results = PantryExpirySuggestions.matches(
            recipes: [satay, stirFry], inventoryItems: [expiring], preferences: FoodPreferences(avoid: [.peanuts])
        )
        #expect(results.map(\.recipe.name) == ["Chicken Stir Fry"])
    }

    @Test("A clashing recipe doesn't take a slot from one that fits")
    func clashingRecipesDoNotUseUpSlots() {
        // Satays match two expiring items, so they'd outrank the fitting recipe if they weren't filtered first.
        let expiring = [inventoryItem(name: "Chicken", daysUntilExpiry: 1), inventoryItem(name: "Rice", daysUntilExpiry: 1)]
        let clashing = (1...PantryExpirySuggestions.maxSuggestions).map {
            recipe(name: "Satay \($0)", ingredientNames: ["chicken", "peanuts", "rice"])
        }
        let fitting = recipe(name: "Roast Chicken", ingredientNames: ["chicken"])
        let results = PantryExpirySuggestions.matches(
            recipes: clashing + [fitting], inventoryItems: expiring, preferences: FoodPreferences(avoid: [.peanuts])
        )
        #expect(results.map(\.recipe.name) == ["Roast Chicken"])
    }

    @Test("No preferences keeps every matching recipe")
    func noPreferencesKeepsEverything() {
        let satay = recipe(name: "Chicken Satay", ingredientNames: ["chicken", "peanuts"])
        let expiring = inventoryItem(name: "Chicken", daysUntilExpiry: 1)
        let results = PantryExpirySuggestions.matches(recipes: [satay], inventoryItems: [expiring], preferences: .empty)
        #expect(results.map(\.recipe.name) == ["Chicken Satay"])
    }
}
