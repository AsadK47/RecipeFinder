import Foundation

#if DEBUG
/// What `-seed-showcase` fills in for the App Store frames (`docs/APP-STORE.md` › Screenshots): a week of dinners from
/// different kitchens starting tonight (nights of this week already gone are cooked), the grocery list the plan writes
/// with two lines ticked, five rated cooks in My Cookbook and a name on Profile. All bundled recipes with a picture,
/// picked by name; `ShowcaseSeedTests` fails if a name stops matching the bundle.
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
    /// Made up, so Profile (frame 6) reads as someone's rather than "Add your name".
    static let cookName = "Maya"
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

    /// The days the seed plans, counted from today (0): back to Monday, so the week Plan shows is full whatever day the
    /// frame is taken, then `plannedNights` from tonight.
    static func plannedDays(today: Date, calendar: Calendar = .current) -> Range<Int> {
        let sinceMonday = (calendar.component(.weekday, from: today) + 5) % 7
        return -sinceMonday..<plannedNights
    }

    /// One dinner a day over `plannedDays`, tonight's the first name. The names wrap round to the days already gone,
    /// which are cooked: Plan shows a past dinner only then, and Groceries leaves it out.
    static func dinnerPlans(from library: [RecipeModel], today: Date, calendar: Calendar = .current) -> [MealPlanModel] {
        let dinners = Array(pick(dinnerNames, from: library).prefix(plannedNights))
        guard !dinners.isEmpty else { return [] }
        return plannedDays(today: today, calendar: calendar).compactMap { offset in
            // A night ahead takes the next name; with one missing, the last nights stay free rather than repeat.
            guard offset < dinners.count, let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let recipe = dinners[(offset % dinners.count + dinners.count) % dinners.count]
            return MealPlanModel(
                recipeId: recipe.id, recipeName: recipe.name, date: date, mealTime: .dinner, isCompleted: offset < 0)
        }
    }

    /// Discover draws an empty card for a starter without a picture, so the frames leave those recipes out.
    static func withPictures(_ library: [RecipeModel]) -> [RecipeModel] {
        library.filter { $0.heroImageName != nil }
    }
}

extension RecipeStore {
    /// UI-test hook (`-seed-showcase`): fills the plan, groceries and cookbook from `ShowcaseSeed` for the App Store
    /// frames. Once per launch (a reload mid-test mustn't re-tick the list). Replaces the week's meals, the list, the
    /// name and every other recipe's cooks, so what earlier tests left on the simulator doesn't show through.
    func seedShowcaseIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard LaunchArgument.seedShowcase.isPassed(), !didSeedShowcase else { return library }
        didSeedShowcase = true
        let now = Date()
        let planner = MealPlanningManager.shared
        for offset in ShowcaseSeed.plannedDays(today: now) {
            guard let day = Calendar.current.date(byAdding: .day, value: offset, to: now) else { continue }
            for meal in planner.mealPlans(for: day) { planner.removeMealPlan(for: meal.date, mealTime: meal.mealTime) }
        }
        for plan in ShowcaseSeed.dinnerPlans(from: library, today: now) { planner.addMealPlan(plan) }
        let profile = ProfileManager.shared
        profile.updateProfile(firstName: ShowcaseSeed.cookName, lastName: "", chefType: profile.chefType)
        let shopping = ShoppingListManager.shared
        shopping.clearAllItems()
        // The same add as Groceries' "From your plan" card (`KitchenShoppingView.addPlanNeeds`), so no card is left.
        let kitchen = KitchenInventoryManager.shared
        let tracked = UseByDate.inventoryAtHome(items: kitchen.items, inventory: kitchen.inventoryItems, now: now)
        WeekGroceryPlan(
            summary: planner.weekShoppingSummary(forWeekStarting: now, recipes: library),
            kitchenNames: kitchen.items.map(\.name) + tracked.map(\.name),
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
