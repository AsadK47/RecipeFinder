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

    /// Non-destructive restore: saves new recipes per `BackupMerge.mergedRecipesWithAdditions` (dedupes by id AND
    /// normalized name so re-imports don't duplicate) and restores user state (`BackupMerge.restoredUserState`) onto existing ones.
    /// Throws before any write when the library can't be read: every recipe would pass for new.
    /// Throws `BackupError.unsavedRecipes` when they can't be saved, and then none of them are.
    func mergeRecipes(_ incoming: [RecipeModel], unreadableAmounts: Set<UUID> = []) throws {
        // A recipe whose own save failed is still in the context: it would pass for stored and be left out.
        container.viewContext.rollback()
        let existing = try wholeLibrary().recipes
        let added = BackupMerge.mergedRecipesWithAdditions(existing: existing, incoming: incoming).added
        let shipped = Dictionary(
            (SeedRecipeProvider.recipes + BundledRecipeCatalog.load()).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let restored = BackupMerge.restoredUserState(
            existing: existing, incoming: incoming, unreadableAmounts: unreadableAmounts
        ) { stored in
            guard stored.isSampleRecipe, let fresh = shipped[stored.id] else { return false }
            return BundledRecipeCatalog.hasSameContent(stored, fresh)
        }
        // Suppress milestone-badge celebrations during restore: crossing count thresholds here would pop a parade of
        // sheets for a library the user already had. Badges still persist, mirroring how `BadgeManager.merge` silences
        // the explicitly-restored badges (BackupService.restore calls that straight after this).
        BadgeManager.shared.isBulkImporting = true
        defer { BadgeManager.shared.isBulkImporting = false }
        try saveTogether(added: added, restored: restored)
        if !added.isEmpty {
            BadgeManager.shared.checkAndUnlockBadges(recipeCount: fetchCollectedRecipeCount())
        }
    }

    /// Writes a restore's recipes in one save, or rolls them all back: part of a backup must not pass for the whole.
    private func saveTogether(added: [RecipeModel], restored: [RecipeModel]) throws {
        guard !added.isEmpty || !restored.isEmpty else { return }
        let context = container.viewContext
        do {
            let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
            let rows = Dictionary(grouping: try readRows(context, request)) { $0.value(forKey: RecipeKey.id) as? UUID }
            for recipe in added {
                // A row that wouldn't decode passes for missing; it is rewritten, never doubled.
                if let stored = rows[recipe.id] {
                    guard Self.rewrite(stored, with: recipe, includingCookHistory: false) else { throw BackupError.unsavedRecipes }
                } else {
                    let row = NSEntityDescription.insertNewObject(forEntityName: Entity.recipe, into: context)
                    guard Self.populate(row, from: RecipeSaveParameters(from: recipe)) else { throw BackupError.unsavedRecipes }
                }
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
