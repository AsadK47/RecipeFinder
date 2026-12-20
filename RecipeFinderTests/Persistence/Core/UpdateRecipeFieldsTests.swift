import Testing
import Foundation
@testable import RecipeFinder

/// Characterises `updateRecipe` field by field, so it can share `populate` with saves without changing what it writes.
/// Two-copy writes: `RecipeCopyWriteTests.anEditReachesEveryCopy`.
@MainActor
@Suite("updateRecipe writes every content field")
struct UpdateRecipeFieldsTests {

    private let cookedAt = Date(timeIntervalSince1970: 1_700_000_000)

    private func original(id: UUID) -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: "Old", category: "Main", difficulty: "Basic", prepTime: "10 minutes",
            cookingTime: "20 minutes", baseServings: 2, currentServings: 2,
            ingredients: [Ingredient(baseQuantity: 1, unit: "cup", name: "rice")],
            prePrepInstructions: ["Soak"], instructions: ["Cook"], notes: "old notes",
            imageName: "RecipeImages/old.jpg", isFavorite: false, tags: ["old"], dietaryInfo: DietaryInfo(),
            isSampleRecipe: false, cookCount: 3, lastCookedAt: cookedAt, rating: 1, cuisine: "Thai",
            photoNames: ["RecipeImages/a.jpg"], sourceText: "old source"
        )
    }

    private func edited(id: UUID, imageName: String? = "RecipeImages/new.jpg") -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: "New", category: "Dessert", difficulty: "Advanced", prepTime: "5 minutes",
            cookingTime: "1 hour", baseServings: 4, currentServings: 6,
            ingredients: [Ingredient(baseQuantity: 2, unit: "g", name: "sugar")],
            prePrepInstructions: ["Chill"], instructions: ["Bake", "Cool"], notes: "new notes",
            imageName: imageName, isFavorite: true, tags: [" new ", "New", "quick"],
            dietaryInfo: DietaryInfo(isVegetarian: true, isGlutenFree: true),
            isSampleRecipe: true, cookCount: 9, lastCookedAt: cookedAt.addingTimeInterval(86_400), rating: 5,
            cuisine: "Italian", photoNames: ["RecipeImages/b.jpg", "RecipeImages/c.jpg"], sourceText: "new source"
        )
    }

    private func expectContent(_ stored: RecipeModel?, matches recipe: RecipeModel) {
        #expect(stored?.name == recipe.name)
        #expect(stored?.category == recipe.category)
        #expect(stored?.difficulty == recipe.difficulty)
        #expect(stored?.prepTime == recipe.prepTime)
        #expect(stored?.cookingTime == recipe.cookingTime)
        #expect(stored?.baseServings == recipe.baseServings)
        #expect(stored?.currentServings == recipe.currentServings)
        #expect(stored?.ingredients.map(\.name) == recipe.ingredients.map(\.name))
        #expect(stored?.ingredients.map(\.baseQuantity) == recipe.ingredients.map(\.baseQuantity))
        #expect(stored?.prePrepInstructions == recipe.prePrepInstructions)
        #expect(stored?.instructions == recipe.instructions)
        #expect(stored?.notes == recipe.notes)
        #expect(stored?.imageName == recipe.imageName)
        #expect(stored?.isFavorite == recipe.isFavorite)
        #expect(stored?.isSampleRecipe == recipe.isSampleRecipe)
        #expect(stored?.tags == RecipeTagList.shown(recipe.tags))
        #expect(stored?.dietaryInfo == recipe.dietaryInfo)
        #expect(stored?.rating == recipe.rating)
        #expect(stored?.cuisine == recipe.cuisine)
        #expect(stored?.photoNames == recipe.photoNames)
        #expect(stored?.sourceText == recipe.sourceText)
    }

    @Test("An edit writes every content field and keeps the stored cook history")
    func editWritesContentKeepsCookHistory() {
        let store = PersistenceController(inMemory: true)
        let id = UUID()
        #expect(store.saveRecipeModel(original(id: id)))

        #expect(store.updateRecipe(edited(id: id)))

        let stored = store.fetchRecipe(withId: id)
        expectContent(stored, matches: edited(id: id))
        #expect(stored?.cookCount == 3)
        #expect(stored?.lastCookedAt == cookedAt)
    }

    @Test("A restore (includingCookHistory) writes the recipe's cook history too")
    func restoreWritesCookHistory() {
        let store = PersistenceController(inMemory: true)
        let id = UUID()
        #expect(store.saveRecipeModel(original(id: id)))

        #expect(store.updateRecipe(edited(id: id), includingCookHistory: true))

        let stored = store.fetchRecipe(withId: id)
        expectContent(stored, matches: edited(id: id))
        #expect(stored?.cookCount == 9)
        #expect(stored?.lastCookedAt == cookedAt.addingTimeInterval(86_400))
    }

    @Test("Removing the hero photo stores no image, not an empty name")
    func removedHeroReadsBackAsNil() {
        let store = PersistenceController(inMemory: true)
        let id = UUID()
        #expect(store.saveRecipeModel(original(id: id)))

        #expect(store.updateRecipe(edited(id: id, imageName: nil)))

        #expect(store.fetchRecipe(withId: id)?.imageName == nil)
    }

    @Test("An unknown id writes nothing and reports false")
    func unknownIdIsRejected() {
        let store = PersistenceController(inMemory: true)

        #expect(store.updateRecipe(edited(id: UUID())) == false)

        #expect(store.fetchRecipes().isEmpty)
    }
}
