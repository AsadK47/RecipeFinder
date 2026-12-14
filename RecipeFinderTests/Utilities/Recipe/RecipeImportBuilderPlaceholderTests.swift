import Testing
import Foundation
@testable import RecipeFinder

/// The import builder must not fabricate placeholder content — empty ingredients
/// stay empty so the import flow can surface the gap for review.
@Suite("RecipeImportBuilder placeholders")
struct RecipeImportBuilderPlaceholderTests {

    private func makeData(rawIngredients: [String], instructions: [String]) -> RecipeImporter.ExtractedRecipeData {
        RecipeImporter.ExtractedRecipeData(
            name: "Test",
            description: nil,
            matchedIngredients: [],
            rawIngredients: rawIngredients,
            rawText: "",
            instructions: instructions,
            sourceURL: URL(string: "https://example.com/recipe")!,
            cookTimeMinutes: nil,
            prepTimeMinutes: nil,
            servings: nil,
            difficulty: nil,
            category: nil,
            cuisine: nil,
            imageURL: nil
        )
    }

    /// SHIP_BAR F10: the kept import line reads British on a US-region phone ("14 Dec 2026", not "Dec 14, 2026").
    @Test("import notes date the recipe day first")
    func importDateIsBritish() throws {
        var american = Calendar(identifier: .gregorian)
        american.locale = Locale(identifier: "en_US")
        american.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        let now = try #require(american.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
        let notes = RecipeImportBuilder().buildNotes(from: makeData(rawIngredients: [], instructions: []), now: now,
                                                     calendar: american)
        #expect(notes == "Imported · 14 Dec 2026\nhttps://example.com/recipe")
    }

    @Test("no ingredients → empty, not a 'See recipe' placeholder")
    func noFabricatedIngredient() {
        let recipe = RecipeImportBuilder().build(from: makeData(rawIngredients: [], instructions: ["Cook."]))
        #expect(recipe.ingredients.isEmpty)
    }

    @Test("real ingredients pass through")
    func realIngredientsKept() {
        let recipe = RecipeImportBuilder().build(from: makeData(rawIngredients: ["1 onion"], instructions: ["Cook."]))
        #expect(recipe.ingredients.count == 1)
    }
}
