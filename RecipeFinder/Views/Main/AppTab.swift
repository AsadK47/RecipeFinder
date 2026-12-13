import Foundation

/// The five main tabs (and iPad sidebar rows), in display order; one job each (PRODUCT.md, vision reset 2026-11-29).
/// Settings is last: your profile, cooking history and badges, then the settings (owner 2026-12-10).
enum AppTab: String, CaseIterable, Hashable, Identifiable {
    case discover, recipes, plan, groceries, settings

    /// Discover opens first: something good to cook, even on day one.
    static let launchDefault: AppTab = .discover

    var id: String { rawValue }

    var title: String {
        switch self {
        case .discover: "Discover"
        case .recipes: "Recipes"
        case .plan: "Plan"
        case .groceries: "Groceries"
        case .settings: "Settings"
        }
    }

    var icon: String {
        switch self {
        case .discover: "fork.knife"
        case .recipes: "book.fill"
        case .plan: "calendar"
        case .groceries: "cart.fill"
        // The tab bar fills it when selected (gearshape.fill).
        case .settings: "gearshape"
        }
    }

    /// The tab a navigation notification (notification tap, intent, imported file) opens; nil for ones that don't switch tabs.
    static func destination(for name: Notification.Name) -> AppTab? {
        switch name {
        case .openDiscover: .discover
        case .openRecipes, .openRecipe: .recipes
        case .openGroceries: .groceries
        case .openMealPlan: .plan
        default: nil
        }
    }
}

/// "More recipes like this": a filter Recipes applies when `.openRecipes` carries one (tapping a recipe's cuisine).
struct RecipeBrowseRequest: Equatable {
    static let cuisineKey = "cuisine"
    let cuisine: String

    init?(cuisine: String?) {
        guard let trimmed = cuisine?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        self.cuisine = trimmed
    }

    init?(userInfo: [AnyHashable: Any]?) {
        self.init(cuisine: userInfo?[Self.cuisineKey] as? String)
    }

    var userInfo: [String: String] { [Self.cuisineKey: cuisine] }

    /// Filters showing every recipe of this cuisine: search and other filters cleared so none hides a match; the
    /// chosen sort stays.
    /// Keeps the cook's sort and Fits you choice (how they eat, not a filter picked for this search).
    func criteria(keepingSort sortOrder: SortOrder, fitsYouOnly: Bool = true) -> RecipeFilterCriteria {
        var criteria = RecipeFilterCriteria()
        criteria.selectedCuisines = [cuisine]
        criteria.sortOrder = sortOrder
        criteria.fitsYouOnly = fitsYouOnly
        return criteria
    }
}

/// Opens one recipe from Siri / Shortcuts (`.openRecipe`); `startsCooking` goes straight into cooking mode, as the
/// recipe's Cook button does.
struct RecipeOpenRequest: Hashable {
    static let recipeIdKey = "recipeId"
    static let startsCookingKey = "startsCooking"
    let recipeId: UUID
    let startsCooking: Bool

    init(recipeId: UUID, startsCooking: Bool = false) {
        self.recipeId = recipeId
        self.startsCooking = startsCooking
    }

    init?(userInfo: [AnyHashable: Any]?) {
        guard let idString = userInfo?[Self.recipeIdKey] as? String, let id = UUID(uuidString: idString) else {
            return nil
        }
        self.init(recipeId: id, startsCooking: userInfo?[Self.startsCookingKey] as? String == "true")
    }

    var userInfo: [String: String] {
        var info = [Self.recipeIdKey: recipeId.uuidString]
        if startsCooking { info[Self.startsCookingKey] = "true" }
        return info
    }
}
