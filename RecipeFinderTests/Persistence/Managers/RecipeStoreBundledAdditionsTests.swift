import Testing
import Foundation
@testable import RecipeFinder

/// Recipes bundled after an install seeded the collection reach that install once (`seedBundledAdditions`), and a
/// recipe the cook deleted stays deleted.
@MainActor
@Suite("RecipeStore bundled additions")
struct RecipeStoreBundledAdditionsTests {

    /// Shakshuka and Turkish Eggs: two of the 20 breakfasts added on 14 Dec 2026, before the offer record existed.
    private static let shakshuka = UUID(uuidString: "2299C95F-BBCA-57E3-9167-DB6CFC8B6BA6") ?? UUID()
    private static let turkishEggs = UUID(uuidString: "AC8C4DD6-9E0B-502F-9DCD-2277A0B04CF2") ?? UUID()

    private func makeRecipe(id: UUID = UUID(), name: String) -> RecipeModel {
        TestFixtures.recipe(
            id: id, name: name, category: "Breakfast",
            ingredients: [Ingredient(baseQuantity: 2, unit: "", name: "eggs")], instructions: ["Cook it"]
        )
    }

    /// An install that seeded the bundle before the offer record existed.
    private func seededBeforeTheRecord() throws -> LocalStore {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        storage.set(true, forKey: "seedRecipesLoaded")
        storage.set(true, forKey: "bundledRecipesSeeded_v1")
        return storage
    }

    @Test("an install seeded before 14 Dec gets the added breakfasts, not the recipes it already had or deleted")
    func existingInstallGetsTheAddedRecipes() async throws {
        let storage = try seededBeforeTheRecord()
        let persistence = PersistenceController(inMemory: true)
        let deleted = makeRecipe(name: "Bundled Dal")
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        let seeded = await RecipeStore(persistence: persistence).seedIfNeeded(
            existing: [], storage: storage, isSyncing: false, bundled: { [deleted, added] }
        )

        #expect(seeded?.map(\.id) == [added.id])
        #expect(RecipeStore.offeredBundledIDs(in: storage) == [deleted.id, added.id])
    }

