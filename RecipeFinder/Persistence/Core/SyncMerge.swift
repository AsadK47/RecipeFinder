import Foundation

/// Merge rules for lists the store shares with the cook's other devices (Data safety 2/4). Once iCloud sync is on,
/// the store can hold rows this device never saw, so "replace the store with my list" would delete them everywhere.
/// Rows are matched by `id`; within one list the first row with an id wins.
enum SyncMerge {
    /// Applies this device's edits (`base` → `local`) to the current `store`, keeping everything else:
    /// - rows deleted here (in `base`, not in `local`) are deleted;
    /// - rows added or changed here win;
    /// - rows left unchanged here take the store's version (another device may have edited them), or are dropped
    ///   when the store no longer has them (deleted on another device or by Reset there);
    /// - rows only the store has (added elsewhere) are kept, after this device's rows, in store order.
    static func applyEdits<Value: Equatable, ID: Hashable>(
        base: [Value],
        local: [Value],
        store: [Value],
        id: (Value) -> ID
    ) -> [Value] {
        let baseByID = firstByID(base, id: id)
        let storeByID = firstByID(store, id: id)
        let localIDs = Set(local.map(id))
        let deletedHere = Set(baseByID.keys).subtracting(localIDs)

        var seen = Set<ID>()
        var merged: [Value] = []
        for row in local where seen.insert(id(row)).inserted {
            let rowID = id(row)
            if let before = baseByID[rowID], before == row {
                if let current = storeByID[rowID] { merged.append(current) }
            } else {
                merged.append(row)
            }
        }
        for row in store where !deletedHere.contains(id(row)) && seen.insert(id(row)).inserted {
            merged.append(row)
        }
        return merged
    }

    /// Adds a kept copy to the store without deleting anything: the copy's rows win (they hold edits the store
    /// missed), rows only the store has are kept after them. Used when a device first moves its blob into a
    /// store that may already hold another device's rows, and after a save that only reached the kept copy.
    static func addKeptCopy<Value, ID: Hashable>(_ kept: [Value], to store: [Value], id: (Value) -> ID) -> [Value] {
        var seen = Set<ID>()
        return (kept + store).filter { seen.insert(id($0)).inserted }
    }

    /// Folds rows that mean the same thing (`key`) but have different ids — "Eggs" added on two devices — into one.
    /// Every device must keep the *same* row, or two devices could each delete the other's and leave none: the kept
    /// row is the lowest `rank` (fixed and identical on every device), so the one kept everywhere is never deleted,
    /// even by a device that hasn't received every row yet. `fold` gives the kept row what it takes from the others;
    /// it must not depend on their order. The kept row stays where it is.
    ///
    /// Two-phase, so nothing is lost when devices fold at once: another row is deleted only once the kept row *as
    /// stored* already holds what it adds; otherwise the kept row is updated now and the other row waits for a later
    /// load. (Two devices each writing their own fold of the kept row would otherwise lose one device's copies.)
    static func foldSameThing<Value: Equatable>(
        _ rows: [Value],
        key: (Value) -> AnyHashable,
        rank: (Value) -> String,
        fold: (_ kept: Value, _ others: [Value]) -> Value
    ) -> [Value] {
        var replacement: [Int: Value] = [:]
        var dropped = Set<Int>()
        for indices in Dictionary(grouping: rows.indices, by: { key(rows[$0]) }).values where indices.count > 1 {
            guard let keptIndex = indices.min(by: { rank(rows[$0]) < rank(rows[$1]) }) else { continue }
            let kept = rows[keptIndex]
            let others = indices.filter { $0 != keptIndex }
            replacement[keptIndex] = fold(kept, others.map { rows[$0] })
            dropped.formUnion(others.filter { fold(kept, [rows[$0]]) == kept })
        }
        return rows.indices.filter { !dropped.contains($0) }.map { replacement[$0] ?? rows[$0] }
    }

    private static func firstByID<Value, ID: Hashable>(_ rows: [Value], id: (Value) -> ID) -> [ID: Value] {
        var byID: [ID: Value] = [:]
        for row in rows where byID[id(row)] == nil { byID[id(row)] = row }
        return byID
    }
}

