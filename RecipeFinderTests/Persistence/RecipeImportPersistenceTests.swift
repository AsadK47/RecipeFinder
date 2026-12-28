import Testing
import Foundation
@testable import RecipeFinder

/// Integration across the import → persistence seam: a page parsed by the real pipeline, built into a `RecipeModel`, saved and fetched back — proving builder mapping and Core Data encode/decode of ingredient/step arrays preserve the recipe.
@MainActor
@Suite struct RecipeImportPersistenceTests {

    @Test func importedWebRecipeSavesAndReloadsIntact() async throws {
        let source = "https://example.com/garlic-butter-chicken"
        let url = try #require(URL(string: source))
        let pipeline = RecipeImportPipeline(fetcher: TestFixtures.FakeFetcher(url: source, body: RecipeHTMLFixtures.modernWordPressBlog))
        let controller = PersistenceController(inMemory: true)
        #expect(controller.isStoreLoaded)

        let outcome = try await pipeline.fetchAndParse(from: url)
        let built = RecipeImportBuilder().build(from: outcome.data)
        controller.saveRecipeModel(built)

        let fetched = controller.fetchRecipes()
        #expect(fetched.count == 1)
        let stored = try #require(fetched.first)
        #expect(stored.name == "Garlic Butter Chicken")
        #expect(stored.baseServings == 4)
        #expect(stored.ingredients.count == 5)
        #expect(stored.instructions.count == 3)
        #expect(stored.instructions.first?.contains("Pat the chicken dry") == true)
        // buildNotes stamps the source URL and description into notes.
        #expect(stored.notes.contains(source))
        #expect(stored.notes.contains("Juicy pan-seared"))

        // Fidelity, not just counts: every ingredient's quantity + unit + name and the full instruction/
        // pre-prep text must survive the Core Data JSON encode/decode round-trip. A count-only check (as this
        // test originally had) would stay green through a serialization regression — the trap class we hit before.
        #expect(stored.ingredients.map(\.name) == built.ingredients.map(\.name))
        #expect(stored.ingredients.map(\.baseQuantity) == built.ingredients.map(\.baseQuantity))
        #expect(stored.ingredients.map(\.unit) == built.ingredients.map(\.unit))
        #expect(stored.instructions == built.instructions)
        #expect(stored.prePrepInstructions == built.prePrepInstructions)
    }

    // MARK: - mergeRecipes duplicate detection

    @Test func mergeRecipes_withSameId_doesNotDuplicate() throws {
        let controller = PersistenceController(inMemory: true)
        let id = UUID()
        controller.saveRecipeModel(recipe("Soup", id: id))

        try controller.mergeRecipes([recipe("Soup Renamed", id: id)])

        let all = controller.fetchRecipes()
        #expect(all.count == 1)
        #expect(all.first?.name == "Soup")   // original preserved
    }

    @Test func mergeRecipes_withSameName_doesNotDuplicate() throws {
        let controller = PersistenceController(inMemory: true)
        controller.saveRecipeModel(recipe("Chicken Soup"))

        // Different UUID but same normalised name — should be suppressed.
        try controller.mergeRecipes([recipe("  chicken soup  ")])

        #expect(controller.fetchRecipes().count == 1)
        #expect(controller.fetchRecipes().first?.name == "Chicken Soup")
    }

    @Test func mergeRecipes_withGenuinelyNewRecipes_addsAll() throws {
        let controller = PersistenceController(inMemory: true)
        controller.saveRecipeModel(recipe("Soup"))

        try controller.mergeRecipes([recipe("Stew"), recipe("Pie")])

        #expect(controller.fetchRecipes().count == 3)
    }

    @Test func mergeRecipes_doesNotModifyExistingRecipeFields() throws {
        let controller = PersistenceController(inMemory: true)
        let id = UUID()
        controller.saveRecipeModel(recipe("Lasagne", id: id))

        // Same id with a different name: merge must leave the existing record alone.
        try controller.mergeRecipes([recipe("Lasagne Updated", id: id)])

        let fetched = controller.fetchRecipes().first { $0.id == id }
        #expect(fetched?.name == "Lasagne")
    }

    /// Without the unreadable ids the 0 is the cook's own edit and replaces the sample's amount.
    @Test func mergeRecipes_keepsAnUntouchedSamplesAmountWhenTheBackupsIsUnreadable() throws {
        var starter = try #require(SeedRecipeProvider.recipes.first)
        starter.isSampleRecipe = true
        let line = try #require(starter.ingredients.firstIndex { $0.baseQuantity > 0 })
        let good = starter.ingredients[line]
        var backup = starter
        backup.ingredients[line] = good.withAmount(0, unit: good.unit)

        func amountAfterRestore(unreadable: Set<UUID>) throws -> Double? {
            let controller = PersistenceController(inMemory: true)
            controller.saveRecipeModel(starter)
            try controller.mergeRecipes([backup], unreadableAmounts: unreadable)
            return controller.fetchRecipes().first { $0.id == starter.id }?.ingredients[line].baseQuantity
        }

        #expect(try amountAfterRestore(unreadable: [good.id]) == good.baseQuantity)
        #expect(try amountAfterRestore(unreadable: []) == 0)
    }

    @Test func mergeRecipes_withSameId_restoresCooksFavouriteAndRating() throws {
        let controller = PersistenceController(inMemory: true)
        let id = UUID()
        controller.saveRecipeModel(recipe("Soup", id: id))
        var backup = recipe("Soup", id: id)
        backup.cookCount = 3
        backup.isFavorite = true
        backup.rating = 4

        try controller.mergeRecipes([backup])

        let fetched = controller.fetchRecipes().first { $0.id == id }
        #expect(fetched?.cookCount == 3)
        #expect(fetched?.isFavorite == true)
        #expect(fetched?.rating == 4)
        #expect(controller.fetchRecipes().count == 1)
    }

    @Test func mergeRecipes_intoEmptyStore_savesAll() throws {
        let controller = PersistenceController(inMemory: true)

        try controller.mergeRecipes([recipe("A"), recipe("B"), recipe("C")])

        #expect(controller.fetchRecipes().count == 3)
    }

    private func recipe(_ name: String, id: UUID = UUID()) -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: name, prepTime: "5 minutes", cookingTime: "10 minutes", instructions: ["Cook"]
        )
    }
}
