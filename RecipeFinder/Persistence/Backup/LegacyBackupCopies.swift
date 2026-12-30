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
    /// already. An edited copy that no build flagged counts too when a restore would drop it (`droppedCopies`).
    /// A copy stays as it is when:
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
        guard !bundled.isEmpty, !fingerprints.isEmpty else { return unmoved }
        let shippedIDs = Set((bundled + SeedRecipeProvider.recipes).map(\.id))
        let held = library.ids
        // The history is 5 MB, and few backups need it.
        lazy var earlier = history()
        let unflagged = Self.droppedCopies(
            of: bundled, in: backup, library: library, unreadableAmounts: unreadableAmounts, seeded: fingerprints)
        let edited = unflagged.isEmpty ? [] : Self.editedCopies(among: unflagged, versions: bundled + earlier)
        let copies = backup.map { recipe in
            guard edited.contains(recipe.id) else { return recipe }
            var flagged = recipe
            flagged.isSampleRecipe = true
            return flagged
        }
        var foldable = copies.filter { recipe in
            shippedIDs.contains(recipe.id) || (!held.contains(recipe.id)
                && !recipe.ingredients.contains { unreadableAmounts.contains($0.id) })
        }
        guard !LegacyBuiltIns.candidates(in: foldable, shippedIDs: shippedIDs, seeded: fingerprints).isEmpty else {
            return unmoved
        }
        guard !earlier.isEmpty else { return unmoved }

        let shipped = LegacyBuiltIns.Shipped(current: bundled, history: earlier, seeded: fingerprints)
        let own = library.recipes + copies.filter { !$0.isSampleRecipe && !shippedIDs.contains($0.id) }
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

    /// `backup`'s recipes no build flagged as built-ins that a restore would drop, as `library` holds a bundled recipe
    /// of their name, by bundled id. Left out: imported ones, which are the cook's own; one with an unreadable amount,
    /// which can't move; an untouched one, which moves anyway; and one beside a flagged copy, whose place it would take.
    private static func droppedCopies(
        of bundled: [RecipeModel], in backup: [RecipeModel], library: WholeLibrary, unreadableAmounts: Set<UUID>,
        seeded: Set<String>
    ) -> [UUID: [RecipeModel]] {
        let bundledIDs = Set(bundled.map(\.id))
        let idsByName = Dictionary(
            library.recipes.filter { bundledIDs.contains($0.id) }.map { ($0.name.nameKey, $0.id) },
            uniquingKeysWith: { first, _ in first })
        let taken = library.ids.union(bundledIDs)
        let unheld = backup.filter { !taken.contains($0.id) }
        let flaggedNames = Set(unheld.filter(\.isSampleRecipe).map(\.name.nameKey))
        var found: [UUID: [RecipeModel]] = [:]
        for copy in unheld where !copy.isSampleRecipe && copy.importedFromURL == nil
            && !flaggedNames.contains(copy.name.nameKey)
            && !copy.ingredients.contains(where: { unreadableAmounts.contains($0.id) })
            && !LegacySeedText.isUntouched(copy, seeded: seeded) {
            if let id = idsByName[copy.name.nameKey] { found[id, default: []].append(copy) }
        }
        return found
    }

    /// The `copies` that are a built-in the cook edited, by the text they still share with a version of it: the name
    /// isn't enough, as the cook may have written a recipe of their own under it. A bundled recipe has room for one, so
    /// it's the most cooked.
    private static func editedCopies(among copies: [UUID: [RecipeModel]], versions: [RecipeModel]) -> Set<UUID> {
        let versionsByID = Dictionary(grouping: versions.filter { copies[$0.id] != nil }, by: \.id)
        return Set(copies.compactMap { id, copies -> UUID? in
            let shipped = versionsByID[id, default: []].map(SharedText.init)
            let edited = copies.filter { copy in
                let text = SharedText(copy)
                return shipped.contains { text.isEdit(of: $0) }
            }
            return edited.max { $0.cookCount < $1.cookCount }?.id
        })
    }

    /// What tells an edited copy from another recipe of the same name.
    private struct SharedText {
        /// Steps long enough that two cooks wouldn't write the same one: "Serve straight away." is in many recipes.
        let steps: Set<String>
        /// By word, as the builds that seeded these copies split amounts from names differently.
        let ingredientWords: Set<String>

        init(_ recipe: RecipeModel) {
            steps = Set(recipe.instructions.map(\.nameKey).filter { $0.count >= 40 })
            ingredientWords = Set(recipe.ingredients.flatMap { line in
                line.name.lowercased().split { !$0.isLetter }.filter { $0.count >= 3 }.map(String.init)
            })
        }

        /// One step is the same, or 4 in 5 of the ingredients' words are. Of the 246 copies old builds seeded under a
        /// name still in use, 237 pass on a step and 240 on the words; of all pairs of bundled recipes, 2 pass.
        func isEdit(of other: SharedText) -> Bool {
            if !steps.isDisjoint(with: other.steps) { return true }
            let all = ingredientWords.union(other.ingredientWords).count
            return all > 0 && ingredientWords.intersection(other.ingredientWords).count * 5 >= all * 4
        }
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
