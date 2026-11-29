import Foundation

/// Whether a recipe fits the cook's `FoodPreferences`. Stub — implemented after the red run.
enum FoodPreferenceMatcher {

    static func allergens(in text: String) -> Set<FoodPreferences.Allergen> { [] }

    static func fits(_ recipe: RecipeModel, _ preferences: FoodPreferences) -> Bool { true }

    static func suggestions(from recipes: [RecipeModel], for preferences: FoodPreferences) -> [RecipeModel] { recipes }
}
