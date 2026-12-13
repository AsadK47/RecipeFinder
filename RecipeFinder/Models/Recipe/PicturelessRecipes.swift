import Foundation

/// Built-in recipes shipped without a picture (`tools/RecipeArt/rejected.txt` keeps their art out of the bundle) stay
/// in the library but out of Discover, Recipes, search and Plan, so every card the cook browses has a picture (owner
/// 2026-12-13). Settings › Recipes without pictures lists them. Driven by the bundle, so a recipe shows again once
/// its picture ships. A copy the cook has made their own (edited, favourited, cooked, rated, tagged, given a photo,
/// planned, or added with *Add to my recipes*, which clears `isSampleRecipe`) always shows.
enum PicturelessRecipes {

    /// The bundled recipes with no bundled picture, by id, as shipped (to tell an edited copy from an untouched one).
    static func withoutArt(bundled: [RecipeModel], available: Set<String>) -> [UUID: RecipeModel] {
        Dictionary(
            bundled.filter { !available.contains($0.id.uuidString) }.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    /// Read once, off the main thread on launch (`RecipeStore.load`); empty if the bundle can't be read, so nothing hides.
    static let shippedWithoutArt: [UUID: RecipeModel] =
        withoutArt(bundled: BundledRecipeCatalog.load(), available: BundledRecipeArt.availableIDs)

    /// `planned`: recipes on the cook's plan, which show wherever they did before.
    static func isHidden(_ recipe: RecipeModel, withoutArt: [UUID: RecipeModel], planned: Set<UUID> = []) -> Bool {
        guard recipe.isSampleRecipe, let shipped = withoutArt[recipe.id], !planned.contains(recipe.id) else { return false }
        return (recipe.imageName ?? "").isEmpty
            && recipe.photoNames.isEmpty
            && !recipe.isFavorite
            && recipe.cookCount == 0
            && recipe.rating == 0
            && recipe.tags.isEmpty
            && BundledRecipeCatalog.hasSameContent(recipe, shipped)
    }

    /// The library split into what the cook browses and what Settings lists, each in library order.
    static func split(
        _ library: [RecipeModel], withoutArt: [UUID: RecipeModel], planned: Set<UUID> = []
    ) -> (shown: [RecipeModel], hidden: [RecipeModel]) {
        guard !withoutArt.isEmpty else { return (library, []) }
        var shown: [RecipeModel] = []
        var hidden: [RecipeModel] = []
        shown.reserveCapacity(library.count)
        for recipe in library {
            if isHidden(recipe, withoutArt: withoutArt, planned: planned) { hidden.append(recipe) } else { shown.append(recipe) }
        }
        return (shown, hidden)
    }

    /// *Add to my recipes*: the cook's own copy from now on, so it shows everywhere and syncs that way.
    static func addedToMyRecipes(_ recipe: RecipeModel) -> RecipeModel {
        var mine = recipe
        mine.isSampleRecipe = false
        return mine
    }
}
