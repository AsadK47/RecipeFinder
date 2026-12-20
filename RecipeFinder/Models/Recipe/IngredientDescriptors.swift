import Foundation

/// Descriptor words an ingredient line carries beside the food itself ("chopped", "fresh"). Four readers use them —
/// name cleanup (`IngredientNameFormatter`), nutrition lookup (`NutritionDatabase`), similar-recipe matching
/// (`DiscoveryPool`) and the importer's ingredient-line test (`RecipeParser`) — each adding its own extras.
enum IngredientDescriptors {
    /// The words every reader treats as a descriptor: how it was cut, and fresh or dried.
    static let common: Set<String> = ["chopped", "diced", "grated", "minced", "sliced", "fresh", "dried"]

    /// `common` plus shredded and how it was kept — shared by name cleanup, nutrition and the importer
    /// (similar-recipe matching keeps these as food words).
    static let preparation: Set<String> = common.union(["shredded", "frozen", "canned"])
}
