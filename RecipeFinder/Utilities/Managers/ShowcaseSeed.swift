import Foundation

#if DEBUG
/// What `-seed-showcase` fills in for the App Store frames (`docs/APP-STORE.md` › Screenshots): a week of dinners from
/// different kitchens starting tonight, a grocery list from the first three with two lines ticked, and five rated
/// cooks in My Cookbook. All bundled recipes with a picture, picked by name; `ShowcaseSeedTests` fails if a name stops
/// matching the bundle.
enum ShowcaseSeed {
    struct Cook: Sendable {
        let name: String
        let rating: Int
        let daysAgo: Int
    }

    /// One per night from tonight; varied on purpose (Thai, Italian, North African, Indian, Mexican, Sichuan, Spanish).
    static let dinnerNames = [
        "Thai Green Curry Chicken (Gaeng Keow Waan)",
        "Classic Beef Ragu",
        "Air Fryer Honey Harissa Salmon",
        "Tarka Dhal",
        "Mexican Chicken Skewers with Rice and Picante Salsa",
        "Mapo Tofu",
        "Seafood Paella"
    ]
    /// Six of seven nights: a full week with one night left free reads like a real cook's plan.
    static let plannedNights = 6
    static let groceryRecipeCount = 3
    static let tickedGroceries = 2
    static let cookbook = [
        Cook(name: "Chicken Pad Thai", rating: 5, daysAgo: 1),
        Cook(name: "Lemon Drizzle Cake", rating: 5, daysAgo: 2),
        Cook(name: "Pressure Cooker Butter Chicken", rating: 4, daysAgo: 4),
        Cook(name: "American Pancakes", rating: 5, daysAgo: 5),
        Cook(name: "Roasted Butternut Squash Soup", rating: 4, daysAgo: 8)
    ]

    /// The recipes `names` name, in that order; a name the library lacks is left out.
    static func pick(_ names: [String], from library: [RecipeModel]) -> [RecipeModel] {
        let byName = Dictionary(library.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        return names.compactMap { byName[$0] }
    }

    /// Dinner on each of the next `plannedNights` nights, tonight first, one showcase recipe per night.
    static func dinnerPlans(from library: [RecipeModel], today: Date, calendar: Calendar = .current) -> [MealPlanModel] {
        pick(dinnerNames, from: library).prefix(plannedNights).enumerated().compactMap { offset, recipe in
            calendar.date(byAdding: .day, value: offset, to: today).map {
                MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: $0, mealTime: .dinner)
            }
        }
    }

    /// What the grocery list is made from: the first `groceryRecipeCount` planned dinners.
    static func groceryRecipes(from library: [RecipeModel]) -> [RecipeModel] {
        Array(pick(dinnerNames, from: library).prefix(groceryRecipeCount))
    }
}

extension RecipeStore {
    /// UI-test hook (`-seed-showcase`): fills the plan, groceries and cookbook from `ShowcaseSeed` for the App Store
    /// frames. Once per launch (a reload mid-test mustn't re-tick the list). Replaces the showcase nights' dinners and
    /// the list, so shots earlier tests left on the simulator don't show through.
    func seedShowcaseIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard ProcessInfo.processInfo.arguments.contains("-seed-showcase"), !didSeedShowcase else { return library }
        didSeedShowcase = true
        let now = Date()
        let planner = MealPlanningManager.shared
        for plan in ShowcaseSeed.dinnerPlans(from: library, today: now) {
            planner.removeMealPlan(for: plan.date, mealTime: .dinner)
            planner.addMealPlan(plan)
        }
        let shopping = ShoppingListManager.shared
        shopping.clearAllItems()
        shopping.addIngredients(from: ShowcaseSeed.groceryRecipes(from: library))
        for index in 0..<min(ShowcaseSeed.tickedGroceries, shopping.getItems().count) {
            shopping.toggleItem(at: index)
        }
        let cooks = Dictionary(ShowcaseSeed.cookbook.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var cookDates: [Date] = []
        let seeded = library.map { recipe in
            guard recipe.isSampleRecipe, let cook = cooks[recipe.name],
                  let cookedAt = Calendar.current.date(byAdding: .day, value: -cook.daysAgo, to: now) else { return recipe }
            var cooked = recipe
            cooked.cookCount = max(cooked.cookCount, 1)
            cooked.lastCookedAt = cookedAt
            cooked.rating = cook.rating
            guard persistence.saveRecipeModel(cooked) else { return recipe }
            cookDates.append(cookedAt)
            return cooked
        }
        // The cook log too, so the streak and counts agree with the pages.
        CookingStreakManager.shared.merge(cookDates: cookDates)
        return seeded
    }
}
#endif
