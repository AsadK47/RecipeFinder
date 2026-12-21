import Foundation

/// Aggregated weekly shopping needs; ingredient lines are normalized and merged by name + unit, carrying the
/// real summed quantity and unit (not a meal count) so Groceries' "From your plan" keeps amounts like the per-recipe path.
struct WeekShoppingSummary: Equatable {
    struct Item: Equatable {
        let name: String
        let quantity: Int
        let unit: String
    }

    let items: [Item]
    /// Planned meals whose recipe was found and contributed ingredients.
    let mealsCovered: Int
    /// Recipe names planned this week that no longer exist in the collection.
    let missingRecipeNames: [String]

    var isEmpty: Bool {
        items.isEmpty && missingRecipeNames.isEmpty
    }
}

extension WeekShoppingSummary {
    /// Adds up the ingredients of `meals` still to cook, each at its planned servings; a recipe is found by id, then
    /// by name, so a re-imported one still counts.
    init(meals: [MealPlanModel], recipes: [RecipeModel]) {
        // Merge by (name, unit) so amounts in the same unit sum and different units stay separate — reusing the
        // same per-ingredient mapping the single-recipe "add to groceries" path uses, so both carry real amounts.
        struct Key: Hashable { let name: String; let unit: String }
        var quantities: [Key: Int] = [:]
        var itemOrder: [Key] = []
        var mealsCovered = 0
        var missingRecipeNames: [String] = []

        for meal in meals where !meal.isCompleted {
            guard let recipe = meal.recipe(in: recipes) else {
                if !missingRecipeNames.contains(meal.recipeName) {
                    missingRecipeNames.append(meal.recipeName)
                }
                continue
            }

            mealsCovered += 1

            // Buy for the servings planned for this meal, not the recipe's base servings.
            let scaleFactor = recipe.baseServings > 0 ? Double(meal.servings) / Double(recipe.baseServings) : 1
            for ingredient in recipe.ingredients {
                guard let line = RecipeShoppingList.item(from: ingredient, scaleFactor: scaleFactor) else { continue }
                let key = Key(name: line.name, unit: line.unit)
                if quantities[key] == nil {
                    itemOrder.append(key)
                }
                quantities[key, default: 0] += line.quantity
            }
        }

        self.init(
            items: itemOrder.map { Item(name: $0.name, quantity: quantities[$0] ?? 0, unit: $0.unit) },
            mealsCovered: mealsCovered,
            missingRecipeNames: missingRecipeNames
        )
    }
}
