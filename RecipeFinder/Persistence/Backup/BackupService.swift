import Foundation

/// Recipe-store surface `BackupService` needs; a protocol so tests can use an in-memory fake instead of the disk-backed Core Data singleton.
@MainActor
protocol RecipeBackupStore {
    func wholeLibrary() throws -> [RecipeModel]
    func mergeRecipes(_ incoming: [RecipeModel], unreadableAmounts: Set<UUID>) throws
}

extension PersistenceController: RecipeBackupStore {}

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
        BackupArchive(
            recipes: try recipeStore.wholeLibrary(),
            shoppingList: shopping.items,
            kitchenItems: kitchen.items,
            kitchenInventory: kitchen.inventoryItems,
            mealPlans: mealPlans.mealPlans,
            badges: badges.unlockedBadges,
            collections: collections.collections,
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
    func exportData() throws -> Data {
        try BackupCodec.encode(try makeArchive())
    }

    /// Decodes backup-file bytes (enforcing the schema-version guard) and restores them.
    func importData(_ data: Data) throws {
        let archive = try BackupCodec.decode(data)
        try restore(archive, unreadableAmounts: try BackupCodec.unreadableAmounts(in: data))
    }
}
