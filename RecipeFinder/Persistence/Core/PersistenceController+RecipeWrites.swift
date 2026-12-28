import CoreData
import Foundation

/// What `updateRecipesInBackground` did: ids rewritten, and the stored copies it left alone because they changed.
struct BackgroundRecipeUpdate: Sendable {
    var written: Set<UUID> = []
    var kept: [RecipeModel] = []
}

/// Single-recipe create/update/delete/favorite/cook/rating writes, plus the background content refresh.
extension PersistenceController {

    @discardableResult
    func saveRecipe(parameters: RecipeSaveParameters) -> Bool {
        guard ensureStoreIsReady() else { return false }

        let context = container.viewContext

        guard let entity = NSEntityDescription.entity(forEntityName: Entity.recipe, in: context) else {
            persistenceLogger.error("❌ Failed to find Recipe entity")
            return false
        }
        
        let recipe = NSManagedObject(entity: entity, insertInto: context)
        guard Self.populate(recipe, from: parameters) else { return false }

        do {
            try saveChanges(context)
            persistenceLogger.debug("✅ Recipe '\(parameters.name)' saved successfully")

            BadgeManager.shared.checkAndUnlockBadges(recipeCount: fetchCollectedRecipeCount())
            return true
        } catch {
            persistenceLogger.error("❌ Failed to save recipe '\(parameters.name)': \(error.localizedDescription)")
            return false
        }
    }

