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

    /// Every recipe that can be read, and how many can't. Throws `BackupError.unreadLibrary` when the read itself fails:
    /// a backup of none, or a restore that takes the cook's recipes for missing, would lose them.
    func wholeLibrary() throws -> WholeLibrary {
        let rows = try libraryRows()
        return WholeLibrary(
            recipes: rows.recipes, unreadableCount: rows.damaged.count,
            unreadableIDs: Set(rows.damaged.compactMap { $0.value(forKey: RecipeKey.id) as? UUID }))
    }

    /// The store's rows by recipe id, the recipes read from them, and the recipes no row of which can be read. One
    /// without an id counts as a recipe of its own.
    struct LibraryRows {
        var byID: [UUID: [NSManagedObject]] = [:]
        var recipes: [RecipeModel] = []
        var damaged: [NSManagedObject] = []
    }

    func libraryRows() throws -> LibraryRows {
        guard ensureStoreIsReady() else { throw BackupError.unreadLibrary }

        let fetchRequest = NSFetchRequest<NSManagedObject>(entityName: Entity.recipe)
        fetchRequest.sortDescriptors = [
            NSSortDescriptor(
                key: RecipeKey.name,
                ascending: true,
                selector: #selector(NSString.localizedCaseInsensitiveCompare(_:))
            )
        ]

        let rows: [NSManagedObject]
        do {
            rows = try readRows(container.viewContext, fetchRequest)
        } catch {
            persistenceLogger.error("❌ Failed to fetch recipes: \(error.localizedDescription)")
            throw BackupError.unreadLibrary
        }
        persistenceLogger.debug("✅ Fetched \(rows.count) recipes from database")

        var library = LibraryRows()
        var unreadable: [NSManagedObject] = []
        for row in rows {
            if let id = row.value(forKey: RecipeKey.id) as? UUID { library.byID[id, default: []].append(row) }
            if let recipe = Self.mapToRecipeModel(row) {
                library.recipes.append(recipe)
            } else {
                unreadable.append(row)
            }
        }
        // With iCloud sync on a recipe can have a second row for a while: it counts once, and not when one can be read.
        var seen = Set(library.recipes.map(\.id))
        library.damaged = unreadable.filter { row in
            guard let id = row.value(forKey: RecipeKey.id) as? UUID else { return true }
            return seen.insert(id).inserted
        }
        return library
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
            let ingredients = readableIngredients(of: object)
        else {
            persistenceLogger.debug("⚠️ Skipping recipe with missing required fields")
            return nil
        }
        return model(of: object, id: id, name: name, ingredients: ingredients)
    }

    /// A row `mapToRecipeModel` can't read, made whole: what it still holds is kept, the rest comes from `backup`, the
    /// same recipe in a backup file. The backup's ingredients bring the servings their amounts are for.
    nonisolated static func repairedModel(of object: NSManagedObject, from backup: RecipeModel) -> RecipeModel {
        let ingredients = readableIngredients(of: object)
        var repaired = model(
            of: object, id: backup.id, name: object.value(forKey: RecipeKey.name) as? String ?? backup.name,
            ingredients: ingredients ?? backup.ingredients,
            servings: ingredients == nil ? backup.baseServings : nil, backup: backup)
        if ingredients == nil { repaired.currentServings = backup.currentServings }
        return repaired
    }

    /// Nil when the row has none or they don't decode.
    nonisolated private static func readableIngredients(of object: NSManagedObject) -> [Ingredient]? {
        guard let data = object.value(forKey: RecipeKey.ingredients) as? Data else { return nil }
        do {
            return try JSONDecoder().decode([Ingredient].self, from: data)
        } catch {
            persistenceLogger.error("❌ Failed to decode a recipe's ingredients: \(error.localizedDescription)")
            return nil
        }
    }

    /// The row's fields as a recipe; one it lacks comes from `backup`, or else its default.
    /// Photos stay the row's own: backups don't carry the files. `servings` replaces the row's when the ingredients
    /// aren't the row's own.
    nonisolated private static func model(
        of object: NSManagedObject, id: UUID, name: String, ingredients: [Ingredient],
        servings: Int? = nil, backup: RecipeModel? = nil
    ) -> RecipeModel {
        let category = object.value(forKey: RecipeKey.category) as? String ?? backup?.category ?? "Uncategorized"
        let difficulty = object.value(forKey: RecipeKey.difficulty) as? String ?? backup?.difficulty ?? "Unknown"
        let prepTime = object.value(forKey: RecipeKey.prepTime) as? String ?? backup?.prepTime ?? "Unknown"
        let cookingTime = object.value(forKey: RecipeKey.cookingTime) as? String ?? backup?.cookingTime ?? "Unknown"
        let baseServings = servings ?? object.value(forKey: RecipeKey.baseServings) as? Int ?? 1
        // 0 is the model's default for a row that never had servings chosen, not a recipe for nobody.
        let savedServings = object.value(forKey: RecipeKey.currentServings) as? Int ?? 0
        let currentServings = savedServings > 0 ? savedServings : baseServings
        let prePrepInstructions = object.value(forKey: RecipeKey.prePrepInstructions) as? [String] ?? backup?.prePrepInstructions ?? []
        let instructions = object.value(forKey: RecipeKey.instructions) as? [String] ?? backup?.instructions ?? []
        let notes = object.value(forKey: RecipeKey.notes) as? String ?? backup?.notes ?? ""
        let imageName = object.value(forKey: RecipeKey.imageName) as? String
        let isFavorite = object.value(forKey: RecipeKey.isFavorite) as? Bool ?? false
        let isSampleRecipe = object.value(forKey: RecipeKey.isSampleRecipe) as? Bool ?? false
        let tags = (object.value(forKey: RecipeKey.tags) as? [String]) ?? []
        // Unreadable dietary data still loads the recipe (no flags) — a lost recipe is worse than lost tags.
        let dietaryInfo: DietaryInfo = {
            guard let data = object.value(forKey: RecipeKey.dietaryInfo) as? Data else {
                return backup?.dietaryInfo ?? DietaryInfo()
            }
            do {
                return try JSONDecoder().decode(DietaryInfo.self, from: data)
            } catch {
                persistenceLogger.error("❌ Failed to decode dietary info for '\(name)': \(error.localizedDescription)")
                return backup?.dietaryInfo ?? DietaryInfo()
            }
        }()
        let cookCount    = object.value(forKey: RecipeKey.cookCount)    as? Int ?? 0
        let lastCookedAt = object.value(forKey: RecipeKey.lastCookedAt) as? Date
        let rating       = object.value(forKey: RecipeKey.rating)       as? Int ?? 0
        let photoNames   = (object.value(forKey: RecipeKey.photoNames)  as? [String]) ?? []
        let sourceText   =  object.value(forKey: RecipeKey.sourceText)  as? String ?? backup?.sourceText
        // Imports before 86c9682 stored a course ("Dinner") as the cuisine, and before owner #40 a diet or occasion
        // ("Vegetarian", "Christmas"): read it as none, so it leaves the cuisine filter and Globetrotter without a write.
        // Imports only (they keep their source text): such a word typed on a recipe made in the editor stays; one typed
        // on an import reads as none too, accepted (the word lists hold no real cuisine).
        let cuisine      = (object.value(forKey: RecipeKey.cuisine)     as? String)
            .flatMap { sourceText != nil && RecipeParser.isNonCuisineOnly($0) ? nil : $0 } ?? backup?.cuisine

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
