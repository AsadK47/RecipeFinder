import CoreData
import Foundation
import os
import Testing
@testable import RecipeFinder

/// A library that couldn't be read is not an empty one: what was on screen stays, and with nothing read yet the
/// screens say so (`couldNotReadLibrary`) instead of "No recipes yet".
@MainActor
@Suite("RecipeStore unread library")
struct RecipeStoreUnreadLibraryTests {

    /// Stands in for Core Data's read: fails the reads `failing` picks (counted from 1), else reads the store.
    private final class Reads: Sendable {
        private struct State {
            var count = 0
            var failing: @Sendable (Int) -> Bool
        }
        private let state: OSAllocatedUnfairLock<State>

        init(failing: @escaping @Sendable (Int) -> Bool) {
            state = OSAllocatedUnfairLock(initialState: State(failing: failing))
        }

        var count: Int { state.withLock { $0.count } }

        func fail(_ failing: @escaping @Sendable (Int) -> Bool) {
            state.withLock { $0.failing = failing }
        }

        func read(
            _ context: NSManagedObjectContext, _ request: NSFetchRequest<NSManagedObject>
        ) throws -> [NSManagedObject] {
            let fails = state.withLock { state in
                state.count += 1
                return state.failing(state.count)
            }
            if fails { throw CocoaError(.fileReadUnknown) }
            return try context.fetch(request)
        }
    }

    private func makeRecipe(name: String = "Fish Pie") -> RecipeModel {
        TestFixtures.recipe(name: name, ingredients: [Ingredient(baseQuantity: 1, unit: "cup", name: "rice")])
    }

    /// Holds retries until the test runs them.
    @MainActor
    private final class Retries {
        var waiting: [@MainActor () -> Void] = []
    }

    /// Retries without the app's 0.5 s wait.
    private static let atOnce: RecipeStore.RetryScheduler = { retry in Task { retry() } }

    /// In memory: a flag lost by the simulator would seed the bundle into these libraries (`InMemoryDefaults`).
    private func freshStorage() -> LocalStore {
        LocalStore(userDefaults: InMemoryDefaults())
    }

    /// An install whose one-time launch passes already ran.
    private func settledStorage() -> LocalStore {
        let storage = freshStorage()
        for key in ["seedRecipesLoaded", "bundledRecipesSeeded_v1", "legacySampleFlagsRepaired_v1",
                    "duplicateSampleCopiesRemoved_v1"] {
            storage.set(true, forKey: key)
        }
        storage.set(BundledRecipeCatalog.sampleRefreshVersion, forKey: "bundledSampleRefreshVersion")
        RecipeStore.recordOfferedBundledIDs(Set(BundledRecipeCatalog.load().map(\.id)), in: storage)
        return storage
    }

