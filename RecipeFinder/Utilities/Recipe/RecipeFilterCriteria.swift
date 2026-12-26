import Foundation

enum SortOrder: String, CaseIterable, Hashable {
    case nameAZ = "Name (A–Z)"
    case nameZA = "Name (Z–A)"
    case ratingHighLow = "Highest Rated"
    case mostCooked = "Most Cooked"
}

/// Full recipe-search filter set as a plain value; extracted from `RecipeSearchView` so filter/sort is pure and testable (view builds one from `@State` and calls `apply(to:)`).
struct RecipeFilterCriteria: Hashable {
    /// Diet chips the filter sheet offers: the diets `DietaryInference` tags bundled recipes with.
    /// Gluten-Free, Dairy-Free, Nut-Free, Low-Carb and Keto return with *Your diet, everywhere* (owner 2026-11-25).
    static let dietaryFilterOptions = ["Vegetarian", "Vegan"]
    /// One line under the diet chips (filter sheet and Food preferences, which share `DietaryInference`): it tags rennet cheeses
    /// (cheddar, mascarpone) vegetarian, so both state that standard (owner #41, CHALLENGES 160).
    static let dietaryFootnote = "Cheese counted as vegetarian — check labels for rennet."

    var searchText: String = ""
    var ingredientSearchText: String = ""
    var availableIngredientsOnly: Bool = false
    var showFavoritesOnly: Bool = false
    var selectedCategories: Set<String> = []
    var selectedDifficulties: Set<String> = []
    var selectedCookTimes: Set<Int> = []
    var selectedDietaryFilters: Set<String> = []
    var selectedTags: Set<String> = []
    var selectedCuisines: Set<String> = []

    /// Post-filter sort order; ignored when ingredient-match ranking is active (percentage rank beats alphabetical there).
    var sortOrder: SortOrder = .nameAZ

    /// When non-nil, only recipes whose `id` is in this set pass; caller resolves the collection so criteria stays independent of `CollectionManager`.
    var selectedCollectionRecipeIDs: Set<UUID>? = nil

    /// "Fits you" (owner #28): on until the cook turns it off; narrows only while `foodPreferences` narrow anything.
    var fitsYouOnly: Bool = true

    /// The cook's food preferences, supplied by the view (like `availableIngredients`); `.empty` narrows nothing.
    var foodPreferences: FoodPreferences = .empty

    /// Whether Fits you hides anything now: on, and the cook has preferences. Same rule as Discover and Plan.
    var fitsYouApplies: Bool { fitsYouOnly && foodPreferences.narrowsSuggestions }

    /// What Clear all leaves: no chip at all, Fits you included (the filter sheet's toggle turns it back on).
    static var cleared: RecipeFilterCriteria {
        var criteria = RecipeFilterCriteria()
        criteria.fitsYouOnly = false
        return criteria
    }

    /// Whether Fits you keeps `recipe` out of the list now (a just-saved recipe's toast says so).
    func fitsYouHides(_ recipe: RecipeModel) -> Bool {
        fitsYouApplies && !FoodPreferenceMatcher.fits(recipe, foodPreferences)
    }

    /// How many recipes would show with Fits you off; 0 when Fits you hides nothing. The empty state names it.
    func hiddenByFitsYou(in recipes: [RecipeModel]) -> Int {
        guard fitsYouApplies else { return 0 }
        var everything = self
        everything.fitsYouOnly = false
        return everything.apply(to: recipes).count - apply(to: recipes).count
    }

    /// No-results hint when Fits you is what hid them: "2 recipes don't fit your food preferences".
    static func fitsYouEmptyMessage(hidden: Int) -> String {
        hidden == 1 ? "1 recipe doesn't fit your food preferences" : "\(hidden) recipes don't fit your food preferences"
    }

    /// Clash notices for the shown recipes' cards: none while Fits you is on (every shown recipe fits).
    func cardNotices(for shown: [RecipeModel]) -> [UUID: RecipeDietNotice] {
        fitsYouApplies ? [:] : RecipeDietNotice.cardNotices(for: shown, preferences: foodPreferences)
    }

    /// Lowercased kitchen inventory; only consulted when `availableIngredientsOnly` is set, to filter and rank by how much you can make.
    var availableIngredients: Set<String> = []

    /// Count of active *chips*; excludes free-text `searchText` and `sortOrder` (own control, no chip).
    var activeCount: Int {
        selectedCategories.count +
        selectedDifficulties.count +
        selectedCookTimes.count +
        selectedDietaryFilters.count +
        selectedTags.count +
        selectedCuisines.count +
        (showFavoritesOnly ? 1 : 0) +
        (availableIngredientsOnly ? 1 : 0) +
        (!ingredientSearchText.isEmpty ? 1 : 0) +
        (selectedCollectionRecipeIDs != nil ? 1 : 0) +
        (fitsYouApplies ? 1 : 0)
    }

    /// No-results clear-button label: "Clear search" when the search is the only narrowing, else nil — with filters on,
    /// the chip bar's Clear all sits right above the empty state, so a second button would say it twice.
    var clearActionTitle: String? {
        guard activeCount == 0 else { return nil }
        return searchText.isEmpty ? nil : "Clear search"
    }

    /// No-results hint: with filters on it points at the chip bar (where Clear all sits first), else at the search.
    var emptyStateMessage: String {
        activeCount > 0 ? "Remove a filter above, or tap Clear all" : "Try another search"
    }

