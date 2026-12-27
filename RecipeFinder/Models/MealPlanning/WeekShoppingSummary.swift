import Foundation

/// Aggregated weekly shopping needs; ingredient lines are normalized and merged by name + unit, carrying the
/// real summed quantity and unit (not a meal count) so Groceries' "From your plan" keeps amounts like the per-recipe path.
struct WeekShoppingSummary: Equatable {
    struct Item: Equatable {
        let name: String
        let quantity: Int
        let unit: String
        /// Spoonfuls, pinches and "to taste" alone: a jar or bottle covers them all, so they never add up.
        var isCupboardMeasure = false
        /// The recipe says which kind ("sugar, brown"), which the buy name drops: never one food with another kind.
        var namesItsKind = false

        /// This and `other`, the same food in the same unit, as one thing to buy: counts add up, and a spoonful is
        /// covered by that count. Spoonfuls name a kind if either does, so that kind is never covered; an amount does only
        /// if both do, because the ordinary part of it still covers a spoonful.
        func combined(with other: Item) -> Item {
            guard isCupboardMeasure == other.isCupboardMeasure else {
                let amount = isCupboardMeasure ? other : self
                return Item(name: name, quantity: amount.quantity, unit: unit, namesItsKind: amount.namesItsKind)
            }
            if isCupboardMeasure {
                return Item(name: name, quantity: quantity, unit: unit, isCupboardMeasure: true,
                            namesItsKind: namesItsKind || other.namesItsKind)
            }
            return Item(name: name, quantity: quantity + other.quantity, unit: unit,
                        namesItsKind: namesItsKind && other.namesItsKind)
        }

        /// Whether this is a spoonful of one of `foods` (`SpoonfulCover` keys), so there's nothing more to buy for it.
        func isSpoonful(ofAny foods: Set<String>) -> Bool {
            isCupboardMeasure && !namesItsKind && foods.contains(IngredientNormalizer.strictFoodKey(name))
        }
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
        var needed: [Key: Item] = [:]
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
                if let first = needed[key] {
                    needed[key] = first.combined(with: line)
                } else {
                    needed[key] = line
                    itemOrder.append(key)
                }
            }
        }

        self.init(
            items: itemOrder.compactMap { needed[$0] },
            mealsCovered: mealsCovered,
            missingRecipeNames: missingRecipeNames
        )
    }
}
