import Testing
import Foundation
import UIKit
@testable import RecipeFinder

/// `RecipeStore`'s in-memory library semantics (upsert on save, append on add, remove on delete, reload on refresh) against an in-memory persistence controller.
@MainActor
@Suite("RecipeStore")
struct RecipeStoreTests {

    private func makeStore() -> RecipeStore {
        RecipeStore(persistence: PersistenceController(inMemory: true))
    }

    private func makeRecipe(id: UUID = UUID(), name: String = "Test", rating: Int = 0) -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: name, ingredients: [Ingredient(baseQuantity: 1, unit: "cup", name: "rice")],
            instructions: ["Cook it"], rating: rating
        )
    }

    // F11 UI tests launch with `-ui-empty-library` to reach the empty pickers; the store itself is never emptied.
    @Test("an empty-library launch shows no recipes")
    func emptyLibraryArgumentShowsNothing() {
        let library = [makeRecipe(name: "Soup"), makeRecipe(name: "Curry")]
        #expect(RecipeStore.libraryForUITesting(library, arguments: LaunchArgument.list(.uiTesting, .emptyLibrary)).isEmpty)
    }

    @Test("any other launch shows the library as read")
    func otherLaunchesShowTheLibrary() {
        let library = [makeRecipe(name: "Soup"), makeRecipe(name: "Curry")]
        let shown = RecipeStore.libraryForUITesting(library, arguments: LaunchArgument.list(.uiTesting)).map { $0.name }
        #expect(shown == ["Soup", "Curry"])
    }

    // App Store frames: a starter without a picture ("Classic Pancakes") drew an empty card in Discover.
    @Test("a showcase launch shows only recipes with a picture")
    func showcaseLaunchLeavesOutPicturelessRecipes() {
        let bundled = BundledRecipeCatalog.load().filter { ShowcaseSeed.dinnerNames.contains($0.name) }
        let library = SeedRecipeProvider.recipes + bundled
        let shown = RecipeStore.libraryForUITesting(library, arguments: LaunchArgument.list(.uiTesting, .seedShowcase))
        #expect(shown.map(\.id) == bundled.map(\.id))
        #expect(shown.count == ShowcaseSeed.dinnerNames.count)
    }

    // UI shard 4 of 51962834041: the soup was the only meal planned, `-seed-still-got` put its one food At home, and
    // Groceries had no plan card left to show.
    @Test("the seeded soup planned alone still leaves food to buy beside the one asked about")
    func seededSoupKeepsThePlanCard() throws {
        let soup = RecipeStore.uiTestSoup(id: UUID())
        let now = Date(timeIntervalSinceReferenceDate: 820_000_000)
        let dinner = MealPlanModel(recipeId: soup.id, recipeName: soup.name, date: now, mealTime: .dinner)
        let summary = WeekShoppingSummary(meals: [dinner], recipes: [soup])
        let need = try #require(RecipeStore.stillGotNeed(in: summary, inventoryNames: []))
        let old = KitchenItem(name: need.name, category: CategoryClassifier.normalizedCategory(nil, for: need.name),
                              dateAdded: now.addingTimeInterval(-21 * 86_400))

        let check = StillGotCheck(summary: summary, kitchenItems: [old], now: now)
        #expect(check.first?.item.name == need.name)
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [old.name])
        #expect(!plan.candidates.isEmpty)
    }

    @Test("add persists and appends the recipe")
    func addAppends() {
        let store = makeStore()
        let recipe = makeRecipe()

        #expect(store.add(recipe) == true)
        #expect(store.recipes.count == 1)
        #expect(store.recipes.first?.id == recipe.id)
    }

    @Test("save upserts in place — no duplicate for the same id")
    func saveUpserts() {
        let store = makeStore()
        let recipe = makeRecipe(rating: 0)
        _ = store.add(recipe)

        var edited = recipe
        edited.rating = 5
        #expect(store.save(edited) == true)
        #expect(store.recipes.count == 1)
        #expect(store.recipes.first?.rating == 5)
    }

    @Test("save keeps the tags in memory as the store holds them: tidy, one per name")
    func saveKeepsTidyTagsInMemory() async throws {
        let store = makeStore()
        var recipe = makeRecipe()
        recipe.tags = ["Vegan", " vegan ", "", "  ", "Date   Night", "VEGAN", "Spicy"]

        #expect(store.save(recipe))

        let shown = try #require(store.recipes.first?.tags)
        #expect(shown == ["Vegan", "Date Night", "Spicy"])
        // Rows and detail read the in-memory copy, so it must match a fresh load from the store.
        await store.refresh()
        #expect(store.recipes.first?.tags == shown)
    }

    @Test("delete removes the recipe by id")
    func deleteRemoves() {
        let store = makeStore()
        let recipe = makeRecipe()
        _ = store.add(recipe)

        store.delete(id: recipe.id)
        #expect(store.recipes.isEmpty)
    }

    @Test("delete removes owned hero and gallery image files (no orphaned files)")
    func deleteCleansUpImages() throws {
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let imageStore = RecipeImageStore(documentsDirectory: tmp)
        let store = RecipeStore(
            persistence: PersistenceController(inMemory: true),
            imageStore: imageStore
        )

        let id = UUID()
        let image = Self.tinyImage()
        let hero = try #require(imageStore.persist(image, recipeId: id))
        let gallery = imageStore.persistGallery([image], recipeId: id)
        #expect(gallery.count == 1)

        var recipe = makeRecipe(id: id)
        recipe.imageName = hero
        recipe.photoNames = gallery
        _ = store.add(recipe)

        #expect(FileManager.default.fileExists(atPath: tmp.appendingPathComponent(hero).path))

        store.delete(id: id)

        #expect(!FileManager.default.fileExists(atPath: tmp.appendingPathComponent(hero).path))
        #expect(!FileManager.default.fileExists(atPath: tmp.appendingPathComponent(gallery[0]).path))
    }

    private static func tinyImage() -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).image { ctx in
            UIColor.red.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }

    @Test("sync upserts an existing recipe in place, ignores unknown ids")
    func syncUpserts() {
        let store = makeStore()
        let recipe = makeRecipe(rating: 0)
        _ = store.add(recipe)

        var edited = recipe
        edited.rating = 4
        store.sync(edited)
        #expect(store.recipes.first?.rating == 4)

        store.sync(makeRecipe(name: "Unknown"))   // not in the library
        #expect(store.recipes.count == 1)
    }

    // MARK: - Servings chosen on an open page

    /// Doubled on its page, for this visit alone.
    private func scaled(_ recipe: RecipeModel, to servings: Int) -> RecipeModel {
        var page = recipe
        page.currentServings = servings
        return page
    }

    @Test("favourite, rating or a cook at doubled servings leaves the library's servings as saved")
    func syncKeepsSavedServings() {
        let store = makeStore()
        let recipe = makeRecipe()
        _ = store.add(recipe)

        var page = scaled(recipe, to: recipe.baseServings * 2)
        page.rating = 4
        store.sync(page)

        #expect(store.recipes.first?.rating == 4)
        #expect(store.recipes.first?.currentServings == recipe.baseServings)
    }

    @Test("a photo saved at doubled servings leaves the saved servings alone, in memory and on disk")
    func saveKeepsSavedServings() throws {
        let persistence = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: persistence)
        let recipe = makeRecipe()
        _ = store.add(recipe)

        var page = scaled(recipe, to: recipe.baseServings * 2)
        page.photoNames = ["RecipeImages/cook.jpg"]
        #expect(store.save(page))

        #expect(store.recipes.first?.photoNames == ["RecipeImages/cook.jpg"])
        #expect(store.recipes.first?.currentServings == recipe.baseServings)
        let onDisk = try #require(persistence.fetchRecipe(withId: recipe.id))
        #expect(onDisk.currentServings == recipe.baseServings)
    }

    @Test("a photo saved with the page back at the recipe's own servings leaves a saved scale alone too")
    func photoAtOwnServingsKeepsSavedServings() {
        let store = makeStore()
        let recipe = makeRecipe()
        _ = store.add(scaled(recipe, to: recipe.baseServings * 2))

        var page = recipe
        page.photoNames = ["RecipeImages/cook.jpg"]
        #expect(store.save(page))

        #expect(store.recipes.first?.photoNames == ["RecipeImages/cook.jpg"])
        #expect(store.recipes.first?.currentServings == recipe.baseServings * 2)
    }

    @Test("a stored row that never had servings chosen reads as the recipe's own, not as none")
    func zeroServingsReadAsBase() throws {
        let persistence = PersistenceController(inMemory: true)
        let recipe = TestFixtures.recipe(baseServings: 4, currentServings: 0)
        #expect(persistence.saveRecipeModel(recipe))
        #expect(try #require(persistence.fetchRecipe(withId: recipe.id)).currentServings == 4)
    }

    @Test("a recipe saved doubled goes back to its own servings when edited")
    func saveAtOwnServingsClearsAnOldScale() {
        let store = makeStore()
        let recipe = makeRecipe()
        _ = store.add(scaled(recipe, to: recipe.baseServings * 2))
        #expect(store.recipes.first?.currentServings == recipe.baseServings * 2)

        #expect(store.saveEdit(recipe))
        #expect(store.recipes.first?.currentServings == recipe.baseServings)
    }

    @Test("an edit that changes how many the recipe serves is saved as edited")
    func saveTakesNewBaseServings() {
        let store = makeStore()
        let id = UUID()
        _ = store.add(TestFixtures.recipe(id: id, baseServings: 4))

        #expect(store.saveEdit(TestFixtures.recipe(id: id, baseServings: 6, currentServings: 12)))
        #expect(store.recipes.first?.baseServings == 6)
        #expect(store.recipes.first?.currentServings == 12)
    }

    @Test("an open page takes library changes and keeps the servings chosen on it")
    func pageKeepsItsServingsOnRefresh() throws {
        let recipe = makeRecipe()
        let page = scaled(recipe, to: recipe.baseServings * 2)
        #expect(page.refreshed(from: [recipe]) == nil)

        var rated = recipe
        rated.rating = 5
        let shown = try #require(page.refreshed(from: [makeRecipe(name: "Other"), rated]))
        #expect(shown.rating == 5)
        #expect(shown.currentServings == recipe.baseServings * 2)
    }

    @Test("an open page follows a recipe rewritten for another number of people")
    func pageTakesNewBaseServings() throws {
        let id = UUID()
        let page = TestFixtures.recipe(id: id, baseServings: 4, currentServings: 8)
        let rewritten = TestFixtures.recipe(id: id, baseServings: 6)
        let doubledForGood = TestFixtures.recipe(id: id, baseServings: 8)
        #expect(page.refreshed(from: [doubledForGood])?.baseServings == 8)
        let shown = try #require(page.refreshed(from: [rewritten]))
        #expect(shown.baseServings == 6)
        #expect(shown.currentServings == 6)
        #expect(page.refreshed(from: []) == nil)
    }

    /// `load` fetches on a background Task; poll until it lands (bounded so a hang fails, not stalls).
    private func waitUntilLoaded(_ store: RecipeStore) async {
        for _ in 0..<200 where store.isLoading {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    /// Plan links plans by title only to a whole library: not before the first load lands.
    @Test("a local library is whole once loaded, not before")
    func holdsWholeLibraryAfterLoad() async {
        let store = makeStore()
        #expect(!store.holdsWholeLibrary)
        store.load()
        await waitUntilLoaded(store)
        #expect(store.holdsWholeLibrary)
    }

    /// Owner #36: with sync on the library is whole only once a load after a successful import has landed and no
    /// import is running.
    @Test("whole library: loaded, and synced only when caught up with no import running", arguments: [
        (true, false, false, false, true), (true, false, false, true, true),
        (true, true, false, false, false), (true, true, true, false, true), (true, true, true, true, false),
        (false, false, false, false, false), (false, true, true, false, false)
    ])
    func holdsWholeLibraryRule(loaded: Bool, syncing: Bool, caughtUp: Bool, importing: Bool, whole: Bool) {
        #expect(RecipeStore.holdsWholeLibrary(
            loaded: loaded, syncing: syncing, caughtUpWithICloud: caughtUp, importing: importing
        ) == whole)
    }

    private func waitUntil(_ store: RecipeStore, _ condition: @escaping @MainActor (RecipeStore) -> Bool) async {
        for _ in 0..<200 where !condition(store) {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test("a load before any iCloud import doesn't count as caught up")
    func launchLoadIsNotCaughtUp() async {
        let store = makeStore()
        store.load()
        await waitUntilLoaded(store)
        #expect(!store.hasCaughtUpWithICloud)
    }

    @Test("the load a successful import's end starts catches the library up")
    func importEndCatchesUp() async {
        let store = makeStore()
        store.load()
        await waitUntilLoaded(store)
        store.iCloudImport(.started)
        #expect(store.isImportingFromICloud)
        store.iCloudImport(.ended(succeeded: true))
        await waitUntil(store) { $0.hasCaughtUpWithICloud }
        #expect(store.hasCaughtUpWithICloud)
        #expect(!store.isImportingFromICloud)
    }

    @Test("a failed import ends the wait but doesn't catch the library up")
    func failedImportIsNotCaughtUp() async {
        let store = makeStore()
        store.load()
        await waitUntilLoaded(store)
        store.iCloudImport(.started)
        store.iCloudImport(.ended(succeeded: false))
        await waitUntil(store) { !$0.isImportingFromICloud }
        #expect(!store.isImportingFromICloud)
        #expect(!store.hasCaughtUpWithICloud)
    }

    @Test("an import that starts before the last one's reload lands keeps the library partial")
    func aNewImportKeepsTheLibraryPartial() async {
        let store = makeStore()
        store.load()
        await waitUntilLoaded(store)
        store.iCloudImport(.ended(succeeded: true))
        store.iCloudImport(.started)
        store.load()
        // Both loads land well inside this; neither may end the newer import's wait.
        try? await Task.sleep(for: .milliseconds(500))
        #expect(store.isImportingFromICloud)
        #expect(!store.hasCaughtUpWithICloud)
    }

    @Test("an added recipe survives a relaunch (fresh store, same database)")
    func addedRecipePersistsAcrossRelaunch() async {
        let persistence = PersistenceController(inMemory: true)
        let recipe = makeRecipe(name: "Toast")
        #expect(RecipeStore(persistence: persistence).add(recipe))

        let relaunched = RecipeStore(persistence: persistence)
        relaunched.load()
        await waitUntilLoaded(relaunched)

        // Regression: load once showed only in-memory seeds, hiding every saved recipe.
        #expect(relaunched.recipes.contains { $0.id == recipe.id })
    }

    @Test("collected-recipe count (badge input) excludes starter recipes")
    func collectedCountExcludesStarters() async {
        let persistence = PersistenceController(inMemory: true)
        #expect(await persistence.seedRecipes(SeedRecipeProvider.recipes))
        #expect(persistence.fetchCollectedRecipeCount() == 0)

        #expect(persistence.saveRecipeModel(makeRecipe(name: "Mine")))
        #expect(persistence.fetchCollectedRecipeCount() == 1)
        #expect(persistence.fetchRecipeCount() == SeedRecipeProvider.recipes.count + 1)
    }

    @Test("backup includes the library's recipes")
    func backupIncludesRecipes() {
        let persistence = PersistenceController(inMemory: true)
        #expect(persistence.saveRecipeModel(makeRecipe(name: "Toast")))

        let archive = BackupService(recipeStore: persistence).makeArchive()
        #expect(archive.recipes.map(\.name) == ["Toast"])
    }

    @Test("refresh reloads the library from persistence")
    func refreshReloads() async {
        let store = makeStore()
        _ = store.add(makeRecipe(name: "Alpha"))
        store.recipes = []           // simulate a stale in-memory copy

        await store.refresh()
        #expect(store.recipes.contains { $0.name == "Alpha" })
    }

    // MARK: - Launch refresh of stale samples

    private static let refreshKey = "bundledSampleRefreshVersion"

    private func storedOldGreekSalad(in persistence: PersistenceController) async throws -> [RecipeModel] {
        var old = try #require(SeedRecipeProvider.shippedVersions.first { $0.name == "Greek Salad" })
        old.isFavorite = true
        #expect(old.dietaryInfo.isGlutenFree)
        #expect(await persistence.seedRecipes([old]))
        return await persistence.fetchRecipesAsync()
    }

    @Test("the launch refresh rewrites an untouched old starter copy and saves it")
    func launchRefreshReachesStarters() async throws {
        let persistence = PersistenceController(inMemory: true)
        let library = try await storedOldGreekSalad(in: persistence)
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))

        let refreshed = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: library, storage: storage)

        // Regression guard: wiring the refresh to the bundled recipes alone skips every starter fix. Uses the real
        // bundle loader (the default) so a broken default fails here too; the library holds only the salad.
        #expect(refreshed.first?.dietaryInfo.isGlutenFree == false)
        #expect(refreshed.first?.isFavorite == true)
        #expect(await persistence.fetchRecipesAsync().first?.dietaryInfo.isGlutenFree == false)
        #expect(storage.integer(forKey: Self.refreshKey) == BundledRecipeCatalog.sampleRefreshVersion)
    }

    @Test("load runs the sample refresh with the store's own storage")
    func loadRefreshesStaleStarters() async throws {
        let persistence = PersistenceController(inMemory: true)
        _ = try await storedOldGreekSalad(in: persistence)
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        // The other launch passes already ran on this install; only the refresh is due.
        for key in ["seedRecipesLoaded", "bundledRecipesSeeded_v1", "legacySampleFlagsRepaired_v1",
                    "duplicateSampleCopiesRemoved_v1"] {
            storage.set(true, forKey: key)
        }
        RecipeStore.recordOfferedBundledIDs(Set(BundledRecipeCatalog.load().map(\.id)), in: storage)
        let store = RecipeStore(persistence: persistence, storage: storage)

        store.load()
        for _ in 0..<1000 where store.isLoading {
            try await Task.sleep(for: .milliseconds(10))
        }

        // Regression guard: deleting the `load()` → `refreshStaleSamples` call, or running it on shared storage,
        // left every starter install on its old copy with nothing failing.
        #expect(!store.isLoading)
        #expect(store.recipes.first?.dietaryInfo.isGlutenFree == false)
        #expect(await persistence.fetchRecipesAsync().first?.dietaryInfo.isGlutenFree == false)
        #expect(storage.integer(forKey: Self.refreshKey) == BundledRecipeCatalog.sampleRefreshVersion)
        #expect(store.recipes.count == 1)
    }

    @Test("a starter rated on another device during the refresh keeps the rating, and the refresh retries next launch")
    func launchRefreshKeepsChangesSyncedInMeanwhile() async throws {
        let persistence = PersistenceController(inMemory: true)
        let library = try await storedOldGreekSalad(in: persistence)
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        // The snapshot says untouched; the store now holds a copy synced in from iCloud after it was read.
        var synced = try #require(library.first)
        synced.rating = 5
        synced.isFavorite = false
        #expect(persistence.updateRecipe(synced))

        let refreshed = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: library, storage: storage)

        let stored = try #require(await persistence.fetchRecipesAsync().first)
        #expect(stored.rating == 5)
        #expect(stored.isFavorite == false)
        #expect(stored.dietaryInfo.isGlutenFree == true)
        #expect(refreshed.first?.dietaryInfo.isGlutenFree == true)
        // The list shows the synced copy, not the snapshot, so a later save can't write the old rating back.
        #expect(refreshed.first?.rating == 5)
        #expect(storage.integer(forKey: Self.refreshKey) == 0)

        // Next launch reads the synced copy, which is still an untouched old version: refreshed, rating kept.
        let again = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: await persistence.fetchRecipesAsync(), storage: storage)
        #expect(again.first?.dietaryInfo.isGlutenFree == false)
        #expect(again.first?.rating == 5)
        #expect(await persistence.fetchRecipesAsync().first?.rating == 5)
        #expect(storage.integer(forKey: Self.refreshKey) == BundledRecipeCatalog.sampleRefreshVersion)
    }

    @Test("one starter changed during the refresh leaves the version unmarked while the other is still refreshed")
    func launchRefreshRetriesAfterAPartialSkip() async throws {
        let persistence = PersistenceController(inMemory: true)
        let salad = try #require(SeedRecipeProvider.shippedVersions.first { $0.name == "Greek Salad" })
        let toast = try #require(SeedRecipeProvider.shippedVersions.first { $0.name == "Avocado Toast" })
        #expect(await persistence.seedRecipes([salad, toast]))
        let library = await persistence.fetchRecipesAsync()
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        var synced = try #require(library.first { $0.id == toast.id })
        synced.rating = 4
        #expect(persistence.updateRecipe(synced))

        let refreshed = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: library, storage: storage)

        #expect(refreshed.first { $0.id == salad.id }?.dietaryInfo.isGlutenFree == false)
        #expect(refreshed.first { $0.id == toast.id }?.dietaryInfo.isVegan == true)
        #expect(refreshed.first { $0.id == toast.id }?.rating == 4)
        #expect(storage.integer(forKey: Self.refreshKey) == 0)

        let again = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: await persistence.fetchRecipesAsync(), storage: storage)
        #expect(again.first { $0.id == toast.id }?.dietaryInfo.isVegan == false)
        #expect(again.first { $0.id == toast.id }?.rating == 4)
        #expect(storage.integer(forKey: Self.refreshKey) == BundledRecipeCatalog.sampleRefreshVersion)
    }

    @Test("missing bundle data leaves the starter copy as it was and the refresh unmarked")
    func launchRefreshWaitsForBundleData() async throws {
        let persistence = PersistenceController(inMemory: true)
        let library = try await storedOldGreekSalad(in: persistence)
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))

        let refreshed = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: library, storage: storage, bundle: { ([], []) })

        #expect(refreshed.first?.dietaryInfo.isGlutenFree == true)
        #expect(await persistence.fetchRecipesAsync().first?.dietaryInfo.isGlutenFree == true)
        #expect(storage.integer(forKey: Self.refreshKey) == 0)
    }

    @Test("a refresh version already done doesn't run again")
    func launchRefreshRunsOncePerVersion() async throws {
        let persistence = PersistenceController(inMemory: true)
        let library = try await storedOldGreekSalad(in: persistence)
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        storage.set(BundledRecipeCatalog.sampleRefreshVersion, forKey: Self.refreshKey)

        let refreshed = await RecipeStore(persistence: persistence)
            .refreshStaleSamples(in: library, storage: storage)

        #expect(refreshed.first?.dietaryInfo.isGlutenFree == true)
        #expect(await persistence.fetchRecipesAsync().first?.dietaryInfo.isGlutenFree == true)
    }

    // MARK: - Seeding vs the store file

    private static let startersKey = "seedRecipesLoaded"
    private static let bundledKey = "bundledRecipesSeeded_v1"
    private static let seededFileKey = "seededStoreFileID"

    @Test("a brand-new library seeds the starters and the bundled recipes")
    func firstLaunchSeeds() async throws {
        let persistence = PersistenceController(inMemory: true)
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")

        let seeded = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        #expect(seeded?.count == SeedRecipeProvider.recipes.count + 1)
        #expect(storage.bool(forKey: Self.startersKey))
        #expect(storage.bool(forKey: Self.bundledKey))
    }

    @Test("the same store file isn't seeded twice")
    func sameFileSeedsOnce() async throws {
        let persistence = PersistenceController(inMemory: true)
        let storage = try TestFixtures.storage()
        let store = RecipeStore(persistence: persistence)
        _ = await store.seedIfNeeded(existing: [], storage: storage, bundled: { [] })

        // The cook deleted every recipe: an empty library on the same file stays empty.
        let again = await store.seedIfNeeded(existing: [], storage: storage, bundled: { [] })

        #expect(again == nil)
    }

    @Test("after a store recovery opens a fresh file, the empty library is seeded again")
    func freshStoreFileSeedsAgain() async throws {
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")
        _ = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        // `attemptStoreRecovery` moved the unreadable file aside: a new, empty store with its own identifier.
        let recovered = PersistenceController(inMemory: true)
        let seeded = await RecipeStore(persistence: recovered)
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        #expect(seeded?.count == SeedRecipeProvider.recipes.count + 1)
        #expect(await recovered.fetchRecipesAsync().count == SeedRecipeProvider.recipes.count + 1)
        #expect(storage.string(forKey: Self.seededFileKey) == recovered.storeFileID)
    }

    @Test("an install seeded before the file was recorded adopts its open file and doesn't seed again")
    func legacyFlagsAdoptTheOpenFile() async throws {
        let persistence = PersistenceController(inMemory: true)
        let storage = try TestFixtures.storage()
        storage.set(true, forKey: Self.startersKey)
        storage.set(true, forKey: Self.bundledKey)
        let extra = makeRecipe(name: "Bundled Dal")

        // Bundled recipes the cook deleted on this file must not come back with the update.
        let seeded = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        #expect(seeded == nil)
        #expect(await persistence.fetchRecipesAsync().isEmpty)
        #expect(persistence.storeFileID != nil)
        #expect(storage.string(forKey: Self.seededFileKey) == persistence.storeFileID)
    }

    @Test("relaunching on the same store file doesn't seed again")
    func relaunchOnTheSameFileSeedsOnce() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent("RecipeModel.sqlite")
        let storage = try TestFixtures.storage()
        let first = PersistenceController(storeURL: storeURL)
        _ = await RecipeStore(persistence: first).seedIfNeeded(existing: [], storage: storage, bundled: { [] })
        let firstFile = try #require(first.storeFileID)

        // The cook deleted every recipe (`existing: []`); a relaunch opens the same file, which keeps its identifier.
        let relaunched = PersistenceController(storeURL: storeURL)
        let seeded = await RecipeStore(persistence: relaunched)
            .seedIfNeeded(existing: [], storage: storage, bundled: { [] })

        #expect(relaunched.storeFileID == firstFile)
        #expect(seeded == nil)
    }

    @Test("with iCloud sync on, a fresh store file waits for iCloud instead of seeding deleted recipes back")
    func freshSyncingFileDoesNotSeed() async throws {
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")
        _ = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        // Seeded fixed ids would export as new records and bring back recipes the cook deleted on every device.
        let recovered = PersistenceController(inMemory: true)
        let seeded = await RecipeStore(persistence: recovered)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: true, hasICloudAccount: { true }, bundled: { [extra] })

        #expect(seeded == nil)
        #expect(await recovered.fetchRecipesAsync().isEmpty)
        #expect(storage.bool(forKey: Self.startersKey))
        #expect(storage.bool(forKey: Self.bundledKey))
    }

    @Test("with sync on but no iCloud account, a fresh store file is seeded again")
    func freshSyncingFileWithoutAccountSeeds() async throws {
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")
        _ = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        // Signed out of iCloud: nothing will ever refill the recovered file, so the library would stay empty.
        let recovered = PersistenceController(inMemory: true)
        let seeded = await RecipeStore(persistence: recovered)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: true, hasICloudAccount: { false }, bundled: { [extra] })

        #expect(seeded?.count == SeedRecipeProvider.recipes.count + 1)
        #expect(storage.string(forKey: Self.seededFileKey) == recovered.storeFileID)
    }

    @Test("with sync on and the iCloud account unknown, a fresh file waits and is checked again next launch")
    func freshSyncingFileWithUnknownAccountWaits() async throws {
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")
        let first = PersistenceController(inMemory: true)
        _ = await RecipeStore(persistence: first).seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        let recovered = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: recovered)
        let waiting = await store
            .seedIfNeeded(existing: [], storage: storage, isSyncing: true, hasICloudAccount: { nil }, bundled: { [extra] })
        // Next launch CloudKit answers: signed out, so the still-empty file is seeded.
        let seeded = await store
            .seedIfNeeded(existing: [], storage: storage, isSyncing: true, hasICloudAccount: { false }, bundled: { [extra] })

        #expect(waiting == nil)
        #expect(seeded?.count == SeedRecipeProvider.recipes.count + 1)
    }

    @Test("a load that adopts the fresh file while another waits on iCloud stops the waiting one from seeding twice")
    func concurrentLoadDuringAccountCheckSeedsOnce() async throws {
        let storage = try TestFixtures.storage()
        let extra = makeRecipe(name: "Bundled Dal")
        _ = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, bundled: { [extra] })

        let recovered = PersistenceController(inMemory: true)
        let file = try #require(recovered.storeFileID)
        // While this load waits on CloudKit, another load adopts the fresh file and seeds it.
        let seeded = await RecipeStore(persistence: recovered).seedIfNeeded(
            existing: [], storage: storage, isSyncing: true,
            hasICloudAccount: { storage.set(file, forKey: "seededStoreFileID"); return false },
            bundled: { [extra] }
        )

        #expect(seeded == nil)
        #expect(await recovered.fetchRecipesAsync().isEmpty)
    }
}
