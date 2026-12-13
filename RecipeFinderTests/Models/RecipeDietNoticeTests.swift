import Testing
import Foundation
@testable import RecipeFinder

/// The recipe page's food line (owner #27): "Contains: …" read from the ingredients, and a clash warning that agrees
/// with `FoodPreferenceMatcher.fits` — the page warns exactly when Discover and Plan would leave the recipe out.
@Suite("RecipeDietNotice")
struct RecipeDietNoticeTests {

    typealias Allergen = FoodPreferences.Allergen

    private static func recipe(_ name: String = "Dinner", _ ingredients: [String]) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "10 minutes", cookingTime: "20 minutes",
            baseServings: 2,
            ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: ""
        )
    }

    private static func notice(_ ingredients: [String], name: String = "Dinner",
                               _ preferences: FoodPreferences = .empty) -> RecipeDietNotice {
        RecipeDietNotice(recipe: recipe(name, ingredients), preferences: preferences)
    }

    // MARK: - Contains line

    @Test("the contains line names the allergens in the FSA's order, in label words")
    func containsLineInFSAOrder() {
        let notice = Self.notice(["2 eggs", "whole milk", "plain flour", "walnuts"])
        #expect(notice.contains == [.cerealsWithGluten, .eggs, .milk, .treeNuts])
        #expect(notice.containsLine == "Contains: gluten, egg, milk, tree nuts")
    }

    @Test("the owner's example: milk and egg, in the FSA's order")
    func ownerExample() {
        #expect(Self.notice(["milk", "1 egg"]).containsLine == "Contains: egg, milk")
    }

    @Test("an allergen counted once though several lines name it")
    func allergenOnce() {
        #expect(Self.notice(["butter", "double cream", "cheddar"]).containsLine == "Contains: milk")
    }

    @Test("the title counts, as it does for Discover")
    func titleCounts() {
        #expect(Self.notice(["sugar"], name: "Peanut Brittle").contains == [.peanuts])
    }

    @Test("nothing found means no line — never a free-from claim")
    func nothingFoundNoLine() {
        let notice = Self.notice(["carrots", "olive oil", "salt"])
        #expect(notice.containsLine == nil)
        #expect(notice.warning == nil)
        #expect(notice.isEmpty)
    }

    @Test("no ingredients and nothing to check means nothing shown")
    func noIngredientsNoPreferences() {
        #expect(Self.notice([]).isEmpty)
    }

    @Test("no readable ingredients warns that it can't be checked — never a diet or allergen claim", arguments: [
        FoodPreferences(avoid: [.milk]),
        FoodPreferences(diets: [.vegetarian]),
        FoodPreferences(diets: [.vegan])
    ])
    func noIngredientsCannotCheck(preferences: FoodPreferences) {
        for ingredients in [[], ["See recipe"]] {
            let notice = Self.notice(ingredients, name: "Lentil soup", preferences)
            #expect(notice.warning == RecipeDietNotice.cannotCheckWarning)
            #expect(notice.clashes.isEmpty)
            #expect(notice.noneSpottedLine == nil)
        }
    }

    @Test("dislikes alone don't warn about unreadable ingredients")
    func dislikesOnlyNoCannotCheck() {
        #expect(Self.notice([], FoodPreferences(dislikes: ["olives"])).warning == nil)
    }

    @Test("checked and nothing spotted says so, without a free-from claim")
    func noneSpotted() {
        let notice = Self.notice(["carrots", "olive oil"], FoodPreferences(avoid: [.peanuts]))
        #expect(notice.warning == nil)
        #expect(notice.noneSpottedLine == "Nothing you avoid spotted in the ingredients.")
        #expect(!notice.isEmpty)
        #expect(notice.noneSpottedLine?.lowercased().contains("free") == false)
    }

    @Test("a clash replaces the nothing-spotted line")
    func clashNoNoneSpotted() {
        #expect(Self.notice(["peanuts"], FoodPreferences(avoid: [.peanuts])).noneSpottedLine == nil)
    }

    @Test("every allergen has a lower-case label word", arguments: Allergen.allCases)
    func labelWords(allergen: Allergen) {
        let name = RecipeDietNotice.name(allergen)
        #expect(!name.isEmpty)
        #expect(name == name.lowercased())
    }

    // MARK: - Clash warning

    @Test("an avoided allergen warns in the owner's words")
    func avoidedAllergenWarns() {
        let notice = Self.notice(["whole milk", "oats"], FoodPreferences(avoid: [.milk]))
        #expect(notice.warning == "Has milk – you avoid this")
    }

    @Test("no preferences, no warning")
    func noPreferencesNoWarning() {
        #expect(Self.notice(["whole milk"]).warning == nil)
    }

    @Test("an allergen the cook doesn't avoid doesn't warn")
    func otherAllergenNoWarning() {
        #expect(Self.notice(["whole milk"], FoodPreferences(avoid: [.peanuts])).warning == nil)
    }

    @Test("dairy-free and gluten-free warn through their allergens")
    func dietImpliedAllergens() {
        let notice = Self.notice(["butter", "plain flour"], FoodPreferences(diets: [.dairyFree, .glutenFree]))
        #expect(notice.warning == "Has gluten and milk – you avoid these")
    }

    @Test("an unmet diet names what it rules out", arguments: [
        (FoodPreferences.Diet.vegetarian, ["chicken thighs", "rice"], "Has non-vegetarian ingredients – you avoid this"),
        (.vegetarian, ["cod fillets", "rice"], "Has non-vegetarian ingredients – you avoid this"),
        // Parmesan is made with rennet: true to say "non-vegetarian", untrue to say "meat".
        (.vegetarian, ["50g parmesan", "basil"], "Has non-vegetarian ingredients – you avoid this"),
        (.pescatarian, ["bacon", "rice"], "Has non-pescatarian ingredients – you avoid this"),
        (.vegan, ["honey", "rice"], "Has non-vegan ingredients – you avoid this")
    ])
    func unmetDiet(diet: FoodPreferences.Diet, ingredients: [String], expected: String) {
        #expect(Self.notice(ingredients, FoodPreferences(diets: [diet])).warning == expected)
    }

    @Test("a kept diet doesn't warn", arguments: [
        (FoodPreferences.Diet.vegetarian, ["paneer", "spinach"]),
        (.pescatarian, ["salmon fillets", "lemon"]),
        (.vegan, ["chickpeas", "tahini"])
    ])
    func keptDiet(diet: FoodPreferences.Diet, ingredients: [String]) {
        #expect(Self.notice(ingredients, FoodPreferences(diets: [diet])).warning == nil)
    }

    @Test("a disliked food warns as typed, lower-cased")
    func dislikeWarns() {
        let notice = Self.notice(["chestnut mushrooms", "garlic"], FoodPreferences(dislikes: ["Mushrooms"]))
        #expect(notice.warning == "Has mushrooms – you avoid this")
    }

    @Test("allergen, diet and dislike list together, a word said once")
    func everythingTogether() {
        let preferences = FoodPreferences(diets: [.vegetarian], avoid: [.milk], dislikes: ["milk", "olives"])
        let notice = Self.notice(["chicken", "butter", "whole milk", "black olives"], preferences)
        #expect(notice.warning == "Has milk, non-vegetarian ingredients and olives – you avoid these")
    }

    @Test("a dislike in the plural is the same word as the allergen")
    func pluralDislikeSaidOnce() {
        let notice = Self.notice(["2 eggs"], FoodPreferences(avoid: [.eggs], dislikes: ["Eggs"]))
        #expect(notice.warning == "Has egg – you avoid this")
    }

    // MARK: - Agrees with Discover and Plan

    static let preferenceSets: [FoodPreferences] = [
        FoodPreferences(diets: [.vegetarian]),
        FoodPreferences(diets: [.vegan]),
        FoodPreferences(diets: [.pescatarian]),
        FoodPreferences(diets: [.glutenFree, .dairyFree]),
        FoodPreferences(avoid: [.peanuts, .treeNuts, .sesame]),
        FoodPreferences(avoid: [.eggs, .fish, .crustaceans, .molluscs]),
        FoodPreferences(avoid: [.celery, .mustard, .soya, .sulphites, .lupin]),
        FoodPreferences(dislikes: ["mushrooms", "coriander"])
    ]

    @Test("on every bundled recipe, the page warns exactly when Discover leaves it out",
          arguments: preferenceSets.indices)
    func agreesWithFits(index: Int) {
        let preferences = Self.preferenceSets[index]
        let recipes = BundledRecipeCatalog.load()
        #expect(recipes.count > 100)
        for recipe in recipes + [Self.recipe("Lentil soup", []), Self.recipe("Stew", ["See recipe"])] {
            let notice = RecipeDietNotice(recipe: recipe, preferences: preferences)
            let fits = FoodPreferenceMatcher.fits(recipe, preferences)
            #expect((notice.warning == nil) == fits, "\(recipe.name)")
        }
    }

    @Test("on every bundled recipe, the contains line holds every allergen a line names")
    func containsEveryLineAllergen() {
        for recipe in BundledRecipeCatalog.load() {
            let notice = RecipeDietNotice(recipe: recipe, preferences: .empty)
            for line in recipe.ingredients.map(\.name) {
                #expect(FoodPreferenceMatcher.allergens(in: line).isSubset(of: Set(notice.contains)), "\(line)")
            }
        }
    }

    // MARK: - Card mark (owner #28)

    @Test("the card mark names the first clash, with +N for the rest",
          arguments: [
            (["milk"], FoodPreferences(avoid: [.milk]), "Has milk"),
            (["milk", "1 egg"], FoodPreferences(avoid: [.milk, .eggs]), "Has egg +1"),
            (["chicken", "mushrooms"], FoodPreferences(diets: [.vegetarian], dislikes: ["mushrooms"]), "Not vegetarian +1"),
            ([], FoodPreferences(avoid: [.milk]), "Can't check")
          ])
    func cardMark(ingredients: [String], preferences: FoodPreferences, expected: String) {
        #expect(Self.notice(ingredients, preferences).cardMark == expected)
    }

    @Test("no card mark when nothing clashes or the cook has no preferences")
    func noCardMark() {
        #expect(Self.notice(["rice"], FoodPreferences(avoid: [.milk])).cardMark == nil)
        #expect(Self.notice(["milk"]).cardMark == nil)
    }

    @Test("on every bundled recipe, a card is marked exactly when Fits you would hide it",
          arguments: preferenceSets.indices)
    func cardMarksAgreeWithFits(index: Int) {
        let preferences = Self.preferenceSets[index]
        let recipes = BundledRecipeCatalog.load()
        let notices = RecipeDietNotice.cardNotices(for: recipes, preferences: preferences)
        for recipe in recipes {
            #expect((notices[recipe.id] == nil) == FoodPreferenceMatcher.fits(recipe, preferences), "\(recipe.name)")
        }
    }

    @Test("no card marks at all without food preferences")
    func noCardMarksWithoutPreferences() {
        #expect(RecipeDietNotice.cardNotices(for: BundledRecipeCatalog.load(), preferences: .empty).isEmpty)
    }

    @Test("VoiceOver hears the whole clash, not the card's short mark")
    func spokenCardMark() {
        let both = Self.notice(["milk", "1 egg"], FoodPreferences(avoid: [.milk, .eggs]))
        #expect(both.spokenCardMark == "Doesn't fit your food preferences: has egg and milk")
        let unknown = Self.notice([], FoodPreferences(avoid: [.milk]))
        #expect(unknown.spokenCardMark == "Ingredients not listed, can't check against your food preferences")
        #expect(Self.notice(["rice"], FoodPreferences(avoid: [.milk])).spokenCardMark == nil)
    }
}
