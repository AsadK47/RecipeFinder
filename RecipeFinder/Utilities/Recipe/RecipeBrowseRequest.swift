import Foundation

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
