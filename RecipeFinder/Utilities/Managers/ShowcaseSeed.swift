import Foundation

#if DEBUG
/// What `-seed-showcase` fills in for the App Store frames (`docs/APP-STORE.md` › Screenshots): a week of dinners from
/// different kitchens starting tonight, the grocery list the plan writes with two lines ticked, and five rated cooks
/// in My Cookbook. All bundled recipes with a picture, picked by name; `ShowcaseSeedTests` fails if a name stops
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
    /// Frame 5: the step of tonight's dinner (the first name) cooking mode shows with its timer running — mid-recipe
    /// ("Step 5 of 8": "Keep at a gentle simmer for 10–15 minutes"). `testZZZZZZShowcaseFrames` steps to it.
    static let cookingFrameStep = 5
    /// Every night of the week, so Plan offers groceries rather than "Fill the week for me".
    static let plannedNights = 7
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
}

extension RecipeStore {
    /// UI-test hook (`-seed-showcase`): fills the plan, groceries and cookbook from `ShowcaseSeed` for the App Store
    /// frames. Once per launch (a reload mid-test mustn't re-tick the list). Replaces the week's meals, the list and
    /// every other recipe's cooks, so what earlier tests left on the simulator doesn't show through.
    func seedShowcaseIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard LaunchArgument.seedShowcase.isPassed(), !didSeedShowcase else { return library }
        didSeedShowcase = true
        let now = Date()
        let planner = MealPlanningManager.shared
        for offset in 0..<7 {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: now) else { continue }
            for meal in planner.mealPlans(for: day) { planner.removeMealPlan(for: meal.date, mealTime: meal.mealTime) }
        }
        for plan in ShowcaseSeed.dinnerPlans(from: library, today: now) { planner.addMealPlan(plan) }
        let shopping = ShoppingListManager.shared
        shopping.clearAllItems()
        // The same add as Groceries' "From your plan" card (`KitchenShoppingView.addPlanNeeds`), so no card is left.
        let kitchen = KitchenInventoryManager.shared
        WeekGroceryPlan(
            summary: planner.weekShoppingSummary(forWeekStarting: now, recipes: library),
            kitchenNames: kitchen.items.map(\.name) + kitchen.inventoryItems.map(\.name),
            listItems: shopping.items
        ).add(to: shopping, at: nil)
        for index in 0..<min(ShowcaseSeed.tickedGroceries, shopping.items.count) {
            shopping.toggleItem(at: index)
        }
        let cooks = Dictionary(ShowcaseSeed.cookbook.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
        var cookDates: [Date] = []
        let seeded = library.map { recipe in
            guard let cook = cooks[recipe.name], recipe.isSampleRecipe else {
                guard recipe.lastCookedAt != nil || recipe.cookCount > 0 || recipe.rating > 0 else { return recipe }
                var uncooked = recipe
                uncooked.cookCount = 0
                uncooked.lastCookedAt = nil
                uncooked.rating = 0
                return persistence.saveRecipeModel(uncooked, includingCookHistory: true) ? uncooked : recipe
            }
            guard let cookedAt = Calendar.current.date(byAdding: .day, value: -cook.daysAgo, to: now) else { return recipe }
            var cooked = recipe
            cooked.cookCount = max(cooked.cookCount, 1)
            cooked.lastCookedAt = cookedAt
            cooked.rating = cook.rating
            guard persistence.saveRecipeModel(cooked, includingCookHistory: true) else { return recipe }
            cookDates.append(cookedAt)
            return cooked
        }
        // The cook log too, so the streak and counts agree with the pages.
        CookingStreakManager.shared.merge(cookDates: cookDates)
        return seeded
    }
}
#endif
