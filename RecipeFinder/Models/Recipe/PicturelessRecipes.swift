import Foundation

/// Built-in recipes shipped without a picture (`tools/RecipeArt/rejected.txt` keeps their art out of the bundle) stay
/// in the library but out of Discover, Recipes, search and Plan, so every card the cook browses has a picture (owner
/// 2026-12-13). Settings › Recipes without pictures lists them. Driven by the bundle, so a recipe shows again once
/// its picture ships. A copy the cook has made their own (edited in the recipe editor, favourited, cooked, rated,
/// tagged, given a photo, planned, or added with *Add to my recipes*, which clears `isSampleRecipe`) always shows.
/// Edits are recorded when saved (`RecipeStore.saveEdit`), not inferred from the text: a copy seeded before the sample
/// refresh existed (Sept–Nov 2026) matches no shipped version, so a text test kept it showing (owner #46).
enum PicturelessRecipes {

enum PicturelessRecipes {

    /// The ids of the bundled recipes with no bundled picture.
    static func withoutArt(bundled: [RecipeModel], available: Set<String>) -> Set<UUID> {
        Set(bundled.lazy.filter { !available.contains($0.id.uuidString) }.map(\.id))
    }

    /// Read once, off the main thread on launch (`RecipeStore.load`); empty if the bundle can't be read, so nothing hides.
    static let shippedWithoutArt: Set<UUID> =
        withoutArt(bundled: BundledRecipeCatalog.load(), available: BundledRecipeArt.availableIDs)

    /// `planned`: recipes on the cook's plan, which show wherever they did before. `edited`: built-ins the cook has
    /// saved from the recipe editor on this device.
    static func isHidden(
        _ recipe: RecipeModel, withoutArt: Set<UUID>, planned: Set<UUID> = [], edited: Set<UUID> = []
    ) -> Bool {
        guard recipe.isSampleRecipe, withoutArt.contains(recipe.id),
              !planned.contains(recipe.id), !edited.contains(recipe.id) else { return false }
        return (recipe.imageName ?? "").isEmpty
            && recipe.photoNames.isEmpty
            && !recipe.isFavorite
            && recipe.cookCount == 0
            && recipe.rating == 0
            && recipe.tags.isEmpty
    }

    /// The library split into what the cook browses and what Settings lists, each in library order.
    static func split(
        _ library: [RecipeModel], withoutArt: Set<UUID>, planned: Set<UUID> = [], edited: Set<UUID> = []
    ) -> (shown: [RecipeModel], hidden: [RecipeModel]) {
        guard !withoutArt.isEmpty else { return (library, []) }
        var shown: [RecipeModel] = []
        var hidden: [RecipeModel] = []
        shown.reserveCapacity(library.count)
        for recipe in library {
            if isHidden(recipe, withoutArt: withoutArt, planned: planned, edited: edited) { hidden.append(recipe) } else { shown.append(recipe) }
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
