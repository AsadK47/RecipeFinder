import CoreData
import Foundation

/// Many-recipe writes: first-launch seeding and backup merge-restore. (`updateRecipesInBackground` moves here once
/// `agent/recently-deleted` lands — that branch edits it in `+RecipeWrites`.)
extension PersistenceController {

    /// Bulk-inserts starter recipes on a background context in one save so first launch doesn't freeze; skips
    /// per-recipe count/badge work by design. Returns `true` only if the save succeeded, so the caller can
    /// clear the "seeded" flag and retry next launch rather than strand the user with an empty library.
    @discardableResult
    func seedRecipes(_ models: [RecipeModel]) async -> Bool {
        guard ensureStoreIsReady() else { return false }
        let container = self.container
        return await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                guard let entity = NSEntityDescription.entity(forEntityName: Entity.recipe, in: context) else {
                    persistenceLogger.error("❌ Failed to find Recipe entity while seeding")
                    continuation.resume(returning: false)
                    return
                }
                for model in models {
                    let object = NSManagedObject(entity: entity, insertInto: context)
                    _ = Self.populate(object, from: RecipeSaveParameters(from: model))
                }
                do {
                    try context.save()
                    persistenceLogger.debug("✅ Seeded \(models.count) starter recipes")
                    continuation.resume(returning: true)
                } catch {
                    persistenceLogger.error("❌ Failed to seed starter recipes: \(error.localizedDescription)")
                    continuation.resume(returning: false)
                }
            }
        }
    }

    /// Writes each move's recipe under its bundled id and deletes the copies folded into it, all in one save, so no
    /// cook or photo is ever counted twice or lost in between (`LegacyBuiltIns`). A move is skipped when any of its
    /// rows changed since the caller read `snapshots`, or a recipe still has a second row from iCloud. Returns the
    /// bundled ids written, or nil when the save failed and nothing changed.
    func moveRecipes(_ moves: [LegacyBuiltIns.Move], unlessChangedSince snapshots: [UUID: RecipeModel]) async -> Set<UUID>? {
        guard !moves.isEmpty else { return [] }
        guard ensureStoreIsReady() else { return nil }
        let container = self.container
        return await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                // An edit saved while this pass runs stands: the save fails and the next load moves the rest.
                context.mergePolicy = NSMergePolicy.error
                do {
                    let ids = moves.flatMap { [$0.recipe.id] + $0.legacyIDs }
                    let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                    request.predicate = NSPredicate(format: "%K IN %@", RecipeKey.id, ids as NSArray)
                    let rows = Dictionary(grouping: try context.fetch(request)) { $0.value(forKey: RecipeKey.id) as? UUID }
                    var written: Set<UUID> = []
                    for move in moves {
                        let copies = move.legacyIDs.flatMap { rows[$0] ?? [] }
                        let existing = rows[move.recipe.id] ?? []
                        guard copies.count == move.legacyIDs.count,
                              existing.count == (snapshots[move.recipe.id] == nil ? 0 : 1),
                              (copies + existing).allSatisfy({ Self.isUnchanged($0, since: snapshots) }) else { continue }
                        let row = existing.first
                            ?? NSEntityDescription.insertNewObject(forEntityName: Entity.recipe, into: context)
                        guard Self.populate(row, from: RecipeSaveParameters(from: move.recipe)) else {
                            throw BackupError.unsavedRecipes
                        }
                        for copy in copies { context.delete(copy) }
                        written.insert(move.recipe.id)
                    }
                    if context.hasChanges { try context.save() }
                    continuation.resume(returning: written)
                } catch {
                    context.rollback()
                    persistenceLogger.error("❌ Failed to move recipes to their bundled ids: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Whether a row still reads as its snapshot, cooks included.
    nonisolated private static func isUnchanged(_ row: NSManagedObject, since snapshots: [UUID: RecipeModel]) -> Bool {
        guard let stored = mapToRecipeModel(row), let snapshot = snapshots[stored.id] else { return false }
        return BundledRecipeCatalog.isUnchanged(stored, since: snapshot)
            && stored.cookCount == snapshot.cookCount && stored.lastCookedAt == snapshot.lastCookedAt
    }

    /// Non-destructive restore: saves new recipes per `BackupMerge.mergedRecipesWithAdditions` (dedupes by id AND
    /// normalized name so re-imports don't duplicate) and restores user state (`BackupMerge.restoredUserState`) onto existing ones.
    /// A stored recipe that can't be read is repaired from the backup's copy of it, keeping what its row still holds.
    /// Throws before any write when the library can't be read: every recipe would pass for new.
    /// Throws `BackupError.unsavedRecipes` when they can't be saved, and then none of them are.
    func mergeRecipes(_ incoming: [RecipeModel], unreadableAmounts: Set<UUID> = []) throws {
        // A recipe whose own save failed is still in the context: it would pass for stored and be left out.
        container.viewContext.rollback()
        let library = try libraryRows()
        let incomingByID = Dictionary(incoming.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let shipped = Dictionary(
            (SeedRecipeProvider.recipes + BundledRecipeCatalog.load()).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let repaired = library.damaged.compactMap { row -> RecipeModel? in
            guard let id = row.value(forKey: RecipeKey.id) as? UUID,
                  let rows = library.byID[id], let backup = incomingByID[id] else { return nil }
            return Self.repairedModel(of: rows, from: backup, shipped: shipped[id])
        }
        let existing = library.recipes + repaired
        let added = BackupMerge.mergedRecipesWithAdditions(existing: existing, incoming: incoming).added
        let restored = BackupMerge.restoredUserState(
            existing: existing, incoming: incoming, unreadableAmounts: unreadableAmounts
        ) { stored in
            guard stored.isSampleRecipe, let fresh = shipped[stored.id] else { return false }
            return BundledRecipeCatalog.hasSameContent(stored, fresh)
        }
        // A repaired recipe is written even when the backup adds nothing to its state.
        let restoredIDs = Set(restored.map(\.id))
        let changed = restored + repaired.filter { !restoredIDs.contains($0.id) }
        // Suppress milestone-badge celebrations during restore: crossing count thresholds here would pop a parade of
        // sheets for a library the user already had. Badges still persist, mirroring how `BadgeManager.merge` silences
        // the explicitly-restored badges (BackupService.restore calls that straight after this).
        BadgeManager.shared.isBulkImporting = true
        defer { BadgeManager.shared.isBulkImporting = false }
        try saveTogether(added: added, restored: changed, onto: library.byID)
        if !added.isEmpty {
            BadgeManager.shared.checkAndUnlockBadges(recipeCount: fetchCollectedRecipeCount())
        }
    }

    /// One recipe from its unreadable rows (two for a while with iCloud sync on) and the backup's copy of it.
    private static func repairedModel(
        of rows: [NSManagedObject], from backup: RecipeModel, shipped: RecipeModel?
    ) -> RecipeModel {
        // A built-in the cook never edited gets today's ingredients: an older version's beside today's text would pass
        // for the cook's edit and never be refreshed again.
        var standIn = backup
        if let shipped, rows.contains(where: { row in
            let whole = repairedModel(of: row, from: shipped)
            return whole.isSampleRecipe && BundledRecipeCatalog.hasSameContent(whole, shipped)
        }) {
            standIn = shipped
        }
        var repaired = rows.reduce(standIn) { repaired, row in
            let own = repairedModel(of: row, from: repaired)
            return BackupMerge.restoredUserState(existing: [own], incoming: [repaired]) { _ in false }.first ?? own
        }
        // Each row's own photos: the backup doesn't carry the files.
        var seen = Set<String>()
        repaired.photoNames = rows
            .flatMap { $0.value(forKey: RecipeKey.photoNames) as? [String] ?? [] }
            .filter { seen.insert($0).inserted }
        repaired.imageName = rows
            .compactMap { $0.value(forKey: RecipeKey.imageName) as? String }
            .first { !$0.isEmpty } ?? repaired.imageName
        return repaired
    }

    /// Writes a restore's recipes in one save, or rolls them all back: part of a backup must not pass for the whole.
    /// `rows` are the store's, by recipe id.
    private func saveTogether(added: [RecipeModel], restored: [RecipeModel], onto rows: [UUID: [NSManagedObject]]) throws {
        guard !added.isEmpty || !restored.isEmpty else { return }
        let context = container.viewContext
        do {
            for recipe in added {
                let row = NSEntityDescription.insertNewObject(forEntityName: Entity.recipe, into: context)
                guard Self.populate(row, from: RecipeSaveParameters(from: recipe)) else { throw BackupError.unsavedRecipes }
            }
            for recipe in restored {
                guard let stored = rows[recipe.id],
                      Self.rewrite(stored, with: recipe, includingCookHistory: true) else { throw BackupError.unsavedRecipes }
            }
            try saveChanges(context)
        } catch {
            context.rollback()
            persistenceLogger.error("❌ Failed to save a backup's recipes: \(error.localizedDescription)")
            throw BackupError.unsavedRecipes
        }
    }
}
