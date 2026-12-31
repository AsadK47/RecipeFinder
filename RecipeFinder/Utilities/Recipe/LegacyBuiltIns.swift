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
        /// Its text is the cook's own, so the bundled id counts as edited from now on and never hides for want of a picture.
        let keepsOwnText: Bool
        /// Those of `legacyIDs` whose text is the cook's own and isn't in `recipe`, which took their marks alone.
        let marksOnlyIDs: [UUID]
    }

    /// The names and recipes a library holds before a backup is restored into it, which adds one recipe a name.
    struct Taken {
        var names: Set<String>
        let ids: Set<UUID>
    }

    /// Copies that may be legacy: built-ins whose id isn't one we ship, and unflagged recipes that still read exactly as
    /// an old build seeded them. The repair that flagged old copies knew the names of its own build alone, so 162 of
    /// them never were. A recipe the cook wrote under a shipped name matches no fingerprint and isn't one.
    static func candidates(in library: [RecipeModel], shippedIDs: Set<UUID>, seeded: Set<String>) -> [RecipeModel] {
        library.filter { !shippedIDs.contains($0.id) && ($0.isSampleRecipe || LegacySeedText.isUntouched($0, seeded: seeded)) }
    }

    /// What we have shipped: the bundled recipes today and before, the fingerprints of the text old builds seeded, and
    /// the starters' ids.
    struct Shipped: Sendable {
        let current: [RecipeModel]
        let history: [RecipeModel]
        let seeded: Set<String>
        var starterIDs = Set(SeedRecipeProvider.recipes.map(\.id))
    }

    /// The moves for `library`, whose recipes each have their own id. `edited` are the built-ins saved from the recipe
    /// editor on this device. A copy whose name was never shipped stays as it is, and so does one whose own text has no
    /// room. In a restore (`taken`) a copy can't stay under a taken name: it's the first to bring its text when the library
    /// holds the bundled recipe, and without room its marks alone are folded in. The copy lowest in `ranks` (0 when it has none) goes before others.
    static func moves(
        library: [RecipeModel], shipped: Shipped, edited: Set<UUID>, ranks: [UUID: Int] = [:], taken: Taken? = nil
    ) -> [Move] {
        let current = shipped.current
        let storedByID = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let bundledIDs = bundledIDsByName(current: current, history: shipped.history)
        let versions = Dictionary(grouping: current + shipped.history, by: \.id)
        let legacy = candidates(
            in: library, shippedIDs: shipped.starterIDs.union(current.map(\.id)), seeded: shipped.seeded)
        let copiesByID = Dictionary(grouping: legacy) { bundledIDs[$0.name.nameKey] }
        return current.compactMap { fresh in
            guard let copies = copiesByID[fresh.id] else { return nil }
            // Text we shipped can be replaced. Any other is the cook's: edits were recorded from 16 Dec 2026 alone, and
            // on the device that made them alone.
            func isShippedText(_ recipe: RecipeModel) -> Bool {
                guard !edited.contains(recipe.id) else { return false }
                return LegacySeedText.isUntouched(recipe, seeded: shipped.seeded)
                    || versions[fresh.id, default: []].contains { BundledRecipeCatalog.hasSameContent($0, recipe) }
            }
            // By id, so two devices folding the same copies end up with the same recipe.
            func order(_ copy: RecipeModel) -> (Int, Int, String) {
                // A bundled recipe the library lacks is added under the copy's name, so that one must be free.
                let goesFirst = taken.map { $0.names.contains(copy.name.nameKey) == $0.ids.contains(fresh.id) } ?? true
                return (goesFirst ? 0 : 1, ranks[copy.id, default: 0], copy.id.uuidString)
            }
            let ordered = copies.sorted { order($0) < order($1) }
            return move(ordered, into: storedByID[fresh.id], fresh: fresh, isShippedText: isShippedText, taken: taken)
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

    /// Nil when every copy has text of the cook's own that the bundled id can't take, because it holds another.
    private static func move(
        _ copies: [RecipeModel], into stored: RecipeModel?, fresh: RecipeModel,
        isShippedText: (RecipeModel) -> Bool, taken: Taken?
    ) -> Move? {
        // A recipe has room for one text of the cook's own; any other such copy stays where it can, so none is lost.
        let ownText = stored.map(isShippedText) ?? true ? copies.first { !isShippedText($0) } : nil
        let kept = ownText ?? stored
        var names = taken?.names ?? []
        if let taken, let kept, !taken.ids.contains(fresh.id) { names.insert(kept.name.nameKey) }
        var folded: [RecipeModel] = []
        var marksOnlyIDs: [UUID] = []
        for copy in copies {
            if copy.id == ownText?.id || isShippedText(copy) {
                folded.append(copy)
            } else if taken != nil, !names.insert(copy.name.nameKey).inserted {
                folded.append(copy)
                marksOnlyIDs.append(copy.id)
            }
        }
        guard let first = folded.first else { return nil }

        var recipe = kept ?? fresh.keepingServings(of: first)
        recipe.id = fresh.id
        // A bundled recipe added to My recipes stays the cook's own.
        recipe.isSampleRecipe = stored?.isSampleRecipe ?? true
        let copiesOfIt = [stored].compactMap { $0 } + folded
        recipe.isFavorite = copiesOfIt.contains(where: \.isFavorite)
        recipe.cookCount = cooks(of: copiesOfIt)
        recipe.lastCookedAt = copiesOfIt.compactMap(\.lastCookedAt).max()
        recipe.rating = copiesOfIt.map(\.rating).max() ?? 0
        recipe.tags = RecipeTagList.shown(copiesOfIt.flatMap(\.tags))
        let heroes = copiesOfIt.compactMap(\.imageName).filter(RecipeCopyMerge.showsOwnPhoto)
        recipe.imageName = heroes.first ?? stored?.imageName ?? fresh.imageName
        // A second hero keeps its file, which is named after its own copy's id, as a gallery photo.
        var seen = Set<String>()
        recipe.photoNames = (copiesOfIt.flatMap(\.photoNames) + heroes.dropFirst())
            .filter { $0 != heroes.first && seen.insert($0).inserted }
        return Move(recipe: recipe, legacyIDs: folded.map(\.id), keepsOwnText: ownText != nil, marksOnlyIDs: marksOnlyIDs)
    }

    /// Every cook of `copies`. Two last cooked at the same moment hold the same cooks: another device, or a restored
    /// backup, folded one into the other already. A backup writes whole seconds, so that's the same moment here.
    private static func cooks(of copies: [RecipeModel]) -> Int {
        // The store holds 32 bits, and a damaged backup can give any number.
        func sum(_ counts: [Int]) -> Int {
            counts.reduce(0) { min($0 + min(max($1, 0), Int(Int32.max)), Int(Int32.max)) }
        }
        let sameMoment = Dictionary(grouping: copies) { $0.lastCookedAt?.timeIntervalSince1970.rounded(.down) }
        return sum(sameMoment.map { cookedAt, copies in
            let counts = copies.map(\.cookCount)
            return cookedAt == nil ? sum(counts) : counts.max() ?? 0
        })
    }
}

extension LegacySeedText {
    /// Whether `recipe` reads exactly as an old build seeded it. Diet flags and ingredient groups count: none had any.
    static func isUntouched(_ recipe: RecipeModel, seeded: Set<String>) -> Bool {
        recipe.dietaryInfo == DietaryInfo() && recipe.ingredients.allSatisfy { $0.section == nil }
            && seeded.contains(fingerprint(of: recipe))
    }

    static func fingerprint(of recipe: RecipeModel) -> String {
        fingerprint(
            name: recipe.name, category: recipe.category, difficulty: recipe.difficulty,
            prepTime: recipe.prepTime, cookingTime: recipe.cookingTime, servings: recipe.baseServings,
            ingredients: recipe.ingredients.map { ($0.baseQuantity, $0.unit, $0.writtenName) },
            prePrep: recipe.prePrepInstructions, steps: recipe.instructions, notes: recipe.notes,
            cuisine: recipe.cuisine ?? "")
    }
}
