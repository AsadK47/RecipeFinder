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
    }

    @Test("Named fields pass through to the recipe")
    func passesFieldsThrough() {
        let recipe = TestFixtures.recipe(name: "Dal", baseServings: 4, tags: ["quick"], cuisine: "Indian", sourceText: "Dal")
        #expect(recipe.name == "Dal")
        #expect(recipe.currentServings == 4)
        #expect(recipe.tags == ["quick"])
        #expect(recipe.cuisine == "Indian")
        #expect(recipe.sourceText == "Dal")
    }

    @Test("Ingredient names become one of each, with no unit")
    func ingredientsFromNames() {
        let ingredients = TestFixtures.ingredients(["onion", "garlic"])
        #expect(ingredients.map { $0.name } == ["onion", "garlic"])
        #expect(ingredients.allSatisfy { $0.baseQuantity == 1 && $0.unit.isEmpty })
    }
}
