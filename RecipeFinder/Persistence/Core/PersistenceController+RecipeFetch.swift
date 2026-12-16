import CoreData
import Foundation

/// Recipe fetch/count queries and managed-object → model mapping.
extension PersistenceController {

    /// Recipes in the library: every list, search, count and lookup reads through this, so a recipe in Recently
    /// Deleted shows nowhere else (`PersistenceController+RecentlyDeleted`).
    nonisolated static var inLibraryPredicate: NSPredicate {
        NSPredicate(format: "%K == nil", RecipeKey.deletedAt)
    }

    func fetchRecipes() -> [RecipeModel] {
        guard ensureStoreIsReady() else { return [] }
        
        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.inLibraryPredicate
        fetchRequest.sortDescriptors = [
            NSSortDescriptor(
                key: RecipeKey.name,
                ascending: true,
                selector: #selector(NSString.localizedCaseInsensitiveCompare(_:))
            )
        ]

        do {
            let results = try context.fetch(fetchRequest)
            persistenceLogger.debug("✅ Fetched \(results.count) recipes from database")
            return results.compactMap(Self.mapToRecipeModel)
        } catch {
            persistenceLogger.error("❌ Failed to fetch recipes: \(error.localizedDescription)")
            return []
        }
    }

    /// Off-main-thread fetch + per-recipe JSON decode on a background context; use for view loads so large libraries don't freeze the UI.
    func fetchRecipesAsync() async -> [RecipeModel] {
        guard ensureStoreIsReady() else { return [] }
        let container = self.container
        return await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                request.predicate = Self.inLibraryPredicate
                request.sortDescriptors = [
                    NSSortDescriptor(
                        key: RecipeKey.name,
                        ascending: true,
                        selector: #selector(NSString.localizedCaseInsensitiveCompare(_:))
                    )
                ]
                do {
                    let results = try context.fetch(request)
                    continuation.resume(returning: results.compactMap(Self.mapToRecipeModel))
                } catch {
                    persistenceLogger.error("❌ Async recipe fetch failed: \(error.localizedDescription)")
                    continuation.resume(returning: [])
                }
            }
        }
    }

    /// Fetches the single recipe with `id`; the detail screen re-reads on appear to avoid stale in-memory copies.
    func fetchRecipe(withId id: UUID) -> RecipeModel? {
        guard ensureStoreIsReady() else { return nil }

        let context = container.viewContext
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            Self.recipeIdPredicate(id), Self.inLibraryPredicate,
        ])
        request.fetchLimit = 1

        do {
            return try context.fetch(request).first.flatMap(Self.mapToRecipeModel)
        } catch {
            persistenceLogger.error("❌ Failed to fetch recipe \(id): \(error.localizedDescription)")
            return nil
        }
    }

    func fetchRecipeCount() -> Int {
        guard ensureStoreIsReady() else { return 0 }
        
        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.predicate = Self.inLibraryPredicate

        do {
            return try context.count(for: fetchRequest)
        } catch {
            persistenceLogger.error("❌ Failed to fetch recipe count: \(error.localizedDescription)")
            return 0
        }
    }
    
    func getRecipeCount() -> Int {
        return fetchRecipeCount()
    }

    /// Recipes the user actually collected — excludes bundled starter recipes, so collection badges
    /// ("First Bite", "Getting Hungry") reflect what they added, not the seeds every library starts with.
    func fetchCollectedRecipeCount() -> Int {
        guard ensureStoreIsReady() else { return 0 }
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            NSPredicate(format: "\(RecipeKey.isSampleRecipe) != YES"), Self.inLibraryPredicate,
        ])
        do {
            return try container.viewContext.count(for: request)
        } catch {
            persistenceLogger.error("❌ Failed to count collected recipes: \(error.localizedDescription)")
            return 0
        }
    }
    
    nonisolated static func mapToRecipeModel(_ object: NSManagedObject) -> RecipeModel? {
        guard 
            let id = object.value(forKey: RecipeKey.id) as? UUID,
            let name = object.value(forKey: RecipeKey.name) as? String,
            let ingredientsData = object.value(forKey: RecipeKey.ingredients) as? Data
        else {
            persistenceLogger.debug("⚠️ Skipping recipe with missing required fields")
            return nil
        }
        
        guard let ingredients = try? JSONDecoder().decode([Ingredient].self, from: ingredientsData) else {
            persistenceLogger.error("❌ Failed to decode ingredients for '\(name)'")
            return nil
        }
        
        let category = object.value(forKey: RecipeKey.category) as? String ?? "Uncategorized"
        let difficulty = object.value(forKey: RecipeKey.difficulty) as? String ?? "Unknown"
        let prepTime = object.value(forKey: RecipeKey.prepTime) as? String ?? "Unknown"
        let cookingTime = object.value(forKey: RecipeKey.cookingTime) as? String ?? "Unknown"
        let baseServings = object.value(forKey: RecipeKey.baseServings) as? Int ?? 1
        let currentServings = object.value(forKey: RecipeKey.currentServings) as? Int ?? baseServings
        let prePrepInstructions = object.value(forKey: RecipeKey.prePrepInstructions) as? [String] ?? []
        let instructions = object.value(forKey: RecipeKey.instructions) as? [String] ?? []
        let notes = object.value(forKey: RecipeKey.notes) as? String ?? ""
        let imageName = object.value(forKey: RecipeKey.imageName) as? String
        let isFavorite = object.value(forKey: RecipeKey.isFavorite) as? Bool ?? false
        let isSampleRecipe = object.value(forKey: RecipeKey.isSampleRecipe) as? Bool ?? false
        let tags = (object.value(forKey: RecipeKey.tags) as? [String]) ?? []
        let dietaryInfo: DietaryInfo = {
            guard let data = object.value(forKey: RecipeKey.dietaryInfo) as? Data,
                  let decoded = try? JSONDecoder().decode(DietaryInfo.self, from: data)
            else { return DietaryInfo() }
            return decoded
        }()
        let cookCount    = object.value(forKey: RecipeKey.cookCount)    as? Int ?? 0
        let lastCookedAt = object.value(forKey: RecipeKey.lastCookedAt) as? Date
        let rating       = object.value(forKey: RecipeKey.rating)       as? Int ?? 0
        let photoNames   = (object.value(forKey: RecipeKey.photoNames)  as? [String]) ?? []
        let sourceText   =  object.value(forKey: RecipeKey.sourceText)  as? String
        // Imports before 86c9682 stored a course ("Dinner") as the cuisine, and before owner #40 a diet or occasion
        // ("Vegetarian", "Christmas"): read it as none, so it leaves the cuisine filter and Globetrotter without a write.
        // Imports only (they keep their source text): such a word typed on a recipe made in the editor stays; one typed
        // on an import reads as none too, accepted (the word lists hold no real cuisine).
        let cuisine      = (object.value(forKey: RecipeKey.cuisine)     as? String)
            .flatMap { sourceText != nil && RecipeParser.isNonCuisineOnly($0) ? nil : $0 }

        return RecipeModel(
            id: id,
            name: name,
            category: category,
            difficulty: difficulty,
            prepTime: prepTime,
            cookingTime: cookingTime,
            baseServings: baseServings,
            currentServings: currentServings,
            ingredients: ingredients,
            prePrepInstructions: prePrepInstructions,
            instructions: instructions,
            notes: notes,
            imageName: imageName,
            isFavorite: isFavorite,
            tags: tags,
            dietaryInfo: dietaryInfo,
            isSampleRecipe: isSampleRecipe,
            cookCount: cookCount,
            lastCookedAt: lastCookedAt,
            rating: rating,
            cuisine: cuisine,
            photoNames: photoNames,
            sourceText: sourceText
        )
    }
}
