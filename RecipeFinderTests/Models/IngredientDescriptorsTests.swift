import Testing
@testable import RecipeFinder

/// Pins how each of the four readers treats descriptor words ("chopped", "fresh") — name cleanup, nutrition lookup,
/// similar-recipe matching and the importer's ingredient-line test — so sharing one word list changes none of them.
@Suite("Ingredient descriptors")
struct IngredientDescriptorsTests {

    /// The words all four readers share.
    static let everyReaderWords = ["chopped", "diced", "grated", "minced", "sliced", "fresh", "dried"]
    /// Shared by name cleanup, nutrition and the importer (similar-recipe matching keeps these as food words).
    static let preparationWords = everyReaderWords + ["shredded", "frozen", "canned"]

    @Test("Name cleanup drops each preparation word and keeps it as the prep note", arguments: preparationWords)
    func nameCleanup(word: String) {
        #expect(IngredientNameFormatter.extractMainName("\(word) carrots") == "carrots")
        #expect(IngredientNameFormatter.extractPreparationNotes("\(word) carrots") == word)
    }

    @Test("Nutrition key drops each preparation word", arguments: preparationWords + ["crushed", "tinned"])
    func nutritionKey(word: String) {
        // "large" stops name cleanup's leading strip, so the nutrition list itself has to drop the word.
        #expect(NutritionDatabase.normalize("large \(word) carrots") == "carrots")
    }

    @Test("Importer reads each preparation word as an ingredient line", arguments: preparationWords + ["crushed", "whole", "ground"])
    func importerLine(word: String) {
        #expect(RecipeParser.isIngredientLine(word))
    }

    @Test("Importer still skips a method line")
    func importerSkipsMethodLine() {
        #expect(!RecipeParser.isIngredientLine("Preheat the oven"))
    }

    @Test("Similar-recipe words skip the shared descriptors but keep frozen, canned and shredded")
    func similarRecipeWords() {
        let recipe = TestFixtures.recipe(ingredients: TestFixtures.ingredients([
            Self.everyReaderWords.joined(separator: " ") + " carrots",
            "frozen canned shredded",
        ]))
        #expect(DiscoveryPool.keyWords(recipe) == ["carrots", "frozen", "canned", "shredded"])
    }
}
