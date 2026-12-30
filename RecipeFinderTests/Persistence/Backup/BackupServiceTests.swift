import Testing
import CoreData
import Foundation
@testable import RecipeFinder

/// End-to-end `BackupService`: `makeArchive()` gathers every store, `restore()` merges back non-destructively (recipe store faked in-memory, others real managers on isolated storage).
@MainActor
@Suite struct BackupServiceTests {

    /// In-memory stand-in for the Core Data recipe store.
    final class InMemoryRecipeStore: RecipeBackupStore {
        var recipes: [RecipeModel]
        init(_ recipes: [RecipeModel] = []) { self.recipes = recipes }
        func wholeLibrary() -> WholeLibrary { WholeLibrary(recipes: recipes, unreadableCount: 0) }
        private(set) var unreadableAmounts: Set<UUID> = []
        func mergeRecipes(_ incoming: [RecipeModel], unreadableAmounts: Set<UUID>) {
            self.unreadableAmounts = unreadableAmounts
            recipes = BackupMerge.mergedRecipes(existing: recipes, incoming: incoming)
        }
    }

    struct Harness {
        let service: BackupService
        let recipeStore: InMemoryRecipeStore
        let shopping: ShoppingListManager
        let kitchen: KitchenInventoryManager
        let mealPlans: MealPlanningManager
        let badges: BadgeManager
        let collections: CollectionManager
        let streak: CookingStreakManager
    }

    private static func makeHarness(
        recipes: [RecipeModel] = [], collectionStore: InMemoryCollectionStore = InMemoryCollectionStore()
    ) -> Harness {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let storage = LocalStore(userDefaults: defaults)

        let recipeStore = InMemoryRecipeStore(recipes)
        let shopping = ShoppingListManager(storage: storage, shoppingListStore: InMemoryShoppingListStore())
        let kitchen = TestManagers.kitchen(storage: storage)
        let mealPlans = TestManagers.mealPlanning(storage: storage, mealPlanStore: InMemoryMealPlanStore())
        let badges = BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore())
        let collections = CollectionManager(storage: storage, collectionStore: collectionStore)
        let streak = CookingStreakManager(
            storage: storage, cookDateStore: InMemoryCookDateStore(),
            reminders: CookingStreakManagerTests.FakeStreakReminderScheduler()
        )

