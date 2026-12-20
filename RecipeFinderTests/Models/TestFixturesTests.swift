import Testing
import Foundation
@testable import RecipeFinder

@Suite("TestFixtures")
struct TestFixturesTests {
    @Test("A default fixture recipe is a plain, unrated, uncooked 2-serving main")
    func defaultRecipe() {
        let recipe = TestFixtures.recipe()
        #expect(recipe.name == "Dinner")
        #expect(recipe.category == "Main")
        #expect(recipe.difficulty == "Basic")
        #expect(recipe.prepTime == "10 minutes")
        #expect(recipe.cookingTime == "20 minutes")
        #expect(recipe.baseServings == 2)
        #expect(recipe.currentServings == 2)
        #expect(recipe.ingredients.isEmpty)
        #expect(recipe.instructions.isEmpty)
        #expect(recipe.notes.isEmpty)
        #expect(recipe.imageName == nil)
        #expect(!recipe.isFavorite)
        #expect(!recipe.isSampleRecipe)
        #expect(recipe.cookCount == 0)
        #expect(recipe.rating == 0)
        #expect(recipe.prePrepInstructions.isEmpty)
        #expect(recipe.tags.isEmpty)
        #expect(recipe.lastCookedAt == nil)
        #expect(recipe.cuisine == nil)
        #expect(recipe.photoNames.isEmpty)
        #expect(recipe.sourceText == nil)
    }

    @Test("Every named field passes through to its own place on the recipe")
    func passesFieldsThrough() {
        let id = UUID()
        let cooked = Date(timeIntervalSince1970: 1_000)
        let recipe = TestFixtures.recipe(
            id: id, name: "Dal", category: "Side", difficulty: "Expert", prepTime: "5 minutes", cookingTime: "1 hour",
            baseServings: 4, currentServings: 6, ingredients: TestFixtures.ingredients(["lentils"]),
            prePrepInstructions: ["Soak"], instructions: ["Simmer"], notes: "Spicy", imageName: "dal.jpg",
            isFavorite: true, tags: ["quick"], isSampleRecipe: true, cookCount: 3, lastCookedAt: cooked, rating: 5,
            cuisine: "Indian", photoNames: ["p1"], sourceText: "Dal text"
        )
        #expect(recipe.id == id)
        #expect(recipe.name == "Dal")
        #expect(recipe.category == "Side")
        #expect(recipe.difficulty == "Expert")
        #expect(recipe.prepTime == "5 minutes")
        #expect(recipe.cookingTime == "1 hour")
        #expect(recipe.baseServings == 4)
        #expect(recipe.currentServings == 6)
        #expect(recipe.ingredients.count == 1)
        #expect(recipe.prePrepInstructions == ["Soak"])
        #expect(recipe.instructions == ["Simmer"])
        #expect(recipe.notes == "Spicy")
        #expect(recipe.imageName == "dal.jpg")
        #expect(recipe.isFavorite)
        #expect(recipe.tags == ["quick"])
        #expect(recipe.isSampleRecipe)
        #expect(recipe.cookCount == 3)
        #expect(recipe.lastCookedAt == cooked)
        #expect(recipe.rating == 5)
        #expect(recipe.cuisine == "Indian")
        #expect(recipe.photoNames == ["p1"])
        #expect(recipe.sourceText == "Dal text")
    }

    @Test("Ingredient names become one of each, with no unit")
    func ingredientsFromNames() {
        let ingredients = TestFixtures.ingredients(["onion", "garlic"])
        #expect(ingredients.map { $0.name } == ["Onion", "Garlic"])
        #expect(ingredients.allSatisfy { $0.baseQuantity == 1 && $0.unit.isEmpty })
    }
}