/// Built-in recipes are added on every device with the same ids, so once iCloud sync brings two devices together
/// the store holds two rows per recipe (Data safety 2/4). This folds them into one, keeping what the cook did to
/// either copy (cooks, favourite, rating, photos).
///
/// Every device must delete the *same* copies, or two devices could each delete the other's and leave none. So the
/// kept copy is the one with the lowest iCloud record name — fixed once uploaded and identical on every device.
/// The copy every device keeps is never deleted, even by a device that hasn't received every copy yet. A copy not
/// uploaded yet has no record name, so its recipe waits for a later pass.
enum RecipeCopyMerge {
    struct Copy {
        let recordName: String?
        let recipe: RecipeModel
    }

    struct Plan: Equatable {
        /// Record name of a kept copy → its merged content, only where that differs from what it holds.
        var update: [String: RecipeModel] = [:]
        /// Record names of the copies to delete.
        var delete: Set<String> = []

        var isEmpty: Bool { update.isEmpty && delete.isEmpty }
    }

    static func plan(_ copies: [Copy]) -> Plan {
        var plan = Plan()
        for group in Dictionary(grouping: copies, by: { $0.recipe.id }).values where group.count > 1 {
            let named = group.compactMap { copy in copy.recordName.map { NamedCopy(name: $0, recipe: copy.recipe) } }
            guard named.count == group.count,
                  let keep = named.min(by: { $0.name < $1.name }) else { continue }
            let others = named.filter { $0.name != keep.name }
            let merged = merging(others.map { $0.recipe }, into: keep.recipe)
            // `==` skips the sample flag, and a copy the cook added to their recipes must stay theirs.
            if merged != keep.recipe || merged.isSampleRecipe != keep.recipe.isSampleRecipe {
                plan.update[keep.name] = merged
            }
            plan.delete.formUnion(others.map { $0.name })
        }
        return plan
    }

    private struct NamedCopy {
        let name: String
        let recipe: RecipeModel
    }

    /// Ids held more than once: the only recipes worth asking iCloud about.
    static func repeatedIDs(in recipes: [RecipeModel]) -> Set<UUID> {
        var seen = Set<UUID>()
        return Set(recipes.filter { !seen.insert($0.id).inserted }.map { $0.id })
    }

    /// The list shows each recipe once while copies wait to be merged; the first copy of each id stays.
    static func oneCopyEach(_ recipes: [RecipeModel]) -> [RecipeModel] {
        var seen = Set<UUID>()
        return recipes.filter { seen.insert($0.id).inserted }
    }

    /// The kept copy's text stays; the cook's own marks from every copy are added to it.
    private static func merging(_ others: [RecipeModel], into kept: RecipeModel) -> RecipeModel {
        var merged = kept
        for other in others {
            merged.cookCount = max(merged.cookCount, other.cookCount)
            merged.lastCookedAt = [merged.lastCookedAt, other.lastCookedAt].compactMap { $0 }.max()
            merged.isFavorite = merged.isFavorite || other.isFavorite
            // Added to my recipes on either device (`PicturelessRecipes`) stays added.
            merged.isSampleRecipe = merged.isSampleRecipe && other.isSampleRecipe
            if kept.rating == 0 { merged.rating = max(merged.rating, other.rating) }
            merged.photoNames += other.photoNames.filter { !merged.photoNames.contains($0) }
            if let hero = losingHero(of: other, keptIn: merged) { merged.imageName = hero }
        }
        return merged
    }

    /// The cook's own hero photo on a copy that goes becomes the kept copy's hero when that copy shows none of the
    /// cook's own (none, a web picture or built-in art) — otherwise the photo would leave the recipe. It takes the
    /// hero slot, not the gallery: every hero is saved at `RecipeImages/<recipe id>.jpg`, so as a gallery entry the
    /// next hero chosen would overwrite it (and removing that hero would leave the gallery pointing at it). Web
    /// pictures and built-in art aren't the cook's photos, so a losing one never replaces anything.
    private static func losingHero(of other: RecipeModel, keptIn merged: RecipeModel) -> String? {
        guard let hero = other.imageName, RecipePhotoSync.syncablePath(hero) != nil,
              !showsOwnPhoto(merged.imageName), !merged.photoNames.contains(hero) else { return nil }
        return hero
    }

    /// Whether a hero reference is the cook's own file — synced (`RecipeImages/<name>.jpg`) or a legacy absolute path.
    private static func showsOwnPhoto(_ imageName: String?) -> Bool {
        guard let imageName, !imageName.isEmpty else { return false }
        return RecipePhotoSync.syncablePath(imageName) != nil || imageName.hasPrefix("/")
    }
}
