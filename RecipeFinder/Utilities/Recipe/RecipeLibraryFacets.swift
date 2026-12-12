import Foundation

/// The filter sheet's choices for the cook's library: courses, tags and cuisines that actually occur in it.
struct RecipeLibraryFacets: Equatable {
    /// Courses the filter sheet offers; anything else a recipe's category says (e.g. an import's "Dinner") is left out.
    static let knownCategories: Set<String> = ["Breakfast", "Dessert", "Drink", "Main", "Side", "Soup", "Starter"]
    /// The filter sheet's difficulty choices: the editor's levels, easiest first.
    static let difficulties = RecipeWizardBuilder.difficultyLevels

    /// The chosen difficulties easiest first (the editor's order), then any others alphabetically.
    static func orderedDifficulties(_ chosen: Set<String>) -> [String] {
        ordered(chosen, by: difficulties)
    }

    /// The chosen names in `options`' order, then any others A–Z ignoring case with numbers by value — the active
    /// filter chips, in the filter sheet's order however the `Set` holds them.
    static func ordered(_ chosen: Set<String>, by options: [String] = []) -> [String] {
        options.filter(chosen.contains)
            + chosen.subtracting(options).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    var categories: [String] = []
    var tags: [String] = []
    var cuisines: [String] = []

    init() {}

    init(recipes: [RecipeModel]) {
        categories = Set(recipes.map(\.category)).intersection(Self.knownCategories).sorted()
        tags = RecipeFilterCriteria.distinctNames(recipes.flatMap(\.tags))
        cuisines = RecipeFilterCriteria.distinctCuisines(in: recipes)
    }
}
