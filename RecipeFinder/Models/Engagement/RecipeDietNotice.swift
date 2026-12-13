import Foundation

/// What the recipe page says about food (owner #27): a "Contains: milk, egg" line read from the ingredients, and a
/// warning when the recipe clashes with the cook's `FoodPreferences` ("Has milk – you avoid this"). Built from
/// `FoodPreferenceMatcher`, so the page warns exactly when Discover and Plan would leave the recipe out. Never a
/// free-from claim: nothing found means no line, and the page always adds "Always check labels."
struct RecipeDietNotice: Equatable, Sendable {

    typealias Allergen = FoodPreferences.Allergen

    /// Allergens the title or ingredients may contain, in the FSA's order.
    let contains: [Allergen]
    /// What clashes with the cook's preferences, in words: avoided allergens, then an unmet diet, then dislikes.
    let clashes: [String]

    init(recipe: RecipeModel, preferences: FoodPreferences) {
        contains = FoodPreferenceMatcher.allergens(in: recipe)
        guard preferences.narrowsSuggestions else {
            clashes = []
            return
        }
        let excluded = preferences.excludedAllergens
        var words = contains.filter(excluded.contains).map(Self.name)
        if let diet = Self.dietClash(FoodPreferenceMatcher.unmetDiets(preferences.diets, recipe)) {
            words.append(diet)
        }
        for dislike in FoodPreferenceMatcher.dislikes(in: recipe, preferences)
        where !words.contains(dislike.lowercased()) {
            words.append(dislike.lowercased())
        }
        clashes = words
    }

    var isEmpty: Bool { contains.isEmpty && clashes.isEmpty }

    /// "Contains: milk, egg"; nil when no allergen word was found (never "free from").
    var containsLine: String? {
        guard !contains.isEmpty else { return nil }
        return "Contains: " + contains.map(Self.name).joined(separator: ", ")
    }

    /// "Has milk – you avoid this", "Has milk and mushrooms – you avoid these"; nil when nothing clashes.
    var warning: String? {
        guard let list = Self.spokenList(clashes) else { return nil }
        return "Has \(list) – you avoid \(clashes.count == 1 ? "this" : "these")"
    }

    /// The everyday label word for an allergen ("gluten", "tree nuts").
    static func name(_ allergen: Allergen) -> String {
        switch allergen {
        case .cerealsWithGluten: "gluten"
        case .eggs: "egg"
        case .treeNuts: "tree nuts"
        default: allergen.title.lowercased()
        }
    }

    /// The broadest thing an unmet diet rules out: vegetarian → meat or fish, pescatarian → meat, vegan → animal
    /// products (said only when vegetarian isn't already unmet).
    private static func dietClash(_ unmet: Set<FoodPreferences.Diet>) -> String? {
        if unmet.contains(.vegetarian) { return "meat or fish" }
        if unmet.contains(.pescatarian) { return "meat" }
        if unmet.contains(.vegan) { return "animal products" }
        return nil
    }

    /// "a", "a and b", "a, b and c".
    private static func spokenList(_ items: [String]) -> String? {
        guard let last = items.last else { return nil }
        guard items.count > 1 else { return last }
        return items.dropLast().joined(separator: ", ") + " and " + last
    }
}
