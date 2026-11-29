import Foundation

/// Discover's one slim line at the top ("Tonight: Dal · Cook"): tonight's planned dinner while it's still to cook.
/// Nothing planned, or already cooked (ticked, or its recipe cooked today without Made it, as on Plan), shows nothing.
enum TonightDinner {
    /// `plans` are today's; the first open dinner whose recipe is still in the library.
    static func toCook(plans: [MealPlanModel], recipes: [RecipeModel], calendar: Calendar = .current) -> RecipeModel? {
        plans
            .filter { $0.mealTime == .dinner && !$0.wasCooked(in: recipes, calendar: calendar) }
            .lazy
            .compactMap { $0.recipe(in: recipes) }
            .first
    }
}
