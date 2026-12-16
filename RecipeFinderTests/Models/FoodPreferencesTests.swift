import Testing
import Foundation
@testable import RecipeFinder

/// The `FoodPreferences` value: the feed chip's words, dislikes, implied allergens and decoding older blobs.
@Suite("FoodPreferences")
struct FoodPreferencesTests {

    @Test("the chip names what's left out", arguments: [
        (FoodPreferences(avoid: [.treeNuts, .milk]), "Without: dairy, nuts"),
        (FoodPreferences(diets: [.vegetarian]), "Vegetarian"),
        (FoodPreferences(diets: [.vegan], avoid: [.peanuts]), "Vegan · without: peanuts"),
        (FoodPreferences(diets: [.glutenFree, .dairyFree]), "Without: gluten, dairy"),
        (FoodPreferences(dislikes: ["Mushrooms"]), "Without: mushrooms"),
        (FoodPreferences(avoid: [.celery, .eggs, .fish, .mustard]), "Without: celery, eggs, fish +1"),
        (FoodPreferences(diets: [.dairyFree], avoid: [.milk]), "Without: dairy"),
        (FoodPreferences(diets: [.vegetarian, .vegan, .pescatarian]), "Vegan")
    ])
    func summary(preferences: FoodPreferences, expected: String) {
        #expect(preferences.summary == expected)
    }

    @Test("nothing chosen, or only blank dislikes, shows no chip")
    func noSummary() {
        #expect(FoodPreferences.empty.summary == nil)
        #expect(FoodPreferences(dislikes: [" "]).summary == nil)
        #expect(FoodPreferences(dislikes: [" "]).isEmpty)
        #expect(FoodPreferences.empty.isEmpty)
    }

    @Test("gluten-free and dairy-free imply their allergens")
    func impliedAllergens() {
        let prefs = FoodPreferences(diets: [.glutenFree, .dairyFree, .vegetarian], avoid: [.sesame])
        #expect(prefs.excludedAllergens == [.cerealsWithGluten, .milk, .sesame])
    }

    @Test("dislikes are trimmed and kept once, whatever the case")
    func addDislike() {
        var prefs = FoodPreferences()
        let added = prefs.addDislike("  coriander ")
        let repeated = prefs.addDislike("Coriander")
        let blank = prefs.addDislike("   ")
        #expect(added)
        #expect(!repeated)
        #expect(!blank)
        #expect(prefs.dislikes == ["coriander"])
        #expect(FoodPreferences(dislikes: ["olives", " ", "Olives", "capers"]).cleanDislikes == ["olives", "capers"])
    }

    @Test("FSA's 14 allergens and five diets, no religious diets")
    func choices() {
        #expect(FoodPreferences.Allergen.allCases.count == 14)
        #expect(FoodPreferences.Diet.allCases.map(\.title)
            == ["Vegetarian", "Vegan", "Pescatarian", "Gluten-free", "Dairy-free"])
    }

    @Test("round-trips through JSON, and an older blob missing fields still decodes")
    func codable() throws {
        let prefs = FoodPreferences(diets: [.vegan], avoid: [.sesame], dislikes: ["olives"])
        let data = try JSONEncoder().encode(prefs)
        #expect(try JSONDecoder().decode(FoodPreferences.self, from: data) == prefs)
        let older = try #require(#"{"diets":["vegetarian"]}"#.data(using: .utf8))
        #expect(try JSONDecoder().decode(FoodPreferences.self, from: older) == FoodPreferences(diets: [.vegetarian]))
        let newer = try #require(#"{"avoid":["sesame","kiwi"],"diets":["vegan","raw"]}"#.data(using: .utf8))
        #expect(try JSONDecoder().decode(FoodPreferences.self, from: newer)
            == FoodPreferences(diets: [.vegan], avoid: [.sesame]))
    }

    /// Privacy 4.2 says preferences choose suggestions, filter Recipes while Fits you is on and mark each recipe;
    /// the screen that collects them says the same (CHALLENGES 2026-12-15 [Copy]).
    @Test("the preferences screen and Discover card name every place preferences change")
    func copyNamesEveryUse() {
        #expect(FoodPreferencesCopy.dietWhy.contains("Discover"))
        #expect(FoodPreferencesCopy.dietWhy.contains("Plan my week"))
        #expect(FoodPreferencesCopy.dietWhy.contains("Fits you"))
        #expect(FoodPreferencesCopy.dietWhy.hasSuffix(RecipeFilterCriteria.dietaryFootnote))
        #expect(FoodPreferencesCopy.avoidWhy.contains("on the recipe"))
        #expect(FoodPreferencesCopy.avoidWhy.contains("Fits you"))
        #expect(FoodPreferencesCopy.avoidWhy.hasSuffix("Always check labels."))
        #expect(FoodPreferencesCopy.cardBody.contains("Recipes"))
        #expect(FoodPreferencesCopy.cardBody.contains("Plan"))
        #expect(FoodPreferencesCopy.cardBody.contains("Stays on your device"))
        #expect(FoodPreferencesCopy.footer.contains("Stays on your device"))
    }
}
