import Foundation

/// Recipe-store surface `BackupService` needs; a protocol so tests can use an in-memory fake instead of the disk-backed Core Data singleton.
@MainActor
protocol RecipeBackupStore {
    func wholeLibrary() throws -> WholeLibrary
    func mergeRecipes(_ incoming: [RecipeModel], unreadableAmounts: Set<UUID>) throws
}

extension PersistenceController: RecipeBackupStore {}

/// The recipes read from the store, and how many more it holds that can't be read.
struct WholeLibrary {
    var recipes: [RecipeModel]
    var unreadableCount: Int
}

/// A backup file's bytes, and what couldn't be read to go in it.
struct BackupExport {
    let data: Data
    let recipesLeftOut: Int
    /// Collections whose recipe list couldn't be read. In the file they would be empty, and a restore of that would
    /// stop an older backup bringing the list back.
    let collectionsLeftOut: Int

    var isComplete: Bool { recipesLeftOut + collectionsLeftOut == 0 }

    /// What the cook reads once the file is saved.
    var savedMessage: String {
        let recipes = recipesLeftOut == 1 ? "1 recipe" : "\(recipesLeftOut) recipes"
        let groups = collectionsLeftOut == 1 ? "1 collection" : "\(collectionsLeftOut) collections"
        return switch (recipesLeftOut, collectionsLeftOut) {
        case (0, 0): "Backup saved."
        case (1, 0): Self.message(missing: recipes, "isn't", bringsBack: "that recipe")
        case (_, 0): Self.message(missing: recipes, "aren't", bringsBack: "those recipes")
        case (0, 1): Self.message(missing: groups, "isn't", bringsBack: "that collection")
        case (0, _): Self.message(missing: groups, "aren't", bringsBack: "those collections")
        default: Self.message(missing: "\(recipes) and \(groups)", "aren't", bringsBack: "them")
        }
    }

    private static func message(missing: String, _ verb: String, bringsBack: String) -> String {
        "Backup saved, but \(missing) couldn't be read and \(verb) in it. "
            + "Keep any older backup: importing it can bring \(bringsBack) back."
    }
}

/// Assembles a `BackupArchive` from every store and restores one via each store's `merge(_:)` seam; restore is non-destructive (unions by identity, never overwrites/deletes).
@MainActor
struct BackupService {
    private let recipeStore: RecipeBackupStore
    private let shopping: ShoppingListManager
    private let kitchen: KitchenInventoryManager
    private let mealPlans: MealPlanningManager
    private let badges: BadgeManager
    private let collections: CollectionManager
    private let streak: CookingStreakManager

    init(
        recipeStore: RecipeBackupStore = PersistenceController.shared,
        shopping: ShoppingListManager = .shared,
        kitchen: KitchenInventoryManager = .shared,
        mealPlans: MealPlanningManager = .shared,
        badges: BadgeManager = .shared,
        collections: CollectionManager = .shared,
        streak: CookingStreakManager = .shared
    ) {
        self.recipeStore = recipeStore
        self.shopping = shopping
        self.kitchen = kitchen
        self.mealPlans = mealPlans
        self.badges = badges
        self.collections = collections
        self.streak = streak
    }

    /// A complete snapshot of the library; throws when its recipes can't be read.
    func makeArchive() throws -> BackupArchive {
        archive(of: try recipeStore.wholeLibrary().recipes)
    }

    private func archive(of recipes: [RecipeModel]) -> BackupArchive {
        BackupArchive(
            recipes: recipes,
            shoppingList: shopping.items,
            kitchenItems: kitchen.items,
            kitchenInventory: kitchen.inventoryItems,
            mealPlans: mealPlans.mealPlans,
            badges: badges.unlockedBadges,
            collections: collections.readable.collections,
            cookDates: streak.recordedCookDates
        )
    }

    /// Merge an archive into the current library, non-destructively. Recipes go first: when the library can't be read
    /// they throw, and nothing else has changed.
    func restore(_ archive: BackupArchive, unreadableAmounts: Set<UUID> = []) throws {
        try recipeStore.mergeRecipes(archive.recipes, unreadableAmounts: unreadableAmounts)
        shopping.merge(archive.shoppingList)
        kitchen.merge(items: archive.kitchenItems, inventory: archive.kitchenInventory)
        mealPlans.merge(archive.mealPlans)
        badges.merge(archive.badges)
        collections.merge(archive.collections)
        streak.merge(cookDates: archive.cookDates)
    }

    // MARK: - File-facing convenience

    /// Encodes the current library to backup-file bytes.
    func exportData() throws -> BackupExport {
        let library = try recipeStore.wholeLibrary()
        return BackupExport(
            data: try BackupCodec.encode(archive(of: library.recipes)), recipesLeftOut: library.unreadableCount,
            collectionsLeftOut: collections.readable.unreadableCount)
    }

    /// Decodes backup-file bytes (enforcing the schema-version guard) and restores them.
    func importData(_ data: Data) throws {
        let archive = try BackupCodec.decode(data)
        try restore(archive, unreadableAmounts: try BackupCodec.unreadableAmounts(in: data))
    }
}
