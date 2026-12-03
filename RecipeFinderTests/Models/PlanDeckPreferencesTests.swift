import Testing
import Foundation
@testable import RecipeFinder

/// Plan my week honours the cook's food preferences (diet, allergens, dislikes) the same way Discover does
/// (`FoodPreferenceMatcher`): a clashing dish is never dealt, however well it scores.
@Suite struct PlanDeckPreferencesTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        return cal
    }()

    /// Monday 16 Nov 2026 + `offset` days.
    private func day(_ offset: Int) -> Date {
        let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 16)) ?? Date()
        return cal.date(byAdding: .day, value: offset, to: monday) ?? monday
    }

    private func recipe(_ name: String, category: String = "Main", ingredients: [String],
                        isFavorite: Bool = false, rating: Int = 0) -> RecipeModel {
        RecipeModel(
            name: name, category: category, difficulty: "Basic", prepTime: "0 min",
            cookingTime: "20 min", baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: "",
            isFavorite: isFavorite, rating: rating
        )
    }

    private func makeDeck(days: [Date], recipes: [RecipeModel], preferences: FoodPreferences) -> PlanDeck {
        PlanDeck(days: days, recipes: recipes, plannedThisWeek: [], expiringItemNames: [],
                 preferences: preferences, seed: 7, calendar: cal)
    }

    /// Every dish the deck deals, passing on each one until it runs out.
    private func dealtNames(_ deck: PlanDeck) -> [String] {
        var deck = deck
        var names: [String] = []
        while let card = deck.current, names.count < 50 {
            names.append(card.recipe.name)
            deck.skip()
        }
        return names
    }

    private var satay: RecipeModel {
        recipe("Chicken satay", ingredients: ["chicken thighs", "peanut butter", "lime"], isFavorite: true, rating: 5)
    }
    private var veg: RecipeModel { recipe("Veg rice", ingredients: ["rice", "peppers", "onion"]) }

    @Test func anAvoidedAllergenIsNeverDealtEvenAsTheBestScoringDish() {
        let deck = makeDeck(days: [day(1), day(2)], recipes: [satay, veg], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(deck.current?.recipe.name == "Veg rice")
        #expect(!dealtNames(deck).contains("Chicken satay"))
    }

    @Test func aDietLeavesOutDishesThatBreakIt() {
        let deck = makeDeck(days: [day(1)], recipes: [satay, veg], preferences: FoodPreferences(diets: [.vegetarian]))
        #expect(dealtNames(deck) == ["Veg rice"])
    }

    @Test func aDislikeLeavesOutDishesThatUseIt() {
        let deck = makeDeck(days: [day(1)], recipes: [satay, veg], preferences: FoodPreferences(dislikes: ["peppers"]))
        #expect(dealtNames(deck) == ["Chicken satay"])
    }

    @Test func noPreferencesDealsEveryDish() {
        let deck = makeDeck(days: [day(1)], recipes: [satay, veg], preferences: .empty)
        #expect(Set(dealtNames(deck)) == ["Chicken satay", "Veg rice"])
    }

    @Test func everyMainClashingDealsNoPuddingForDinner() {
        // The mains-only rule picks the pool from the whole library; preferences narrow it after.
        let brownie = recipe("Brownie", category: "Dessert", ingredients: ["cocoa", "sugar"])
        let deck = makeDeck(days: [day(1)], recipes: [satay, brownie], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(dealtNames(deck).isEmpty)
        #expect(deck.finishedCopy.message.contains("food preferences"))
    }

    @Test func aLibraryWithNoMainsStillOffersEveryDishThatFits() {
        let salad = recipe("Carrot salad", category: "Side", ingredients: ["carrots", "olive oil"])
        let nutty = recipe("Nut slaw", category: "Side", ingredients: ["cabbage", "peanuts"])
        let deck = makeDeck(days: [day(1)], recipes: [salad, nutty], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(dealtNames(deck) == ["Carrot salad"])
    }

    @Test func runningOutOfMainsDoesNotBlameFoodPreferencesForAPuddingTheyLeftOut() {
        let mousse = recipe("Peanut mousse", category: "Dessert", ingredients: ["peanut butter", "cream"])
        let deck = makeDeck(days: [day(1)], recipes: [veg, mousse], preferences: FoodPreferences(avoid: [.peanuts]))
        var finished = deck
        finished.skip()
        #expect(finished.isFinished)
        #expect(!finished.finishedCopy.message.contains("food preferences"))
    }

    @Test func whenNothingFitsTheDeckFinishesAndPointsAtFoodPreferences() {
        let deck = makeDeck(days: [day(1)], recipes: [satay], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(deck.isFinished)
        #expect(deck.finishedCopy.title == "That's every dish for now")
        #expect(deck.finishedCopy.message.contains("food preferences"))
    }

    @Test func finishedCopyMentionsFoodPreferencesOnlyWhenTheyLeftSomethingOut() {
        let deck = makeDeck(days: [day(1)], recipes: [], preferences: FoodPreferences(avoid: [.peanuts]))
        #expect(!deck.finishedCopy.message.contains("food preferences"))
    }
}
