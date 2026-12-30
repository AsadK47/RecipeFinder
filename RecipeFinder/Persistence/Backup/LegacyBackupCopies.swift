import Foundation

/// Gives the built-ins a backup holds under a random id, seeded before 3 Nov 2026, their bundled ids before it is
/// restored. The launch pass that moves such copies (`RecipeStore.moveLegacyBuiltIns`) runs once per install, so a
/// backup older than the pass brought them back for good: beside the bundled recipe when it has been renamed since,
/// and otherwise not at all, their cooks, favourite and rating dropped.
struct LegacyBackupCopies {
    var current: () -> [RecipeModel] = { BundledRecipeCatalog.load() }
    var history: () -> [RecipeModel] = { BundledRecipeCatalog.loadHistory() }
    var seeded: () -> Set<String> = { BundledRecipeCatalog.loadLegacySeedFingerprints() }

    struct Moved {
        /// What to restore: each legacy copy folded into its bundled recipe.
        var recipes: [RecipeModel]
        /// Old recipe id to bundled id.
        var ids: [UUID: UUID] = [:]
        /// Bundled ids whose text is the cook's own.
        var editedIDs: [UUID] = []
    }

    /// `backup`'s recipes as they should be restored into `library`. `movedBefore` are the ids this install moved
    /// already. A copy stays as it is when:
    /// - the library still holds it under its old id, so it takes the backup's marks there;
    /// - the file couldn't give one of its amounts: it reads as the cook's edit, and would replace the bundled text;
    /// - the library couldn't take it under the bundled id, and what's in it would be lost (`refused`).
    func moved(
        in backup: [RecipeModel], library: WholeLibrary, movedBefore: [UUID: UUID], unreadableAmounts: Set<UUID>
    ) -> Moved {
        let unmoved = Moved(recipes: backup)
        let bundled = current()
        let fingerprints = seeded()
        // An unreadable bundle can't say which copies are legacy.
        guard !bundled.isEmpty, !fingerprints.isEmpty, bundled.isEmpty else { return unmoved }
        let shippedIDs = Set((bundled + SeedRecipeProvider.recipes).map(\.id))
        let held = library.ids
        var foldable = backup.filter { recipe in
            shippedIDs.contains(recipe.id) || (!held.contains(recipe.id)
                && !recipe.ingredients.contains { unreadableAmounts.contains($0.id) })
        }
        // The history is 5 MB, and few backups need it.
        guard !LegacyBuiltIns.candidates(in: foldable, shippedIDs: shippedIDs, seeded: fingerprints).isEmpty else {
            return unmoved
        }
        let earlier = history()
        guard !earlier.isEmpty else { return unmoved }

        let shipped = LegacyBuiltIns.Shipped(current: bundled, history: earlier, seeded: fingerprints)
        let own = library.recipes + backup.filter { !$0.isSampleRecipe && !shippedIDs.contains($0.id) }
        let bundledByID = Dictionary(bundled.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var moves: [LegacyBuiltIns.Move]
        var refused: Set<UUID>
        // Without its refused copies a recipe may still take the others.
        repeat {
            moves = LegacyBuiltIns.moves(library: foldable, shipped: shipped, edited: [])
            refused = Set(moves.flatMap { move in
                Self.refused(move, copies: foldable, own: own, held: held, bundled: bundledByID[move.recipe.id],
                             movedBefore: movedBefore)
            })
            foldable.removeAll { refused.contains($0.id) }
        } while !refused.isEmpty

        let ids = Dictionary(
            moves.flatMap { move in move.legacyIDs.map { ($0, move.recipe.id) } }, uniquingKeysWith: { first, _ in first })
        let replaced = Set(ids.keys).union(ids.values)
        return Moved(
            // First, as a restore adds one recipe a name: a copy left out of a move may have the same one.
            recipes: moves.map(\.recipe) + backup.filter { !replaced.contains($0.id) }, ids: ids,
            editedIDs: moves.filter(\.keepsOwnText).map(\.recipe.id))
    }

    /// The copies of `move` the library couldn't take under the bundled id: all of them when it doesn't hold the
    /// bundled recipe and another one has its name, as a restore adds one recipe a name; and the cook's own text when
    /// the bundled recipe holds other text of theirs, unless the name is taken: left out, the copy would be dropped with
    /// its cooks. Text that this install moved there itself was edited since, and
    /// the later edit stands, as for any recipe with the same id.
    private static func refused(
        _ move: LegacyBuiltIns.Move, copies: [RecipeModel], own: [RecipeModel], held: Set<UUID>, bundled: RecipeModel?,
        movedBefore: [UUID: UUID]
    ) -> [UUID] {
        let target = move.recipe.id
        guard held.contains(target) else {
            let name = move.recipe.name.nameKey
            let isTaken = own.contains { $0.name.nameKey == name && !move.legacyIDs.contains($0.id) }
            return isTaken ? move.legacyIDs : []
        }
        // One that can't be read is repaired from the backup.
        guard move.keepsOwnText, let stored = own.first(where: { $0.id == target }),
              !BundledRecipeCatalog.hasSameContent(stored, move.recipe) else { return [] }
        let isUntouched = stored.isSampleRecipe && bundled.map { BundledRecipeCatalog.hasSameContent(stored, $0) } ?? false
        let name = move.recipe.name.nameKey
        guard !isUntouched, !own.contains(where: { $0.name.nameKey == name && !move.legacyIDs.contains($0.id) }) else {
            return []
        }
        return copies.filter { copy in
            move.legacyIDs.contains(copy.id) && movedBefore[copy.id] != target
                && BundledRecipeCatalog.hasSameContent(copy, move.recipe)
        }.map(\.id)
    }
}