        let service = BackupService(
            recipeStore: recipeStore, shopping: shopping,
            kitchen: kitchen, mealPlans: mealPlans, badges: badges,
            collections: collections, streak: streak, storage: storage
        )
        return Harness(service: service, recipeStore: recipeStore,
                       shopping: shopping, kitchen: kitchen, mealPlans: mealPlans,
                       badges: badges, collections: collections, streak: streak)
    }

    private static func recipe(_ name: String) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "5 min", cookingTime: "10 min", instructions: ["step"])
    }

    private static func badge(_ id: String) -> Badge {
        Badge(id: id, title: id, description: "", icon: "", color: "green",
              dateEarned: Date(), isUnlocked: true, howToEarn: "")
    }

    /// Populates a harness's stores with one item of each kind.
    private static func seed(_ h: Harness) {
        h.recipeStore.recipes = [recipe("Soup")]
        h.shopping.addItem(name: "Milk")
        h.kitchen.addItem(name: "Flour")
        h.kitchen.addInventoryItem(KitchenInventoryModel(name: "Rice", category: .grains, quantity: 1, unit: "kg"))
        h.mealPlans.addMealPlan(MealPlanModel(recipeId: UUID(), recipeName: "Soup", date: Date(), mealTime: .dinner))
        h.badges.merge(["explorer": badge("explorer")])
        h.collections.createCollection(name: "Weeknight Dinners", color: .teal)
    }

    // MARK: - makeArchive

    @Test func makeArchive_gathersEveryStore() throws {
        let h = Self.makeHarness()
        Self.seed(h)

        let archive = try h.service.makeArchive()

        #expect(archive.recipes.contains { $0.name == "Soup" })
        #expect(archive.shoppingList.contains { $0.name == "Milk" })
        #expect(archive.kitchenItems.contains { $0.name == "Flour" })
        #expect(archive.kitchenInventory.contains { $0.name == "Rice" })
        #expect(archive.mealPlans.contains { $0.recipeName == "Soup" })
        #expect(archive.badges["explorer"] != nil)
        #expect(archive.collections.contains { $0.name == "Weeknight Dinners" })
        #expect(archive.schemaVersion == BackupArchive.currentSchemaVersion)
    }

    // MARK: - restore round-trip

    @Test func restore_intoEmptyLibrary_bringsEverythingBack() throws {
        let source = Self.makeHarness()
        Self.seed(source)
        let archive = try source.service.makeArchive()

        let dest = Self.makeHarness()
        try dest.service.restore(archive)

        #expect(dest.recipeStore.recipes.contains { $0.name == "Soup" })
        #expect(dest.shopping.items.contains { $0.name == "Milk" })
        #expect(dest.kitchen.items.contains { $0.name == "Flour" })
        #expect(dest.kitchen.inventoryItems.contains { $0.name == "Rice" })
        #expect(dest.mealPlans.mealPlans.contains { $0.recipeName == "Soup" })
        #expect(dest.badges.unlockedBadges["explorer"] != nil)
        #expect(dest.collections.collections.contains { $0.name == "Weeknight Dinners" })
    }

    @Test func restore_collections_nonDestructive_keepsExistingAndAddsNew() throws {
        let source = Self.makeHarness()
        source.collections.createCollection(name: "From Backup")
        let archive = try source.service.makeArchive()

        let dest = Self.makeHarness()
        dest.collections.createCollection(name: "Local Collection")
        try dest.service.restore(archive)

        #expect(dest.collections.collections.contains { $0.name == "Local Collection" })
        #expect(dest.collections.collections.contains { $0.name == "From Backup" })
    }

    @Test func restore_collections_preservesRecipeMembership() throws {
        let recipeID = UUID()
        let source = Self.makeHarness()
        source.collections.createCollection(name: "Pasta Night")
        source.collections.add(recipeID: recipeID, to: source.collections.collections[0])
        let archive = try source.service.makeArchive()

        let dest = Self.makeHarness()
        try dest.service.restore(archive)

        let restored = dest.collections.collections.first { $0.name == "Pasta Night" }
        #expect(restored != nil)
        #expect(restored?.contains(recipeID) == true)
    }

    @Test func restore_isNonDestructive_keepsExistingWork() throws {
        let source = Self.makeHarness()
        source.shopping.addItem(name: "From Backup")
        let archive = try source.service.makeArchive()

        let dest = Self.makeHarness()
        dest.shopping.addItem(name: "Local Work")
        try dest.service.restore(archive)

        #expect(dest.shopping.items.contains { $0.name == "Local Work" })
        #expect(dest.shopping.items.contains { $0.name == "From Backup" })
    }

    // MARK: - Data round-trip

    @Test func exportImport_dataRoundTrip() throws {
        let source = Self.makeHarness()
        Self.seed(source)
        let data = try source.service.exportData().data

        let dest = Self.makeHarness()
        try dest.service.importData(data)

        #expect(dest.recipeStore.recipes.contains { $0.name == "Soup" })
        #expect(dest.shopping.items.contains { $0.name == "Milk" })
        #expect(dest.mealPlans.mealPlans.contains { $0.recipeName == "Soup" })
        #expect(dest.collections.collections.contains { $0.name == "Weeknight Dinners" })
    }

    @Test func importData_tellsTheRecipeStoreWhichAmountsAreUnreadable() throws {
        let flour = Ingredient(baseQuantity: 300, unit: "g", name: "flour")
        let salt = Ingredient(baseQuantity: 0, unit: "", name: "salt")
        let bread = TestFixtures.recipe(name: "Bread", ingredients: [flour, salt])
        let good = String(decoding: try BackupCodec.encode(BackupArchive(recipes: [bread])), as: UTF8.self)
        let damaged = good.replacingOccurrences(of: "\"baseQuantity\" : 300", with: "\"baseQuantity\" : \"a few\"")
        try #require(damaged != good)

        let dest = Self.makeHarness()
        try dest.service.importData(Data(damaged.utf8))

        #expect(dest.recipeStore.recipes.map(\.name) == ["Bread"])
        #expect(dest.recipeStore.unreadableAmounts == [flour.id])
    }

    @Test func importData_rejectsGarbage() {
        let dest = Self.makeHarness()
        #expect(throws: BackupError.corruptedData) {
            try dest.service.importData(Data("not a backup".utf8))
        }
    }

    @Test func backup_roundTrip_keepsCookingStreakDates_withoutDuplicates() throws {
        let source = Self.makeHarness()
        let week1 = Date(timeIntervalSince1970: 1_800_000_000)
        let week2 = week1.addingTimeInterval(7 * 86_400)
        source.streak.recordCook(on: week1)
        source.streak.recordCook(on: week2)
        let data = try source.service.exportData().data

        let dest = Self.makeHarness()
        dest.streak.recordCook(on: week2)
        try dest.service.importData(data)

        #expect(dest.streak.recordedCookDates == [week1, week2])
    }

    // MARK: - A library that can't be read

    /// Why reading the library fails.
    enum Unread: CaseIterable {
        case readFails, storeNeverOpened

        @MainActor var persistence: PersistenceController {
            switch self {
            case .readFails: PersistenceController(inMemory: true, readRows: { _, _ in throw CocoaError(.fileReadUnknown) })
            case .storeNeverOpened: PersistenceController(inMemory: true, loadStores: { _, _ in })
            }
        }
    }

    /// It used to write a backup with 0 recipes and say "Backup saved".
    @Test(arguments: Unread.allCases)
    func export_ofAnUnreadLibrary_makesNoBackup(unread: Unread) throws {
        let library = try BackupGoldenContractTests.Library(persistence: unread.persistence)

        #expect(throws: BackupError.unreadLibrary) { try library.service.exportData() }
    }

    /// It used to take every recipe in the file for a new one and write the older copy over the cook's.
    @Test func restore_ontoAnUnreadLibrary_changesNothing() throws {
        let persistence = Unread.readFails.persistence
        let mine = TestFixtures.recipe(name: "Soup", notes: "Less salt", rating: 5)
        #expect(persistence.saveRecipeModel(mine))
        let older = TestFixtures.recipe(id: mine.id, name: "Soup", rating: 2)
        let backup = try BackupCodec.encode(BackupArchive(
            recipes: [older, Self.recipe("Stew")], shoppingList: [ShoppingListModel(name: "Milk")]
        ))
        let library = try BackupGoldenContractTests.Library(persistence: persistence)

        #expect(throws: BackupError.unreadLibrary) { try library.service.importData(backup) }

        let stored = try #require(persistence.fetchRecipe(withId: mine.id))
        #expect(stored.rating == 5)
        #expect(stored.notes == "Less salt")
        #expect(persistence.fetchRecipeCount() == 1)
        #expect(library.shopping.items.isEmpty)
    }

    @Test func restore_ontoAStoreThatNeverOpened_changesNothing() throws {
        let backup = try BackupCodec.encode(BackupArchive(
            recipes: [Self.recipe("Stew")], shoppingList: [ShoppingListModel(name: "Milk")]
        ))
        let library = try BackupGoldenContractTests.Library(persistence: Unread.storeNeverOpened.persistence)

        #expect(throws: BackupError.unreadLibrary) { try library.service.importData(backup) }

        #expect(library.shopping.items.isEmpty)
    }

    // MARK: - A restore that can't save

    /// Lets `remaining` saves through, then fails like a full disk.
    @MainActor final class LimitedSaves {
        var remaining = Int.max

        func save(_ context: NSManagedObjectContext) throws {
            guard remaining > 0 else { throw CocoaError(.fileWriteOutOfSpace) }
            remaining -= 1
            try context.save()
        }
    }

    /// A library holding an unrated Soup, and a backup with the same Soup rated 4, two more recipes and a grocery.
    private static func soupLibrary(saves: LimitedSaves) throws -> (persistence: PersistenceController, soup: UUID, backup: Data) {
        let persistence = PersistenceController(inMemory: true, saveChanges: saves.save)
        let soup = Self.recipe("Soup")
        #expect(persistence.saveRecipeModel(soup))
        let backup = try BackupCodec.encode(BackupArchive(
            recipes: [TestFixtures.recipe(id: soup.id, name: "Soup", rating: 4), Self.recipe("Stew"), Self.recipe("Pie")],
            shoppingList: [ShoppingListModel(name: "Milk")]
        ))
        return (persistence, soup.id, backup)
    }

    /// It used to say "Backup restored" with the recipes missing.
    @Test func restore_thatCantSave_saysSoAndChangesNothing_thenWorksWithSpaceAgain() throws {
        let saves = LimitedSaves()
        let (persistence, soup, backup) = try Self.soupLibrary(saves: saves)
        let library = try BackupGoldenContractTests.Library(persistence: persistence)
        saves.remaining = 0

        #expect(throws: BackupError.unsavedRecipes) { try library.service.importData(backup) }

        #expect(persistence.fetchRecipes().map(\.name) == ["Soup"])
        #expect(persistence.fetchRecipe(withId: soup)?.rating == 0)
        #expect(library.shopping.items.isEmpty)
        // Nothing half-restored is left to ride along with the next save.
        #expect(persistence.container.viewContext.hasChanges == false)

        saves.remaining = .max
        try library.service.importData(backup)

        #expect(persistence.fetchRecipes().map(\.name) == ["Pie", "Soup", "Stew"])
        #expect(persistence.fetchRecipe(withId: soup)?.rating == 4)
        #expect(library.shopping.items.map(\.name) == ["Milk"])
    }

    /// One save, so a disk that fills up part-way can't leave part of the backup behind. Asks the recipe store alone:
    /// a grocery save would carry recipes left pending along with it.
    @Test func restore_savesEveryRecipeTogether() throws {
        let saves = LimitedSaves()
        let (persistence, soup, backup) = try Self.soupLibrary(saves: saves)
        saves.remaining = 1

        try persistence.mergeRecipes(try BackupCodec.decode(backup).recipes)

        #expect(persistence.container.viewContext.hasChanges == false)
        #expect(persistence.fetchRecipes().map(\.name) == ["Pie", "Soup", "Stew"])
        #expect(persistence.fetchRecipe(withId: soup)?.rating == 4)
    }

    /// A recipe that couldn't be saved earlier used to pass for stored, so the restore left it out.
    @Test func restore_writesARecipeWhoseOwnSaveFailedEarlier() throws {
        let saves = LimitedSaves()
        let persistence = PersistenceController(inMemory: true, saveChanges: saves.save)
        let soup = Self.recipe("Soup")
        saves.remaining = 0
        #expect(persistence.saveRecipeModel(soup) == false)
        saves.remaining = .max

        try persistence.mergeRecipes([soup])

        #expect(persistence.container.viewContext.hasChanges == false)
        #expect(persistence.fetchRecipes().map(\.name) == ["Soup"])
    }

    // MARK: - A recipe that can't be read

    /// What makes a stored recipe unreadable.
    enum Damage: CaseIterable {
        case ingredientsDamaged, ingredientsMissing, nameMissing

        func apply(to row: NSManagedObject) {
            switch self {
            case .ingredientsDamaged: row.setValue(Data("damaged".utf8), forKey: "ingredients")
            case .ingredientsMissing: row.setValue(nil, forKey: "ingredients")
            case .nameMissing: row.setValue(nil, forKey: "name")
            }
        }
    }

    /// Changes the stored rows of `id`, as damage on disk would.
    private static func alterRows(
        of id: UUID, in persistence: PersistenceController, _ change: (NSManagedObject) -> Void
    ) throws {
        let context = persistence.container.viewContext
        let request = NSFetchRequest<NSManagedObject>(entityName: "Recipe")
        request.predicate = PersistenceController.recipeIdPredicate(id)
        let rows = try context.fetch(request)
        try #require(!rows.isEmpty)
        rows.forEach(change)
        try context.save()
    }

    private static let leek = Ingredient(baseQuantity: 3, unit: "", name: "leek")
    private static let onion = Ingredient(baseQuantity: 1, unit: "", name: "onion")

    /// The cook's own Soup.
    private static func cooksSoup() -> RecipeModel {
        TestFixtures.recipe(
            name: "Soup", baseServings: 4, currentServings: 8, ingredients: [leek], instructions: ["My step"],
            notes: "Less salt", tags: ["Mine"], cookCount: 3, lastCookedAt: Date(timeIntervalSince1970: 2_000),
            rating: 5, photoNames: ["soup.jpg"])
    }

    /// The same Soup as an older backup holds it.
    private static func olderSoup(_ id: UUID) -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: "Old Soup", category: "Starter", difficulty: "Expert", prepTime: "1 hour", cookingTime: "2 hours",
            baseServings: 2, currentServings: 6, ingredients: [onion], prePrepInstructions: ["Old prep"], instructions: ["Old step"],
            notes: "Old note", isFavorite: true, tags: ["Old"], dietaryInfo: DietaryInfo(isVegan: true), cookCount: 5,
            lastCookedAt: Date(timeIntervalSince1970: 1_000), rating: 2, cuisine: "French", sourceText: "Old page")
    }

    /// It used to say "Backup saved." with the recipe missing.
    @Test(arguments: Damage.allCases)
    func export_countsARecipeItCantRead(damage: Damage) throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        #expect(persistence.saveRecipeModel(Self.recipe("Stew")))
        try Self.alterRows(of: soup.id, in: persistence, damage.apply)

        let export = try BackupGoldenContractTests.Library(persistence: persistence).service.exportData()

        #expect(try BackupCodec.decode(export.data).recipes.map(\.name) == ["Stew"])
        #expect(export.recipesLeftOut == 1)
    }

    /// With iCloud sync on, a recipe can have a second row for a while: a readable one means nothing is left out.
    @Test(arguments: [true, false])
    func export_countsARecipeWithTwoRowsOnce(hasAReadableRow: Bool) throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.ingredientsDamaged.apply)
        #expect(persistence.saveRecipe(parameters: .init(from: soup)))
        if !hasAReadableRow { try Self.alterRows(of: soup.id, in: persistence, Damage.ingredientsDamaged.apply) }

        #expect(try persistence.wholeLibrary().unreadableCount == (hasAReadableRow ? 0 : 1))
    }

    @Test(arguments: [
        (0, "Backup saved."),
        (1, "Backup saved, but 1 recipe couldn't be read and isn't in it. Keep any older backup: importing it can bring that recipe back."),
        (3, "Backup saved, but 3 recipes couldn't be read and aren't in it. Keep any older backup: importing it can bring those recipes back.")
    ])
    func savedMessage_saysHowManyWereLeftOut(leftOut: Int, message: String) {
        let export = BackupExport(data: Data(), recipesLeftOut: leftOut, collectionsLeftOut: 0)
        #expect(export.savedMessage == message)
        #expect(export.isComplete == (leftOut == 0))
    }

    @Test(arguments: [
        (0, 1, "Backup saved, but 1 collection couldn't be read and isn't in it. Keep any older backup: importing it can bring that collection back."),
        (0, 3, "Backup saved, but 3 collections couldn't be read and aren't in it. Keep any older backup: importing it can bring those collections back."),
        (2, 1, "Backup saved, but 2 recipes and 1 collection couldn't be read and aren't in it. Keep any older backup: importing it can bring them back.")
    ])
    func savedMessage_countsCollectionsLeftOut(recipes: Int, collections: Int, message: String) {
        let export = BackupExport(data: Data(), recipesLeftOut: recipes, collectionsLeftOut: collections)
        #expect(export.savedMessage == message)
        #expect(!export.isComplete)
    }

    /// Exported empty, it would be restored as empty, and an older backup could no longer bring its recipes back.
    @Test func export_leavesOutACollectionWhoseRecipeListItCantRead() throws {
        let soups = RecipeCollection(name: "Soups")
        let store = InMemoryCollectionStore([soups, RecipeCollection(name: "Baking")])
        store.unreadableListIDs = [soups.id]

        let export = try Self.makeHarness(collectionStore: store).service.exportData()

        #expect(try BackupCodec.decode(export.data).collections.map(\.name) == ["Baking"])
        #expect(export.collectionsLeftOut == 1)
        #expect(export.recipesLeftOut == 0)
    }

    /// It used to write the backup's older notes, rating, tags and steps over the cook's. The amounts are the
    /// backup's, so the servings they are for come with them.
    @Test(arguments: [Damage.ingredientsDamaged, .ingredientsMissing])
    func restore_ontoDamagedIngredients_takesOnlyThoseFromTheBackup(damage: Damage) throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, damage.apply)

        try persistence.mergeRecipes([Self.olderSoup(soup.id)])

        #expect(persistence.fetchRecipeCount() == 1)
        let stored = try #require(persistence.fetchRecipe(withId: soup.id))
        #expect(stored.ingredients.map(\.name) == ["Onion"])
        #expect(stored.baseServings == 2)
        #expect(stored.currentServings == 6)
        #expect(stored.name == "Soup")
        #expect(stored.instructions == ["My step"])
        #expect(stored.notes == "Less salt")
        #expect(stored.photoNames == ["soup.jpg"])
        // User state merges as it does for any stored recipe.
        #expect(stored.rating == 5)
        #expect(stored.tags == ["Mine", "Old"])
        #expect(stored.isFavorite)
        #expect(stored.cookCount == 5)
        #expect(stored.lastCookedAt == Date(timeIntervalSince1970: 2_000))
    }

    @Test func restore_ontoAMissingName_takesOnlyTheNameFromTheBackup() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.nameMissing.apply)

        try persistence.mergeRecipes([Self.olderSoup(soup.id)])

        let stored = try #require(persistence.fetchRecipe(withId: soup.id))
        #expect(stored.name == "Old Soup")
        #expect(stored.ingredients.map(\.name) == ["Leek"])
        #expect(stored.baseServings == 4)
        #expect(stored.currentServings == 8)
        #expect(stored.instructions == ["My step"])
        #expect(stored.notes == "Less salt")
    }

    @Test func restore_ontoADamagedRow_fillsWhatElseIsMissingFromTheBackup() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence) { row in
            Damage.ingredientsDamaged.apply(to: row)
            for key in ["category", "difficulty", "prepTime", "cookingTime", "prePrepInstructions", "instructions", "notes", "dietaryInfo"] {
                row.setValue(nil, forKey: key)
            }
        }

        try persistence.mergeRecipes([Self.olderSoup(soup.id)])

        let stored = try #require(persistence.fetchRecipe(withId: soup.id))
        #expect(stored.category == "Starter")
        #expect(stored.difficulty == "Expert")
        #expect(stored.prepTime == "1 hour")
        #expect(stored.cookingTime == "2 hours")
        #expect(stored.prePrepInstructions == ["Old prep"])
        #expect(stored.dietaryInfo.isVegan)
        #expect(stored.instructions == ["Old step"])
        #expect(stored.notes == "Old note")
        #expect(stored.cuisine == "French")
        #expect(stored.sourceText == "Old page")
        #expect(stored.rating == 5)
    }

    /// The backup adds nothing to the recipe's state, and the repair is still written.
    @Test func restore_ontoADamagedRow_doesNotDoubleIt() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.ingredientsDamaged.apply)

        try persistence.mergeRecipes([soup])

        #expect(persistence.fetchRecipeCount() == 1)
        #expect(persistence.fetchRecipes().map(\.id) == [soup.id])
    }

    /// With iCloud sync on, two rows of one recipe can both be damaged: what either still holds is kept.
    @Test func restore_ontoTwoDamagedRows_keepsWhatEitherHolds() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        let bare = TestFixtures.recipe(id: soup.id, name: "Soup", instructions: ["My step"], notes: "Less salt")
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.nameMissing.apply)
        #expect(persistence.saveRecipe(parameters: .init(from: bare)))
        try Self.alterRows(of: soup.id, in: persistence) { row in
            if row.value(forKey: "name") != nil { Damage.ingredientsDamaged.apply(to: row) }
        }

        try persistence.mergeRecipes([Self.olderSoup(soup.id)])

        let stored = persistence.fetchRecipes()
        #expect(stored.count == 2)
        for recipe in stored {
            #expect(recipe.name == "Soup")
            #expect(recipe.ingredients.map(\.name) == ["Leek"])
            #expect(recipe.notes == "Less salt")
            #expect(recipe.rating == 5)
            #expect(recipe.cookCount == 5)
            #expect(recipe.photoNames == ["soup.jpg"])
        }
    }

    /// Today's steps beside an older version's ingredients would pass for the cook's edit and never be refreshed.
    @Test func restore_ontoADamagedBuiltIn_neverMixesTwoVersions() throws {
        let persistence = PersistenceController(inMemory: true)
        var shipped = try #require(BundledRecipeCatalog.load().first)
        shipped.isSampleRecipe = true
        #expect(persistence.saveRecipeModel(shipped))
        try Self.alterRows(of: shipped.id, in: persistence, Damage.ingredientsDamaged.apply)
        let older = TestFixtures.recipe(
            id: shipped.id, name: shipped.name, ingredients: [Self.onion], instructions: ["Old step"], isSampleRecipe: true)

        try persistence.mergeRecipes([older])

        let stored = try #require(persistence.fetchRecipe(withId: shipped.id))
        #expect(stored.instructions == ["Old step"])
        #expect(stored.ingredients.map(\.name) == ["Onion"])
    }

    /// The backup may hold the amounts the cook changed, so today's don't stand in for them.
    @Test func restore_ontoADamagedBuiltInTheCookEdited_takesTheBackupsIngredients() throws {
        let persistence = PersistenceController(inMemory: true)
        let shipped = try #require(BundledRecipeCatalog.load().first)
        let edited = TestFixtures.recipe(
            id: shipped.id, name: shipped.name, instructions: shipped.instructions, notes: "Less salt", isSampleRecipe: true)
        #expect(persistence.saveRecipeModel(edited))
        try Self.alterRows(of: shipped.id, in: persistence, Damage.ingredientsDamaged.apply)
        let older = TestFixtures.recipe(
            id: shipped.id, name: shipped.name, ingredients: [Self.onion], instructions: ["Old step"], isSampleRecipe: true)

        try persistence.mergeRecipes([older])

        let stored = try #require(persistence.fetchRecipe(withId: shipped.id))
        #expect(stored.ingredients.map(\.name) == ["Onion"])
        #expect(stored.notes == "Less salt")
    }

    /// A recipe of the same name must not stop the cook's own one being repaired.
    @Test func restore_repairsADamagedRowBesideARecipeOfTheSameName() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.ingredientsDamaged.apply)
        #expect(persistence.saveRecipeModel(Self.recipe("Old Soup")))

        try persistence.mergeRecipes([Self.olderSoup(soup.id)])

        #expect(persistence.fetchRecipes().map(\.name) == ["Old Soup", "Soup"])
    }

    @Test func restore_leavesADamagedRowTheBackupDoesNotHold() throws {
        let persistence = PersistenceController(inMemory: true)
        let soup = Self.cooksSoup()
        #expect(persistence.saveRecipeModel(soup))
        try Self.alterRows(of: soup.id, in: persistence, Damage.ingredientsDamaged.apply)

        try persistence.mergeRecipes([Self.recipe("Stew")])

        #expect(persistence.fetchRecipes().map(\.name) == ["Stew"])
        #expect(persistence.fetchRecipeCount() == 2)
        try Self.alterRows(of: soup.id, in: persistence) { row in
            #expect(row.value(forKey: "notes") as? String == "Less salt")
            #expect(row.value(forKey: "ingredients") as? Data == Data("damaged".utf8))
        }
    }

    @Test func export_ofAnEmptyLibrary_stillMakesABackup() throws {
        let library = try BackupGoldenContractTests.Library(persistence: PersistenceController(inMemory: true))

        let archive = try BackupCodec.decode(try library.service.exportData().data)

        #expect(archive.recipes.isEmpty)
    }
}
