import CoreData
import Foundation

/// Recipe fetch/count queries and managed-object → model mapping.
extension PersistenceController {

    /// Every recipe, or none when the library couldn't be read; whoever must tell the two apart asks `wholeLibrary()`.
    func fetchRecipes() -> [RecipeModel] {
        do {
            return try wholeLibrary().recipes
        } catch {
            // `wholeLibrary()` logged why.
            return []
        }
    }

    /// Every recipe whose row decodes. Throws `BackupError.unreadLibrary` when the read itself fails: a backup of none, or a restore
    /// that takes the cook's recipes for missing, would lose them.
    func wholeLibrary() throws -> WholeLibrary {
        guard ensureStoreIsReady() else { throw BackupError.unreadLibrary }

        let context = container.viewContext
        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        
        fetchRequest.sortDescriptors = [
            NSSortDescriptor(
                key: RecipeKey.name,
                ascending: true,
                selector: #selector(NSString.localizedCaseInsensitiveCompare(_:))
            )
        ]

        do {
            let results = try readRows(context, fetchRequest)
            persistenceLogger.debug("✅ Fetched \(results.count) recipes from database")
            return WholeLibrary(recipes: results.compactMap(Self.mapToRecipeModel))
        } catch {
            persistenceLogger.error("❌ Failed to fetch recipes: \(error.localizedDescription)")
            throw BackupError.unreadLibrary
        }
    }

    /// The whole library, or nil when it couldn't be read, which is not an empty one. Fetches and decodes on a
    /// background context, so large libraries don't freeze the UI.
    func readLibrary() async -> [RecipeModel]? {
        guard ensureStoreIsReady() else { return nil }
        let container = self.container
        let readRows = self.readRows
        return await withCheckedContinuation { continuation in
            container.performBackgroundTask { context in
                let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
                request.sortDescriptors = [
                    NSSortDescriptor(
                        key: RecipeKey.name,
                        ascending: true,
                        selector: #selector(NSString.localizedCaseInsensitiveCompare(_:))
                    )
                ]
                do {
                    let results = try readRows(context, request)
                    continuation.resume(returning: results.compactMap(Self.mapToRecipeModel))
                } catch {
                    persistenceLogger.error("❌ Library read failed: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Fetches the single recipe with `id`; the detail screen re-reads on appear to avoid stale in-memory copies.
    func fetchRecipe(withId id: UUID) -> RecipeModel? {
        guard ensureStoreIsReady() else { return nil }

        let context = container.viewContext
        let request = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        request.predicate = Self.recipeIdPredicate(id)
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
        request.predicate = NSPredicate(format: "\(RecipeKey.isSampleRecipe) != YES")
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
        
        let ingredients: [Ingredient]
        do {
            ingredients = try JSONDecoder().decode([Ingredient].self, from: ingredientsData)
        } catch {
            persistenceLogger.error("❌ Failed to decode ingredients for '\(name)': \(error.localizedDescription)")
            return nil
        }
        
        let category = object.value(forKey: RecipeKey.category) as? String ?? "Uncategorized"
        let difficulty = object.value(forKey: RecipeKey.difficulty) as? String ?? "Unknown"
        let prepTime = object.value(forKey: RecipeKey.prepTime) as? String ?? "Unknown"
        let cookingTime = object.value(forKey: RecipeKey.cookingTime) as? String ?? "Unknown"
        let baseServings = object.value(forKey: RecipeKey.baseServings) as? Int ?? 1
        // 0 is the model's default for a row that never had servings chosen, not a recipe for nobody.
        let savedServings = object.value(forKey: RecipeKey.currentServings) as? Int ?? 0
        let currentServings = savedServings > 0 ? savedServings : baseServings
        let prePrepInstructions = object.value(forKey: RecipeKey.prePrepInstructions) as? [String] ?? []
        let instructions = object.value(forKey: RecipeKey.instructions) as? [String] ?? []
        let notes = object.value(forKey: RecipeKey.notes) as? String ?? ""
        let imageName = object.value(forKey: RecipeKey.imageName) as? String
        let isFavorite = object.value(forKey: RecipeKey.isFavorite) as? Bool ?? false
        let isSampleRecipe = object.value(forKey: RecipeKey.isSampleRecipe) as? Bool ?? false
        let tags = (object.value(forKey: RecipeKey.tags) as? [String]) ?? []
        // Unreadable dietary data still loads the recipe (no flags) — a lost recipe is worse than lost tags.
        let dietaryInfo: DietaryInfo = {
            guard let data = object.value(forKey: RecipeKey.dietaryInfo) as? Data else { return DietaryInfo() }
            do {
                return try JSONDecoder().decode(DietaryInfo.self, from: data)
            } catch {
                persistenceLogger.error("❌ Failed to decode dietary info for '\(name)': \(error.localizedDescription)")
                return DietaryInfo()
            }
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
