import CoreData
import Foundation

/// `RecipeSaveParameters` and `populate`, the mapping onto a managed object used by saves, seeding, edits,
/// background updates and remote-change merging.
extension PersistenceController {

    struct RecipeSaveParameters {
        let id: UUID?
        let name: String
        let category: String
        let difficulty: String
        let prepTime: String
        let cookingTime: String
        let baseServings: Int
        let currentServings: Int
        let ingredients: [Ingredient]
        let prePrepInstructions: [String]
        let instructions: [String]
        let notes: String
        let imageName: String
        let isFavorite: Bool
        let isSampleRecipe: Bool
        let dietaryInfo: DietaryInfo
        let tags: [String]
        let cookCount: Int
        let lastCookedAt: Date?
        let rating: Int
        let cuisine: String?
        let photoNames: [String]
        let sourceText: String?

        init(from recipe: RecipeModel) {
            self.id = recipe.id
            self.name = recipe.name
            self.category = recipe.category
            self.difficulty = recipe.difficulty
            self.prepTime = recipe.prepTime
            self.cookingTime = recipe.cookingTime
            self.baseServings = recipe.baseServings
            self.currentServings = recipe.currentServings
            self.ingredients = recipe.ingredients
            self.prePrepInstructions = recipe.prePrepInstructions
            self.instructions = recipe.instructions
            self.notes = recipe.notes
            self.imageName = recipe.imageName ?? ""
            self.isFavorite = recipe.isFavorite
            self.isSampleRecipe = recipe.isSampleRecipe
            self.dietaryInfo = recipe.dietaryInfo
            // Backup additions and editor saves can carry blank, untidy or twin tags; store them the way the editor
            // shows them.
            self.tags = RecipeTagList.shown(recipe.tags)
            self.cookCount = recipe.cookCount
            self.lastCookedAt = recipe.lastCookedAt
            self.rating = recipe.rating
            self.cuisine = recipe.cuisine
            self.photoNames = recipe.photoNames
            self.sourceText = recipe.sourceText
        }
    }

    /// Maps `RecipeSaveParameters` onto a new or existing managed object (`saveRecipe`, `seedRecipes`, `updateRecipe`,
    /// `updateRecipesInBackground`, remote-change merging). Returns false only if ingredients can't be encoded.
    nonisolated static func populate(
        _ recipe: NSManagedObject,
        from parameters: RecipeSaveParameters
    ) -> Bool {
        let ingredientData: Data
        do {
            ingredientData = try JSONEncoder().encode(parameters.ingredients)
        } catch {
            persistenceLogger.error("❌ Failed to encode ingredients for recipe '\(parameters.name)': \(error.localizedDescription)")
            return false
        }

        recipe.setValue(parameters.id ?? UUID(), forKey: RecipeKey.id)
        recipe.setValue(parameters.name, forKey: RecipeKey.name)
        recipe.setValue(parameters.category, forKey: RecipeKey.category)
        recipe.setValue(parameters.difficulty, forKey: RecipeKey.difficulty)
        recipe.setValue(parameters.prepTime, forKey: RecipeKey.prepTime)
        recipe.setValue(parameters.cookingTime, forKey: RecipeKey.cookingTime)
        recipe.setValue(parameters.baseServings, forKey: RecipeKey.baseServings)
        recipe.setValue(parameters.currentServings, forKey: RecipeKey.currentServings)
        recipe.setValue(ingredientData, forKey: RecipeKey.ingredients)
        recipe.setValue(parameters.prePrepInstructions, forKey: RecipeKey.prePrepInstructions)
        recipe.setValue(parameters.instructions, forKey: RecipeKey.instructions)
        recipe.setValue(parameters.notes, forKey: RecipeKey.notes)
        recipe.setValue(parameters.imageName, forKey: RecipeKey.imageName)
        recipe.setValue(parameters.isFavorite, forKey: RecipeKey.isFavorite)
        recipe.setValue(parameters.isSampleRecipe, forKey: RecipeKey.isSampleRecipe)
        recipe.setValue(parameters.tags as NSArray, forKey: RecipeKey.tags)
        recipe.setValue(parameters.cookCount, forKey: RecipeKey.cookCount)
        recipe.setValue(parameters.lastCookedAt, forKey: RecipeKey.lastCookedAt)
        recipe.setValue(parameters.rating, forKey: RecipeKey.rating)
        recipe.setValue(parameters.cuisine, forKey: RecipeKey.cuisine)
        recipe.setValue(parameters.photoNames as NSArray, forKey: RecipeKey.photoNames)
        recipe.setValue(parameters.sourceText, forKey: RecipeKey.sourceText)
        do {
            recipe.setValue(try JSONEncoder().encode(parameters.dietaryInfo), forKey: RecipeKey.dietaryInfo)
        } catch {
            persistenceLogger.error("❌ Failed to encode dietary info for recipe '\(parameters.name)': \(error.localizedDescription)")
        }
        return true
    }
}
