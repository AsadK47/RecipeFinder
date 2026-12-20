import Foundation
@testable import RecipeFinder

/// The one way tests build a plain `RecipeModel`: every field has a dull default, so a test names only the
/// fields its behaviour reads. Keep defaults stable — tests rely on them (pinned by `TestFixturesTests`).
enum TestFixtures {
    static func recipe(
        id: UUID = UUID(),
        name: String = "Dinner",
        category: String = "Main",
        difficulty: String = "Basic",
        prepTime: String = "10 minutes",
        cookingTime: String = "20 minutes",
        baseServings: Int = 2,
        currentServings: Int? = nil,
        ingredients: [Ingredient] = [],
        prePrepInstructions: [String] = [],
        instructions: [String] = [],
        notes: String = "",
        imageName: String? = nil,
        isFavorite: Bool = false,
        tags: [String] = [],
        dietaryInfo: DietaryInfo = DietaryInfo(),
        isSampleRecipe: Bool = false,
        cookCount: Int = 0,
        lastCookedAt: Date? = nil,
        rating: Int = 0,
        cuisine: String? = nil,
        photoNames: [String] = [],
        sourceText: String? = nil
    ) -> RecipeModel {
        RecipeModel(
            id: id, name: name, category: category, difficulty: difficulty,
            prepTime: prepTime, cookingTime: cookingTime,
            baseServings: baseServings, currentServings: currentServings,
            ingredients: ingredients, prePrepInstructions: prePrepInstructions, instructions: instructions,
            notes: notes, imageName: imageName, isFavorite: isFavorite, tags: tags, dietaryInfo: dietaryInfo,
            isSampleRecipe: isSampleRecipe, cookCount: cookCount, lastCookedAt: lastCookedAt, rating: rating,
            cuisine: cuisine, photoNames: photoNames, sourceText: sourceText
        )
    }

    /// One of each named food, no amount or unit ("1 × onion").
    static func ingredients(_ names: [String]) -> [Ingredient] {
        names.map { Ingredient(baseQuantity: 1, unit: "", name: $0) }
    }
}