    /// Applies every active filter, then ranks by ingredient match when "can make now" is on; filter order mirrors the original view to stay behavior-preserving.
    func apply(to recipes: [RecipeModel]) -> [RecipeModel] {
        var results = recipes

        if showFavoritesOnly {
            results = results.filter { $0.isFavorite }
        }

        if !searchText.isEmpty {
            results = results.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }

        if !ingredientSearchText.isEmpty {
            results = results.filter { $0.containsIngredient(ingredientSearchText) }
        }

        if !selectedCategories.isEmpty {
            results = results.filter { selectedCategories.contains($0.category) }
        }

        if !selectedDifficulties.isEmpty {
            // Normalise so legacy/imported labels ("Medium", "Easy") still match the Basic/Intermediate/Expert filter chips.
            results = results.filter { selectedDifficulties.contains(RecipeWizardBuilder.normalizeDifficulty($0.difficulty)) }
        }

        if !selectedCookTimes.isEmpty {
            results = results.filter { recipe in
                // Prep + cook, as Today and smart collections read it; a recipe with no time isn't known to fit.
                let minutes = recipe.totalMinutes
                return minutes > 0 && selectedCookTimes.contains { Self.fits(minutes, timeOption: $0) }
            }
        }

        if !selectedDietaryFilters.isEmpty {
            results = results.filter { recipe in
                selectedDietaryFilters.allSatisfy { dietaryTag in
                    switch dietaryTag {
                    case "Vegetarian": return recipe.dietaryInfo.isVegetarian
                    case "Vegan": return recipe.dietaryInfo.isVegan
                    case "Gluten-Free": return recipe.dietaryInfo.isGlutenFree
                    case "Dairy-Free": return recipe.dietaryInfo.isDairyFree
                    case "Nut-Free": return recipe.dietaryInfo.isNutFree
                    case "Low-Carb": return recipe.dietaryInfo.isLowCarb
                    case "Keto": return recipe.dietaryInfo.isKeto
                    default: return true
                    }
                }
            }
        }

        if fitsYouApplies {
            results = FoodPreferenceMatcher.suggestions(from: results, for: foodPreferences)
        }

        let tagKeys = Set(selectedTags.map(\.nameKey)).subtracting([""])
        if !tagKeys.isEmpty {
            results = results.filter { recipe in
                recipe.tags.contains { tagKeys.contains($0.nameKey) }
            }
        }

        if let collectionIDs = selectedCollectionRecipeIDs {
            results = results.filter { collectionIDs.contains($0.id) }
        }

        if !selectedCuisines.isEmpty {
            let keys = Set(selectedCuisines.map(Self.cuisineKey))
            results = results.filter { recipe in
                guard let cuisine = recipe.cuisine else { return false }
                return keys.contains(Self.cuisineKey(cuisine))
            }
        }

        // "Can make now": keep mostly-makeable recipes ranked by match %, taking precedence over sortOrder; % computed once here, not per comparator call.
        if availableIngredientsOnly && !availableIngredients.isEmpty {
            return results
                .map { ($0, $0.ingredientMatchPercentage(availableIngredients: availableIngredients)) }
                .filter { $0.1 >= 0.8 }
                .sorted { $0.1 > $1.1 }
                .map { $0.0 }
        }

        switch sortOrder {
        case .nameAZ:
            results = results.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .nameZA:
            results = results.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedDescending
            }
        case .ratingHighLow:
            results = results.sorted {
                if $0.rating != $1.rating { return $0.rating > $1.rating }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .mostCooked:
            results = results.sorted {
                if $0.cookCount != $1.cookCount { return $0.cookCount > $1.cookCount }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        }

        return results
    }

    /// The time chips the filter sheet offers, in minutes of total time; the one above 120 means "> 120 min". The
    /// 120 chip keeps 91–120 minutes reachable (a 2-hour braise fitted no chip once 121 stopped meaning ≤ 121).
    static let timeOptions = [15, 30, 45, 60, 90, 120, 121]

    /// A time chip's label: "≤ 30 min", or "> 120 min" for the option above 120.
    static func timeLabel(_ timeOption: Int) -> String {
        timeOption > 120 ? "> 120 min" : "≤ \(timeOption) min"
    }

    /// Whether `minutes` fits a time chip: "≤ N min", or "> 120 min" for the option above 120.
    static func fits(_ minutes: Int, timeOption: Int) -> Bool {
        timeOption > 120 ? minutes > 120 : minutes <= timeOption
    }

    /// "Italian", "italian " and "ITALIAN" are one cuisine: typed, imported and edited spellings drift. Same rule as
    /// `String.nameKey`, which Discover's chapters group by.
    static func cuisineKey(_ cuisine: String) -> String {
        cuisine.nameKey
    }

    /// Whether a chip is on: chips list the first spelling met, which can change as the library reorders, so a chip
    /// is selected when any selected name shares its `nameKey`.
    static func containsName(_ name: String, in selected: Set<String>) -> Bool {
        let key = name.nameKey
        return selected.contains { $0.nameKey == key }
    }

    /// Tapping a chip: off removes every selected spelling of it (no stuck twin), on adds it.
    static func togglingName(_ name: String, in selected: Set<String>) -> Set<String> {
        let key = name.nameKey
        let others = selected.filter { $0.nameKey != key }
        return others.count == selected.count ? selected.union([name]) : others
    }

    /// The filter sheet's cuisine list: one entry per cuisine (first spelling, spacing tidied), sorted, blanks dropped.
    static func distinctCuisines(in recipes: [RecipeModel]) -> [String] {
        distinctNames(recipes.compactMap(\.cuisine))
    }

    /// One entry per `nameKey` (first spelling, outer spacing dropped, inner runs one space), sorted A–Z ignoring case
    /// with numbers by value, blanks dropped — the filter sheet's cuisine and tag chips, so " vegan" and "Vegan" are one chip.
    static func distinctNames(_ spellings: [String]) -> [String] {
        var seen = Set<String>()
        var names: [String] = []
        for spelling in spellings {
            let key = spelling.nameKey
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            names.append(spelling.spacingCollapsed)
        }
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}
