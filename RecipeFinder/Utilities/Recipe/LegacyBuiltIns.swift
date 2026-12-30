import Foundation

/// Built-in recipes seeded before 3 Nov 2026 were saved under a random id per install. Bundled art, *Recipes without
/// pictures* and the sample refresh all go by the bundled id, so those copies never got a picture, never hid and kept
/// their old text (owner #47). This works out how each one becomes its bundled recipe; `RecipeStore.moveLegacyBuiltIns`
/// carries it out once per install.
enum LegacyBuiltIns {

    /// One bundled recipe as it is once the cook's marks on its legacy copies are folded in.
    struct Move: Sendable {
        /// What the store should hold under the bundled id.
        let recipe: RecipeModel
        /// The copies folded into it, which then go.
        let legacyIDs: [UUID]
        /// Its text is one the cook edited, so the bundled id counts as edited from now on.
        let keepsEditedText: Bool
    }

    /// Built-ins whose id isn't one we ship: the only copies worth reading the shipped names for.
    static func candidates(in library: [RecipeModel], shippedIDs: Set<UUID>) -> [RecipeModel] {
        library.filter { $0.isSampleRecipe && !shippedIDs.contains($0.id) }
    }

    /// The moves for `library`, whose recipes each have their own id. `current` and `history` are the bundled recipes
    /// today and as shipped before; `edited` are the built-ins saved from the recipe editor on this device.
    /// A copy whose name was never shipped stays as it is.
    static func moves(
        library: [RecipeModel], current: [RecipeModel], history: [RecipeModel], edited: Set<UUID>,
        starterIDs: Set<UUID> = Set(SeedRecipeProvider.recipes.map(\.id))
    ) -> [Move] {
        let currentByID = Dictionary(current.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let storedByID = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let bundledIDs = bundledIDsByName(current: current, history: history)
        let legacy = candidates(in: library, shippedIDs: starterIDs.union(currentByID.keys))
        let copiesByID = Dictionary(grouping: legacy) { bundledIDs[$0.name.nameKey] }
        return current.compactMap { fresh in
            guard let copies = copiesByID[fresh.id] else { return nil }
            // By id, so two devices folding the same copies end up with the same recipe.
            return move(copies.sorted { $0.id.uuidString < $1.id.uuidString },
                        into: storedByID[fresh.id], fresh: fresh, edited: edited)
        }
    }

    /// The bundled id each shipped name belongs to: today's names first, then earlier ones exactly one recipe had.
    private static func bundledIDsByName(current: [RecipeModel], history: [RecipeModel]) -> [String: UUID] {
        func unique(_ recipes: [RecipeModel]) -> [String: UUID] {
            Dictionary(grouping: recipes, by: \.name.nameKey).compactMapValues { named in
                let ids = Set(named.map(\.id))
                return ids.count == 1 ? ids.first : nil
            }
        }
        let currentNames = Set(current.map(\.name.nameKey))
        return unique(current).merging(unique(history).filter { !currentNames.contains($0.key) }) { today, _ in today }
    }

    /// Nil when every copy has text of the cook's own that the bundled id can't take, because it holds another edit.
    private static func move(
        _ copies: [RecipeModel], into stored: RecipeModel?, fresh: RecipeModel, edited: Set<UUID>
    ) -> Move? {
        let storedIsEdited = stored.map { edited.contains($0.id) } ?? false
        let editedCopy = storedIsEdited ? nil : copies.first { edited.contains($0.id) }
        // A recipe has room for one edited text; any other edited copy stays, so no edit is lost.
        let folded = copies.filter { !edited.contains($0.id) || $0.id == editedCopy?.id }
        guard let first = folded.first else { return nil }

        var recipe = editedCopy ?? stored ?? fresh.keepingServings(of: first)
        recipe.id = fresh.id
        recipe.isSampleRecipe = true
        let copiesOfIt = [stored].compactMap { $0 } + folded
        recipe.isFavorite = copiesOfIt.contains(where: \.isFavorite)
        recipe.cookCount = copiesOfIt.map(\.cookCount).reduce(0, +)
        recipe.lastCookedAt = copiesOfIt.compactMap(\.lastCookedAt).max()
        recipe.rating = copiesOfIt.map(\.rating).max() ?? 0
        recipe.tags = RecipeTagList.shown(copiesOfIt.flatMap(\.tags))
        let heroes = copiesOfIt.compactMap(\.imageName).filter(RecipeCopyMerge.showsOwnPhoto)
        recipe.imageName = heroes.first ?? stored?.imageName ?? fresh.imageName
        // A second hero keeps its file, which is named after its own copy's id, as a gallery photo.
        var seen = Set<String>()
        recipe.photoNames = (copiesOfIt.flatMap(\.photoNames) + heroes.dropFirst())
            .filter { $0 != heroes.first && seen.insert($0).inserted }
        return Move(recipe: recipe, legacyIDs: folded.map(\.id), keepsEditedText: editedCopy != nil)
    }
}