    /// Polls until `done` holds; bounded, so a hang fails instead of stalling.
    private func wait(until done: () -> Bool) async throws {
        for _ in 0..<2000 where !done() {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test("a refresh that can't read the library keeps the recipes on screen and says it failed")
    func failedRefreshKeepsRecipes() async throws {
        let reads = Reads { _ in true }
        let store = RecipeStore(
            persistence: PersistenceController(inMemory: true, readRows: reads.read), storage: settledStorage(),
            scheduleRetry: Self.atOnce
        )
        let recipe = makeRecipe()
        #expect(store.add(recipe))

        let refreshed = await store.refresh()

        #expect(!refreshed)
        #expect(reads.count == 1)
        #expect(store.recipes.map(\.id) == [recipe.id])
    }

    @Test("a refresh that reads an emptied library shows it empty")
    func readEmptyLibraryIsEmpty() async throws {
        let store = RecipeStore(persistence: PersistenceController(inMemory: true), storage: settledStorage(), scheduleRetry: Self.atOnce)
        store.recipes = [makeRecipe()]

        let refreshed = await store.refresh()

        #expect(refreshed)
        #expect(store.recipes.isEmpty)
    }

    @Test("a reload that can't read the library keeps the recipes on screen")
    func failedReloadKeepsRecipes() async throws {
        let reads = Reads { _ in false }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        let recipe = makeRecipe()
        #expect(persistence.saveRecipeModel(recipe))
        let store = RecipeStore(persistence: persistence, storage: settledStorage(), scheduleRetry: Self.atOnce)
        store.load()
        try await wait { !store.isLoading }
        #expect(store.recipes.map(\.id) == [recipe.id])

        let readBefore = reads.count
        reads.fail { _ in true }
        store.load()
        // The first try and its 5 retries, then a moment for the last one to land.
        try await wait { reads.count >= readBefore + 6 }
        try await Task.sleep(for: .milliseconds(300))

        #expect(reads.count == readBefore + 6)
        #expect(store.recipes.map(\.id) == [recipe.id])
        #expect(!store.couldNotReadLibrary)
    }

    @Test("a launch whose first reads fail tries again and shows the recipes")
    func launchRetriesAFailedRead() async throws {
        let reads = Reads { $0 <= 2 }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        let recipe = makeRecipe()
        #expect(persistence.saveRecipeModel(recipe))
        // The app's own 0.5 s wait between tries.
        let store = RecipeStore(persistence: persistence, storage: settledStorage())

        store.load()
        try await wait { !store.isLoading }

        #expect(store.recipes.map(\.id) == [recipe.id])
        #expect(!store.couldNotReadLibrary)
    }

    @Test("a retry stands down once a newer load has started")
    func retryStandsDownForANewerLoad() async throws {
        let reads = Reads { $0 == 1 }
        let retries = Retries()
        let store = RecipeStore(
            persistence: PersistenceController(inMemory: true, readRows: reads.read), storage: settledStorage(),
            scheduleRetry: { retries.waiting.append($0) }
        )
        store.load()
        try await wait { !retries.waiting.isEmpty }
        store.load()
        try await wait { !store.isLoading }
        #expect(reads.count == 2)

        let retry = try #require(retries.waiting.first)
        retry()
        try await Task.sleep(for: .milliseconds(300))

        #expect(retries.waiting.count == 1)
        #expect(reads.count == 2)
    }

    @Test("a launch that never reads the library says so, seeds nothing, and loads once a read works")
    func unreadLibraryIsNotEmpty() async throws {
        let reads = Reads { _ in true }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        let recipe = makeRecipe()
        #expect(persistence.saveRecipeModel(recipe))
        let storage = settledStorage()
        // Seeding is due, and an unread library must not count as an empty one.
        storage.removeObject(forKey: RecipeStore.offeredBundledIDsKey)
        storage.set(false, forKey: "seedRecipesLoaded")
        let store = RecipeStore(persistence: persistence, storage: storage, scheduleRetry: Self.atOnce)

        store.load()
        try await wait { store.couldNotReadLibrary || !store.isLoading }

        #expect(store.couldNotReadLibrary)
        #expect(store.isLoading)
        #expect(!store.holdsWholeLibrary)
        #expect(!storage.bool(forKey: "seedRecipesLoaded"))
        #expect(persistence.fetchRecipeCount() == 1)

        reads.fail { _ in false }
        store.load()
        #expect(!store.couldNotReadLibrary)
        try await wait { !store.isLoading }
        #expect(store.recipes.contains { $0.id == recipe.id })
        #expect(!store.couldNotReadLibrary)
    }

    @Test("a store that never opens says so instead of loading for ever")
    func unopenedStoreSaysSo() async throws {
        let store = RecipeStore(
            persistence: PersistenceController(inMemory: true, loadStores: { _, _ in }), storage: settledStorage(),
            scheduleRetry: Self.atOnce
        )

        store.load()
        #expect(!store.couldNotReadLibrary)
        try await wait { store.couldNotReadLibrary }

        #expect(store.couldNotReadLibrary)
        #expect(store.recipes.isEmpty)
    }

    @Test("recipes seeded on first launch show even when reading them back fails")
    func seededRecipesShowWhenReadBackFails() async throws {
        let reads = Reads { _ in true }
        let bundled = makeRecipe(name: "Bundled Dal")
        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true, readRows: reads.read))
            .seedIfNeeded(existing: [], storage: freshStorage(), isSyncing: false, bundled: { [bundled] })

        #expect(reads.count == 1)
        #expect(Set(seeded?.map(\.id) ?? []) == Set(SeedRecipeProvider.recipes.map(\.id) + [bundled.id]))
    }

