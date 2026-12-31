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
    /// The ids of those that can't be read, for the ones that still have one.
    var unreadableIDs: Set<UUID> = []

    /// Every id the store holds, readable or not.
    var ids: Set<UUID> { unreadableIDs.union(recipes.map(\.id)) }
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
    private let legacyCopies: LegacyBackupCopies
    private let storage: LocalStore

    init(
        recipeStore: RecipeBackupStore = PersistenceController.shared,
        shopping: ShoppingListManager = .shared,
        kitchen: KitchenInventoryManager = .shared,
        mealPlans: MealPlanningManager = .shared,
        badges: BadgeManager = .shared,
        collections: CollectionManager = .shared,
        streak: CookingStreakManager = .shared,
        legacyCopies: LegacyBackupCopies = LegacyBackupCopies(),
        storage: LocalStore = .shared
    ) {
        self.recipeStore = recipeStore
        self.shopping = shopping
        self.kitchen = kitchen
        self.mealPlans = mealPlans
        self.badges = badges
        self.collections = collections
        self.streak = streak
        self.legacyCopies = legacyCopies
        self.storage = storage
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
    /// they throw, and nothing else has changed. Built-ins the backup holds under an old random id go to their bundled
    /// recipe (`LegacyBackupCopies`), and the plans and collections of both the backup and this device follow.
    func restore(_ backup: BackupArchive, unreadableAmounts: Set<UUID> = []) throws {
        let movedBefore = RecipeStore.movedRecipeIDs(in: storage)
        let marksOnly = RecipeStore.marksOnlyRecipeIDs(in: storage)
        let moved = legacyCopies.moved(
            in: backup.recipes, library: try recipeStore.wholeLibrary(),
            textMovedBefore: movedBefore.filter { !marksOnly.contains($0.key) },
            unreadableAmounts: unreadableAmounts)
        try recipeStore.mergeRecipes(moved.recipes, unreadableAmounts: unreadableAmounts)
        shopping.merge(backup.shoppingList)
        kitchen.merge(items: backup.kitchenItems, inventory: backup.kitchenInventory)
        mealPlans.merge(backup.mealPlans)
        badges.merge(backup.badges)
        collections.merge(backup.collections)
        streak.merge(cookDates: backup.cookDates)
        guard !moved.ids.isEmpty else { return }
        // Kept as the launch pass keeps its own: a load follows it for lists that can't be read now or arrive later.
        RecipeStore.recordMarksOnlyRecipeIDs(marksOnly.subtracting(moved.ids.keys).union(moved.marksOnlyIDs), in: storage)
        RecipeStore.recordMovedRecipeIDs(movedBefore.merging(moved.ids) { _, new in new }, in: storage)
        _ = mealPlans.followMovedRecipes(moved.ids)
        _ = collections.followMovedRecipes(moved.ids)
        // A built-in without a picture hides otherwise, and the cook's text with it.
        RecipeStore.recordEditedSampleIDs(moved.editedIDs, in: storage)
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
