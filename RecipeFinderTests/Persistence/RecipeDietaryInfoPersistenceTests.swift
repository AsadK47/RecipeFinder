import Testing
import CoreData
import Foundation
@testable import RecipeFinder

/// Regression for the dietaryInfo and isSampleRecipe fields once absent from the schema — both were silently dropped on save, making dietary filters return 0 results after a restart.
@MainActor
@Suite("RecipeDietaryInfo persistence")
struct RecipeDietaryInfoPersistenceTests {

    private func makeRecipe(
        dietary: DietaryInfo,
        isSample: Bool = false
    ) -> RecipeModel {
        TestFixtures.recipe(
            name: "Test Recipe", difficulty: "Easy", prepTime: "5 min", cookingTime: "10 min",
            ingredients: [.init(baseQuantity: 1, unit: "cup", name: "flour")], instructions: ["Step one."],
            dietaryInfo: dietary, isSampleRecipe: isSample
        )
    }

    @Test("vegetarian flag survives a save/fetch round-trip")
    func vegetarianRoundTrip() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo(isVegetarian: true))
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.dietaryInfo.isVegetarian == true)
        #expect(loaded.dietaryInfo.isVegan == false)
    }

    @Test("vegan flag survives a save/fetch round-trip")
    func veganRoundTrip() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo(isVegetarian: true, isVegan: true))
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.dietaryInfo.isVegetarian == true)
        #expect(loaded.dietaryInfo.isVegan == true)
    }

    @Test("gluten-free flag survives a save/fetch round-trip")
    func glutenFreeRoundTrip() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo(isGlutenFree: true))
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.dietaryInfo.isGlutenFree == true)
    }

    @Test("all dietary flags survive a save/fetch round-trip")
    func allFlagsRoundTrip() throws {
        let store = PersistenceController(inMemory: true)
        let info = DietaryInfo(isVegetarian: true, isVegan: true, isGlutenFree: true, isDairyFree: true, isNutFree: true)
        let recipe = makeRecipe(dietary: info)
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.dietaryInfo.isVegetarian)
        #expect(loaded.dietaryInfo.isVegan)
        #expect(loaded.dietaryInfo.isGlutenFree)
        #expect(loaded.dietaryInfo.isDairyFree)
        #expect(loaded.dietaryInfo.isNutFree)
    }

    @Test("recipe with no dietary flags loads with all-false DietaryInfo")
    func noDietaryFlagsDefaultsToAllFalse() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo())
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(!loaded.dietaryInfo.isVegetarian)
        #expect(!loaded.dietaryInfo.isVegan)
        #expect(!loaded.dietaryInfo.isGlutenFree)
    }

    @Test("isSampleRecipe true survives a save/fetch round-trip")
    func isSampleRecipeRoundTrip() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo(), isSample: true)
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.isSampleRecipe == true)
    }

    @Test("isSampleRecipe false is preserved (not coerced to true)")
    func isSampleRecipeFalsePreserved() throws {
        let store = PersistenceController(inMemory: true)
        let recipe = makeRecipe(dietary: DietaryInfo(), isSample: false)
        store.saveRecipeModel(recipe)
        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.isSampleRecipe == false)
    }

    @Test("dietaryInfo survives an update (not just a create)")
    func dietaryInfoSurvivesUpdate() throws {
        let store = PersistenceController(inMemory: true)
        var recipe = makeRecipe(dietary: DietaryInfo())
        store.saveRecipeModel(recipe)

        recipe.dietaryInfo = DietaryInfo(isVegetarian: true, isGlutenFree: true)
        store.saveRecipeModel(recipe)

        let loaded = try #require(store.fetchRecipes().first)
        #expect(loaded.dietaryInfo.isVegetarian == true)
        #expect(loaded.dietaryInfo.isGlutenFree == true)
        #expect(loaded.dietaryInfo.isVegan == false)
    }

    /// A recipe whose stored dietary data can't be decoded still loads (with no dietary flags) — the miss is logged.
    @Test("unreadable dietary data loads the recipe with no dietary flags")
    func corruptDietaryDataLoadsWithDefaults() throws {
        let store = PersistenceController(inMemory: true)
        let object = NSEntityDescription.insertNewObject(
            forEntityName: PersistenceController.Entity.recipe, into: store.container.viewContext
        )
        object.setValue(UUID(), forKey: PersistenceController.RecipeKey.id)
        object.setValue("Broken Dietary", forKey: PersistenceController.RecipeKey.name)
        object.setValue(try JSONEncoder().encode([Ingredient]()), forKey: PersistenceController.RecipeKey.ingredients)
        object.setValue(Data("not json".utf8), forKey: PersistenceController.RecipeKey.dietaryInfo)

        let recipe = try #require(PersistenceController.mapToRecipeModel(object))

        #expect(recipe.name == "Broken Dietary")
        #expect(recipe.dietaryInfo == DietaryInfo())
    }
}