    /// Rewrites existing recipes' content on a background context in one save (the stale-sample refresh touched up to
    /// ~330 recipes one main-thread save at a time). Cook history is re-read from the store, never overwritten.
    /// Missing ids are skipped. With `snapshots`, a recipe whose stored copy no longer matches its snapshot (or has
    /// none) is skipped too — an edit, favourite or rating synced in from iCloud since the caller read it wins.
    /// Returns the ids written plus the stored copy of each one skipped for a changed snapshot, or nil if the save failed.
    func updateRecipesInBackground(
        _ models: [RecipeModel], unlessChangedSince snapshots: [UUID: RecipeModel]? = nil
    ) async -> BackgroundRecipeUpdate? {
        guard !models.isEmpty else { return BackgroundRecipeUpdate() }
        guard ensureStoreIsReady() else { return nil }
        let container = self.container
        return await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                do {
                    var result = BackgroundRecipeUpdate()
                    for model in models {
                        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                        request.predicate = Self.recipeIdPredicate(model.id)
                        request.fetchLimit = 1
                        guard let object = try context.fetch(request).first else { continue }
                        if let snapshots {
                            guard let stored = Self.mapToRecipeModel(object) else { continue }
                            guard let snapshot = snapshots[model.id],
                                  BundledRecipeCatalog.isUnchanged(stored, since: snapshot) else {
                                result.kept.append(stored)
                                continue
                            }
                        }
                        let cookCount = object.value(forKey: RecipeKey.cookCount)
                        let lastCookedAt = object.value(forKey: RecipeKey.lastCookedAt)
                        guard Self.populate(object, from: RecipeSaveParameters(from: model)) else { continue }
                        object.setValue(cookCount, forKey: RecipeKey.cookCount)
                        object.setValue(lastCookedAt, forKey: RecipeKey.lastCookedAt)
                        result.written.insert(model.id)
                    }
                    try context.save()
                    continuation.resume(returning: result)
                } catch {
                    persistenceLogger.error("❌ Failed to batch-update recipes: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Inserts a new recipe or updates the stored one. `includingCookHistory` lets a debug seed write
    /// `cookCount`/`lastCookedAt` onto a stored recipe; normal edits leave them to `recordCook(_:)`.
    @discardableResult
    func saveRecipeModel(_ recipe: RecipeModel, includingCookHistory: Bool = false) -> Bool {
        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.recipeIdPredicate(recipe.id)
        fetchRequest.fetchLimit = 1

        do {
            let existingRecipes = try context.fetch(fetchRequest)
            if !existingRecipes.isEmpty {
                return updateRecipe(recipe, includingCookHistory: includingCookHistory)
            } else {
                return saveRecipe(parameters: RecipeSaveParameters(from: recipe))
            }
        } catch {
            persistenceLogger.error("❌ Failed to check if recipe exists, creating new: \(error.localizedDescription)")
            return saveRecipe(parameters: RecipeSaveParameters(from: recipe))
        }
    }
    
    func deleteRecipe(withId id: UUID) {
        guard ensureStoreIsReady() else { return }
        
        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.recipeIdPredicate(id)

        do {
            // Every row with the id: with iCloud sync on, another device's copy may not be merged yet.
            let rows = try context.fetch(fetchRequest)
            guard !rows.isEmpty else {
                persistenceLogger.debug("⚠️ Recipe with id \(id) not found")
                return
            }

            for row in rows { context.delete(row) }
            try context.save()
            persistenceLogger.debug("✅ Recipe deleted successfully")
        } catch {
            persistenceLogger.error("❌ Failed to delete recipe: \(error.localizedDescription)")
        }
    }
    
    @discardableResult
    func updateRecipe(_ recipe: RecipeModel, includingCookHistory: Bool = false) -> Bool {
        guard ensureStoreIsReady() else { return false }

        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.recipeIdPredicate(recipe.id)

        do {
            // Every row with the id: with iCloud sync on, another device's copy may not be merged yet.
            let rows = try context.fetch(fetchRequest)
            guard !rows.isEmpty else {
                persistenceLogger.debug("⚠️ Recipe with id \(recipe.id) not found")
                return false
            }

            guard Self.rewrite(rows, with: recipe, includingCookHistory: includingCookHistory) else { return false }
            try saveChanges(context)
            persistenceLogger.debug("✅ Recipe '\(recipe.name)' updated successfully")
            return true
        } catch {
            persistenceLogger.error("❌ Failed to update recipe: \(error.localizedDescription)")
            return false
        }
    }
    
    /// Writes `recipe` onto its stored rows without saving; false when it can't be encoded.
    static func rewrite(_ rows: [NSManagedObject], with recipe: RecipeModel, includingCookHistory: Bool) -> Bool {
        let parameters = RecipeSaveParameters(from: recipe)
        for managedRecipe in rows {
            // cookCount/lastCookedAt normally untouched — recordCook(_:) owns them, preserving cook history across edits.
            // Restore is the exception: it writes the merged history from a backup.
            let cookCount = managedRecipe.value(forKey: RecipeKey.cookCount)
            let lastCookedAt = managedRecipe.value(forKey: RecipeKey.lastCookedAt)
            guard populate(managedRecipe, from: parameters) else { return false }
            if !includingCookHistory {
                managedRecipe.setValue(cookCount, forKey: RecipeKey.cookCount)
                managedRecipe.setValue(lastCookedAt, forKey: RecipeKey.lastCookedAt)
            }
            // A removed hero photo stays nil (populate stores a new recipe's missing photo as "").
            managedRecipe.setValue(recipe.imageName, forKey: RecipeKey.imageName)
        }
        return true
    }

    /// Recipe lookup by id. `nonisolated static` so it can be built inside a `performBackgroundTask` closure without
    /// touching the @MainActor instance.
    nonisolated static func recipeIdPredicate(_ id: UUID) -> NSPredicate {
        NSPredicate(format: "\(RecipeKey.id) == %@", id as CVarArg)
    }

    /// Increments `cookCount` and stamps `lastCookedAt` on a background context so the post-cook flow never blocks
    /// the main thread; `await`s the save so callers/tests observe a completed write. Bypasses `updateRecipe` since
    /// cook history is separate from content edits.
    func recordCook(withId id: UUID) async {
        guard ensureStoreIsReady() else { return }
        let container = self.container
        await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                fetchRequest.predicate = Self.recipeIdPredicate(id)
                fetchRequest.fetchLimit = 1
                do {
                    guard let recipe = try context.fetch(fetchRequest).first else {
                        persistenceLogger.debug("⚠️ Recipe with id \(id) not found")
                        continuation.resume()
                        return
                    }
                    let current = recipe.value(forKey: RecipeKey.cookCount) as? Int ?? 0
                    recipe.setValue(current + 1, forKey: RecipeKey.cookCount)
                    recipe.setValue(Date(), forKey: RecipeKey.lastCookedAt)
                    try context.save()
                    persistenceLogger.debug("✅ Cook recorded for recipe \(id), count now \(current + 1)")
                } catch {
                    persistenceLogger.error("❌ Failed to record cook: \(error.localizedDescription)")
                }
                continuation.resume()
            }
        }
    }

    /// Persists a rating on a background context (off the main thread); `await`s the save.
    func updateRating(withId id: UUID, rating: Int) async {
        guard ensureStoreIsReady() else { return }
        let container = self.container
        await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                fetchRequest.predicate = Self.recipeIdPredicate(id)
                fetchRequest.fetchLimit = 1
                do {
                    guard let recipe = try context.fetch(fetchRequest).first else {
                        persistenceLogger.debug("⚠️ Recipe with id \(id) not found")
                        continuation.resume()
                        return
                    }
                    recipe.setValue(rating, forKey: RecipeKey.rating)
                    try context.save()
                    persistenceLogger.debug("✅ Rating updated to \(rating) for recipe \(id)")
                } catch {
                    persistenceLogger.error("❌ Failed to update rating: \(error.localizedDescription)")
                }
                continuation.resume()
            }
        }
    }

    func toggleFavorite(withId id: UUID) {
        guard ensureStoreIsReady() else { return }
        
        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.recipeIdPredicate(id)
        fetchRequest.fetchLimit = 1
        
        do {
            guard let recipe = try context.fetch(fetchRequest).first else {
                persistenceLogger.debug("⚠️ Recipe with id \(id) not found")
                return
            }
            
            let currentFavorite = recipe.value(forKey: RecipeKey.isFavorite) as? Bool ?? false
            let newFavorite = !currentFavorite
            recipe.setValue(newFavorite, forKey: RecipeKey.isFavorite)
            
            try context.save()
            persistenceLogger.debug("✅ Recipe favorite status toggled to \(newFavorite)")
        } catch {
            persistenceLogger.error("❌ Failed to toggle favorite: \(error.localizedDescription)")
        }
    }
}