    @Test("an added recipe the cook deletes isn't seeded again next launch")
    func deletedAdditionStaysDeleted() async throws {
        let storage = try seededBeforeTheRecord()
        let persistence = PersistenceController(inMemory: true)
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")
        _ = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added] })
        persistence.deleteRecipe(withId: added.id)

        let relaunched = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added] })

        #expect(relaunched == nil)
        #expect(await persistence.fetchRecipesAsync().isEmpty)
    }

    @Test("a recipe bundled after the record exists is seeded; one offered before is not")
    func laterBundledRecipeIsSeeded() async throws {
        let storage = try seededBeforeTheRecord()
        let offered = makeRecipe(name: "Bundled Dal")
        let later = makeRecipe(name: "Bundled Kedgeree")
        RecipeStore.recordOfferedBundledIDs([offered.id], in: storage)

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [offered, later] })

        #expect(seeded?.map(\.id) == [later.id])
    }

    @Test("a library that already has one added breakfast took them all, so a missing one was deleted")
    func firstSeedFromTheBreakfastBuildIsNotRefilled() async throws {
        let storage = try seededBeforeTheRecord()
        let kept = makeRecipe(id: Self.shakshuka, name: "Shakshuka")
        let deleted = makeRecipe(id: Self.turkishEggs, name: "Turkish Eggs")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [kept], storage: storage, isSyncing: false, bundled: { [kept, deleted] })

        #expect(seeded == nil)
        #expect(RecipeStore.offeredBundledIDs(in: storage) == [kept.id, deleted.id])
    }

    @Test("with iCloud sync on, the pass waits for the whole library before seeding")
    func syncingWaitsForTheWholeLibrary() async throws {
        let storage = try seededBeforeTheRecord()
        let persistence = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: persistence)
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        // Another device may already have added it; a copy seeded now would be a second one.
        let waiting = await store.seedIfNeeded(
            existing: [], storage: storage, isSyncing: true, hasICloudAccount: { true },
            libraryIsWhole: false, bundled: { [added] }
        )
        let caughtUp = await store.seedIfNeeded(
            existing: [], storage: storage, isSyncing: true, hasICloudAccount: { true },
            libraryIsWhole: true, bundled: { [added] }
        )

        #expect(waiting == nil)
        #expect(caughtUp?.map(\.id) == [added.id])
    }

    @Test("with iCloud sync on, a copy another device already added is kept as the only one")
    func syncedCopyIsNotSeededAgain() async throws {
        let storage = try seededBeforeTheRecord()
        let fromICloud = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [fromICloud], storage: storage, isSyncing: true, hasICloudAccount: { true },
            libraryIsWhole: true, bundled: { [fromICloud] }
        )

        #expect(seeded == nil)
        #expect(RecipeStore.offeredBundledIDs(in: storage) == [fromICloud.id])
    }

    @Test("with sync on but no iCloud account, nothing will bring them, so the pass seeds")
    func syncingWithoutAccountSeeds() async throws {
        let storage = try seededBeforeTheRecord()
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [], storage: storage, isSyncing: true, hasICloudAccount: { false },
            libraryIsWhole: false, bundled: { [added] }
        )

        #expect(seeded?.map(\.id) == [added.id])
    }

    @Test("an unreadable bundle records nothing, so the next launch tries again")
    func unreadableBundleRecordsNothing() async throws {
        let storage = try seededBeforeTheRecord()

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [] })

        #expect(seeded == nil)
        #expect(RecipeStore.offeredBundledIDs(in: storage) == nil)
    }

    @Test("a first launch records every bundled id it offered")
    func firstLaunchRecordsTheOffer() async throws {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let bundled = makeRecipe(name: "Bundled Dal")

        _ = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [bundled] })

        #expect(RecipeStore.offeredBundledIDs(in: storage) == [bundled.id])
    }

    @Test("a second load during a first launch's seed doesn't add the breakfasts again")
    func loadDuringFirstSeedAddsNothingTwice() async throws {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let persistence = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: persistence)
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        // `ContentView`'s empty-list reload can start while the launch load is still seeding.
        let first = Task { await store.seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added] }) }
        let second = Task { await store.seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added] }) }
        _ = await (first.value, second.value)

        let ids = await persistence.fetchRecipesAsync().map(\.id)
        #expect(ids.filter { $0 == added.id }.count == 1)
    }

    // MARK: - Lost seed flags

    @Test("with the seed flags lost but the offer record kept, deleted recipes and starters stay deleted")
    func offerRecordOutlivesLostFlags() async throws {
        let storage = try TestFixtures.storage()
        let persistence = PersistenceController(inMemory: true)
        let deleted = makeRecipe(name: "Bundled Dal")
        RecipeStore.recordOfferedBundledIDs([deleted.id], in: storage)

        let seeded = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [deleted] })

        #expect(seeded == nil)
        #expect(await persistence.fetchRecipesAsync().isEmpty)
        #expect(storage.bool(forKey: "seedRecipesLoaded"))
        #expect(storage.bool(forKey: "bundledRecipesSeeded_v1"))
    }

    @Test("with every seed record lost, a library holding a built-in was seeded, so a missing one was deleted")
    func libraryShowsItWasSeeded() async throws {
        let storage = try TestFixtures.storage()
        let persistence = PersistenceController(inMemory: true)
        let kept = makeRecipe(name: "Bundled Dal")
        let deleted = makeRecipe(name: "Bundled Kedgeree")
        #expect(await persistence.seedRecipes([kept]))

        let seeded = await RecipeStore(persistence: persistence)
            .seedIfNeeded(existing: [kept], storage: storage, isSyncing: false, bundled: { [kept, deleted] })

        #expect(seeded == nil)
        #expect(await persistence.fetchRecipesAsync().map(\.id) == [kept.id])
        #expect(RecipeStore.offeredBundledIDs(in: storage) == [kept.id, deleted.id])
        #expect(storage.bool(forKey: "bundledRecipesSeeded_v1"))
        #expect(storage.bool(forKey: "seedRecipesLoaded"))
    }

    @Test("with every seed record lost, a library from before 14 Dec still gets the added breakfasts")
    func lostFlagsStillGetTheAddedBreakfasts() async throws {
        let kept = makeRecipe(name: "Bundled Dal")
        let deleted = makeRecipe(name: "Bundled Kedgeree")
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [kept], storage: try TestFixtures.storage(), isSyncing: false, bundled: { [kept, deleted, added] }
        )

        #expect(seeded?.map(\.id) == [added.id])
    }

    @Test("a library with none of the built-ins gets them all")
    func libraryWithoutBuiltInsIsSeeded() async throws {
        let bundled = makeRecipe(name: "Bundled Dal")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [makeRecipe(name: "Nan's Pie")], storage: try TestFixtures.storage(), isSyncing: false, bundled: { [bundled] }
        )

        #expect(seeded?.map(\.id) == [bundled.id])
    }

    @Test("with only the starters flag lost, starters the cook deleted stay deleted")
    func lostStartersFlagSeedsNothing() async throws {
        let storage = try seededBeforeTheRecord()
        let deleted = makeRecipe(name: "Bundled Dal")
        RecipeStore.recordOfferedBundledIDs([deleted.id], in: storage)
        storage.removeObject(forKey: "seedRecipesLoaded")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true))
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [deleted] })

        #expect(seeded == nil)
    }

    @Test("with only the bundled flag lost, recipes the cook deleted stay deleted")
    func lostBundledFlagSeedsNothing() async throws {
        let storage = try seededBeforeTheRecord()
        let deleted = makeRecipe(name: "Bundled Dal")
        RecipeStore.recordOfferedBundledIDs([deleted.id], in: storage)
        storage.removeObject(forKey: "bundledRecipesSeeded_v1")

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [makeRecipe(name: "Nan's Pie")], storage: storage, isSyncing: false, bundled: { [deleted] }
        )

        #expect(seeded == nil)
        #expect(storage.bool(forKey: "bundledRecipesSeeded_v1"))
    }

    @Test("a Reset seeds in full, whatever a pass still running recorded or iCloud brought back")
    func resetSeedsInFull() async throws {
        let storage = try TestFixtures.storage()
        let persistence = PersistenceController(inMemory: true)
        let broughtBack = makeRecipe(name: "Bundled Dal")
        let missing = makeRecipe(name: "Bundled Kedgeree")
        #expect(await persistence.seedRecipes([broughtBack]))
        RecipeStore.recordOfferedBundledIDs([broughtBack.id, missing.id], in: storage)
        RecipeStore.requestFullSeed(in: storage)

        let seeded = await RecipeStore(persistence: persistence).seedIfNeeded(
            existing: [broughtBack], storage: storage, isSyncing: false, bundled: { [broughtBack, missing] }
        )
        #expect(Set(seeded?.map(\.id) ?? []) == [broughtBack.id, missing.id])

        // Asked for once: a recipe deleted after the Reset stays deleted.
        persistence.deleteRecipe(withId: missing.id)
        let relaunched = await RecipeStore(persistence: persistence).seedIfNeeded(
            existing: [broughtBack], storage: storage, isSyncing: false, bundled: { [broughtBack, missing] }
        )
        #expect(relaunched == nil)
    }

    @Test("a Reset whose seed fails to save still seeds in full next time")
    func failedResetSeedIsRetriedInFull() async throws {
        let storage = try TestFixtures.storage()
        let broughtBack = makeRecipe(name: "Bundled Dal")
        let missing = makeRecipe(name: "Bundled Kedgeree")
        RecipeStore.requestFullSeed(in: storage)
        // A store that never opens refuses the save.
        let unopened = PersistenceController(inMemory: true, loadStores: { _, _ in })
        let failed = await RecipeStore(persistence: unopened)
            .seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [broughtBack, missing] })
        #expect(failed == nil)

        let retried = await RecipeStore(persistence: PersistenceController(inMemory: true)).seedIfNeeded(
            existing: [broughtBack], storage: storage, isSyncing: false, bundled: { [broughtBack, missing] }
        )

        #expect(retried?.map(\.id) == [missing.id])
    }

    @Test("the pass runs once per launch")
    func runsOncePerLaunch() async throws {
        let storage = try seededBeforeTheRecord()
        let persistence = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: persistence)
        let added = makeRecipe(id: Self.shakshuka, name: "Shakshuka")
        let later = makeRecipe(name: "Bundled Kedgeree")
        _ = await store.seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added] })

        let again = await store.seedIfNeeded(existing: [], storage: storage, isSyncing: false, bundled: { [added, later] })

        #expect(again == nil)
    }

    @Test("a launch load on an install seeded before 14 Dec adds the bundled breakfasts")
    func launchLoadAddsTheBreakfasts() async throws {
        let storage = try seededBeforeTheRecord()
        for key in ["legacySampleFlagsRepaired_v1", "duplicateSampleCopiesRemoved_v1"] { storage.set(true, forKey: key) }
        let persistence = PersistenceController(inMemory: true)
        let store = RecipeStore(persistence: persistence, storage: storage)

        store.load()
        for _ in 0..<1000 where store.isLoading {
            try await Task.sleep(for: .milliseconds(10))
        }

        // Regression guard: the pass must run from `load()` on the store's own storage, not only in direct calls.
        #expect(Set(store.recipes.map(\.id)) == BundledRecipeCatalog.addedBeforeOfferRecord)
    }

    struct WholeCase: Sendable, CustomTestStringConvertible {
        let holds: Bool, generation: Int, catchUpGeneration: Int?, succeeded: Bool, expected: Bool, testDescription: String
    }

    @Test("a load reads the whole library once caught up, or when a successful import's end started it", arguments: [
        WholeCase(holds: false, generation: 5, catchUpGeneration: nil, succeeded: true, expected: false, testDescription: "no import ended yet"),
        WholeCase(holds: true, generation: 5, catchUpGeneration: nil, succeeded: true, expected: true, testDescription: "caught up already"),
        WholeCase(holds: false, generation: 5, catchUpGeneration: 5, succeeded: true, expected: true, testDescription: "the load the import's end started"),
        WholeCase(holds: false, generation: 6, catchUpGeneration: 5, succeeded: true, expected: true, testDescription: "a later load, no import since"),
        WholeCase(holds: false, generation: 4, catchUpGeneration: 5, succeeded: true, expected: false, testDescription: "an older load still running"),
        WholeCase(holds: false, generation: 5, catchUpGeneration: 5, succeeded: false, expected: false, testDescription: "the import failed")
    ])
    func loadReadsWholeLibrary(_ c: WholeCase) {
        let catchUp = c.catchUpGeneration.map { (generation: $0, succeeded: c.succeeded) }
        #expect(RecipeStore.loadReadsWholeLibrary(holdsWholeLibrary: c.holds, generation: c.generation, catchUp: catchUp) == c.expected)
    }

    // MARK: - The pre-record list

    @Test("the pre-record list is the 20 added breakfasts, all in the bundle")
    func preRecordListIsTheBreakfasts() {
        let bundled = Dictionary(BundledRecipeCatalog.load().map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        #expect(BundledRecipeCatalog.addedBeforeOfferRecord.count == 20)
        for id in BundledRecipeCatalog.addedBeforeOfferRecord {
            #expect(bundled[id]?.category == "Breakfast", "\(id)")
        }
    }

    @Test("before the record, an install was offered every bundled id but the later ones")
    func offeredBeforeRecordLeavesOutLaterOnes() {
        let old = UUID(), later = UUID()

        let offered = BundledRecipeCatalog.offeredBeforeRecord(catalogIDs: [old, later], existingIDs: [], later: [later])

        #expect(offered == [old])
    }
}
