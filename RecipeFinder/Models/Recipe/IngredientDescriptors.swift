import Foundation

/// Descriptor words an ingredient line carries beside the food itself ("chopped", "fresh"). Four readers use them —
/// name cleanup (`IngredientNameFormatter`), nutrition lookup (`NutritionDatabase`), similar-recipe matching
/// (`DiscoveryPool`) and the importer's ingredient-line test (`RecipeParser`) — each adding its own extras.
enum IngredientDescriptors {
    /// The words every reader treats as a descriptor: how it was cut, and fresh or dried.
    static let common: Set<String> = cuts.union(["fresh", "dried"])
    static let cuts: Set<String> = ["chopped", "diced", "grated", "minced", "sliced"]

    /// `common` plus shredded and how it was kept — shared by name cleanup, nutrition and the importer
    /// (similar-recipe matching keeps these as food words).
    static let preparation: Set<String> = common.union(["shredded", "frozen", "canned"])

    /// How a food fills its cup or is brought to the bowl, not which to buy: "1 cup firmly packed brown sugar".
    static let packed: Set<String> = ["packed", "softened"]
    /// Says so only beside one of `packed`: "lightly salted" butter is another product.
    static let packingDegrees: Set<String> = ["firmly", "tightly", "lightly", "loosely", "slightly", "well"]
    static let packing = packed.union(packingDegrees)
    /// How finely a food is cut or how well it's prepared, said before that word: "very finely chopped". Alone it may say which
    /// to buy: "finely ground almonds".
    static let degrees = packingDegrees.union(["finely", "coarsely", "roughly", "thinly", "thickly", "freshly", "very"])
}