    @Test("a recipe bundled later shows beside the library even when reading it back fails")
    func seededAdditionShowsWhenReadBackFails() async throws {
        let storage = freshStorage()
        storage.set(true, forKey: "seedRecipesLoaded")
        storage.set(true, forKey: "bundledRecipesSeeded_v1")
        let mine = makeRecipe(), later = makeRecipe(name: "Bundled Kedgeree")
        RecipeStore.recordOfferedBundledIDs([], in: storage)
        let reads = Reads { _ in true }

        let seeded = await RecipeStore(persistence: PersistenceController(inMemory: true, readRows: reads.read))
            .seedIfNeeded(existing: [mine], storage: storage, isSyncing: false, bundled: { [later] })

        #expect(Set(seeded?.map(\.id) ?? []) == [mine.id, later.id])
    }

    @Test("recipes erased by a Reset leave the screen even when the library can't be read")
    func erasedRecipesLeaveTheScreen() async throws {
        let reads = Reads { _ in false }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        #expect(persistence.saveRecipeModel(makeRecipe()))
        let store = RecipeStore(persistence: persistence, storage: settledStorage(), scheduleRetry: Self.atOnce)
        store.load()
        try await wait { !store.isLoading }
        #expect(store.recipes.count == 1)

        #expect(persistence.deleteAllRecipes())
        reads.fail { _ in true }
        store.loadAfterErase()
        #expect(store.recipes.isEmpty)
        #expect(store.isLoading)
        try await wait { store.couldNotReadLibrary }

        #expect(store.couldNotReadLibrary)
        #expect(store.recipes.isEmpty)
    }

    @Test("an empty library whose reload can't be read says so, because recipes may have arrived")
    func emptyLibraryThatFailsToReloadSaysSo() async throws {
        let reads = Reads { _ in false }
        let store = RecipeStore(
            persistence: PersistenceController(inMemory: true, readRows: reads.read), storage: settledStorage(),
            scheduleRetry: Self.atOnce
        )
        store.load()
        try await wait { !store.isLoading }
        store.recipes = []

        reads.fail { _ in true }
        store.load()
        try await wait { store.couldNotReadLibrary }

        #expect(store.couldNotReadLibrary)

        // Try again is loading again, not back to the empty library it was before.
        store.load()
        #expect(store.reading == .loading)
        try await wait { store.couldNotReadLibrary }
        #expect(store.reading == .unread)
    }

    @Test("a recipe added to an unread library doesn't pass for the whole of it, and a refresh that works does")
    func addingToAnUnreadLibraryKeepsSayingSo() async throws {
        let reads = Reads { _ in true }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        let stored = makeRecipe(), added = makeRecipe(name: "Lentil Soup")
        #expect(persistence.saveRecipeModel(stored))
        let store = RecipeStore(persistence: persistence, storage: settledStorage(), scheduleRetry: Self.atOnce)
        store.load()
        try await wait { store.couldNotReadLibrary }

        #expect(store.add(added))
        #expect(store.couldNotReadLibrary)

        reads.fail { _ in false }
        _ = await store.refresh()
        try await wait { !store.isLoading }
        #expect(!store.couldNotReadLibrary)
        #expect(Set(store.recipes.map(\.id)) == [stored.id, added.id])
        #expect(store.holdsWholeLibrary)
    }

    @Test("a library is read once a load lands: loading before it and after Try again, unread when loading gives up")
    func readingFollowsTheLoad() async throws {
        let reads = Reads { _ in true }
        let persistence = PersistenceController(inMemory: true, readRows: reads.read)
        #expect(persistence.saveRecipeModel(makeRecipe()))
        let store = RecipeStore(persistence: persistence, storage: settledStorage(), scheduleRetry: Self.atOnce)
        #expect(store.reading == .loading)

        store.load()
        try await wait { store.couldNotReadLibrary }
        #expect(store.reading == .unread)
        #expect(store.add(makeRecipe(name: "Lentil Soup")))
        #expect(store.reading == .unread)

        reads.fail { _ in false }
        store.load()
        #expect(store.reading == .loading)
        try await wait { !store.isLoading }
        #expect(store.reading == .read)
    }
}
