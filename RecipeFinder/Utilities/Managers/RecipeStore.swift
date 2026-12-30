import SwiftUI

// Single source of truth for the recipe library; observing views update on any write, replacing manual onRecipeChange sync of value-type copies.
@MainActor
protocol RecipeStoring: AnyObject, Observable {
    var recipes: [RecipeModel] { get set }
    var isLoading: Bool { get }
    /// Loading gave up with no recipes to show: say so and offer `load()`, never "No recipes yet". Stays true while a
    /// recipe is added, until the library is read.
    var couldNotReadLibrary: Bool { get }
    /// `recipes` is the whole library: loaded, and no iCloud import can still add recipes to it.
    var holdsWholeLibrary: Bool { get }
    /// `recipes` without the untouched built-ins that have no picture: what Discover, Recipes, search and Plan show.
    var browsableRecipes: [RecipeModel] { get }
    /// Those built-ins, listed in Settings › Recipes without pictures (`PicturelessRecipes`).
    var picturelessRecipes: [RecipeModel] { get }
    /// Settings' *Add to my recipes*: makes a picture-less built-in the cook's own so it shows everywhere.
    @discardableResult func addToMyRecipes(_ recipe: RecipeModel) -> Bool
    /// Recipes on the cook's plan (set by the app root from `MealPlanningManaging.plannedRecipeIDs`): never hidden.
    var plannedRecipeIDs: Set<UUID> { get set }
    func load()
    /// Reset erased the stored recipes: lets go of the ones on screen before loading what replaces them.
    func loadAfterErase()
    /// Reads the library again; false when it couldn't be read, so whoever asked can say so.
    func refresh() async -> Bool
    @discardableResult func save(_ recipe: RecipeModel) -> Bool
    /// A save from the recipe editor: a built-in saved here counts as the cook's own (`PicturelessRecipes`).
    @discardableResult func saveEdit(_ recipe: RecipeModel) -> Bool
    @discardableResult func add(_ recipe: RecipeModel) -> Bool
    func delete(id: UUID)
    func sync(_ recipe: RecipeModel)
}

/// How far reading the library has got, for a screen that would otherwise call it empty.
enum LibraryReading: Equatable {
    case loading, unread, read
}

extension RecipeStoring {
    /// Unread wins over a recipe added meanwhile, which would pass for the whole library.
    var reading: LibraryReading {
        if couldNotReadLibrary { return .unread }
        return isLoading ? .loading : .read
    }
}

private struct RecipeStoreKey: EnvironmentKey {
    // SwiftUI reads environment defaults on the main actor, so assumeIsolated is safe; the app shares one instance.
    static var defaultValue: any RecipeStoring {
        MainActor.assumeIsolated { RecipeStore.shared }
    }
}

extension EnvironmentValues {
    // Injected recipe store; defaults to shared singleton, override with `.environment(\.recipeStore, fake)` in tests/previews.
    var recipeStore: any RecipeStoring {
        get { self[RecipeStoreKey.self] }
        set { self[RecipeStoreKey.self] = newValue }
    }
}

@MainActor
@Observable
final class RecipeStore: RecipeStoring {
    static let shared = RecipeStore()

    /// Settable for ephemeral in-memory adds (e.g. quick snacks) that shouldn't touch Core Data.
    var recipes: [RecipeModel] = [] {
        didSet { splitPictureless() }
    }
    private(set) var browsableRecipes: [RecipeModel] = []
    private(set) var picturelessRecipes: [RecipeModel] = []
    var plannedRecipeIDs: Set<UUID> = [] {
        didSet { if plannedRecipeIDs != oldValue { splitPictureless() } }
    }
    /// Built-ins the cook has saved from the recipe editor on this device (`saveEdit`); Reset clears them.
    /// Read by RecipeStore+LegacyBuiltIns.swift.
    @ObservationIgnored private(set) var editedSampleIDs: Set<UUID> = []
    static let editedSampleIDsKey = "editedSampleIDs"
    private(set) var isLoading = true
    private(set) var couldNotReadLibrary = false
    var holdsWholeLibrary: Bool {
        Self.holdsWholeLibrary(
            loaded: !isLoading && persistence.isStoreLoaded,
            syncing: persistence.isSyncing,
            caughtUpWithICloud: hasCaughtUpWithICloud,
            importing: isImportingFromICloud
        )
    }
    /// A load started after a successful iCloud import this launch has landed: `recipes` held what iCloud had then
    /// (owner #36 — Plan relinks plans by title only to a whole library).
    private(set) var hasCaughtUpWithICloud = false
    /// An iCloud import has started and the load after its end hasn't landed: recipes may still be on their way (an
    /// import saves in batches; a plan can land before its own recipe — both reviewers 2026-12-13).
    private(set) var isImportingFromICloud = false
    /// The load the last import's end started, and whether that import succeeded; any load from it on catches up.
    @ObservationIgnored private var catchUp: (generation: Int, succeeded: Bool)?

    // Internal so RecipeStore+RemoteImages.swift can sync photos through it.
    @ObservationIgnored let persistence: PersistenceController
    @ObservationIgnored private let imageStore: RecipeImageStore
    // Internal so RecipeStore+RemoteImages.swift can use them.
    @ObservationIgnored let imageLocalizer: RecipeImageLocalizer
    /// The launch passes' one-time flags and versions (seeding, legacy repair, dedupe, sample refresh, erased photos).
    @ObservationIgnored private let storage: LocalStore
    /// Runs the next try of a load that couldn't read the library, 0.5 s later; tests run it when they choose.
    @ObservationIgnored private let scheduleRetry: RetryScheduler
    typealias RetryScheduler = @MainActor (@escaping @MainActor () -> Void) -> Void
    /// Points plans and collections at recipes that got a new id (old id to new, `moveLegacyBuiltIns`); false when a
    /// list couldn't be read, so it has to be asked again. Tests pass their own managers.
    @ObservationIgnored let followMovedRecipes: MovedRecipesFollower
    typealias MovedRecipesFollower = @MainActor ([UUID: UUID]) -> Bool
    /// Latest queued picture download; each waits for the one before.
    @ObservationIgnored var imageLocalization: Task<Void, Never>?
    /// Web pictures already tried this launch.
    @ObservationIgnored var attemptedPictures: Set<String> = []
    /// Latest queued iCloud photo pass (`syncPhotosWithICloud`); each waits for the one before.
    @ObservationIgnored var photoSync: Task<Void, Never>?
    /// Bumped on each load so a slow earlier fetch can't overwrite a newer one's result.
    @ObservationIgnored private var loadGeneration = 0
    @ObservationIgnored private var didSeedStillGot = false
    /// This launch moved legacy built-ins; internal for RecipeStore+LegacyBuiltIns.swift.
    @ObservationIgnored var movedLegacyBuiltIns = false
    #if DEBUG
    /// `-seed-showcase` runs once per launch (`seedShowcaseIfRequested`, `ShowcaseSeed.swift`).
    @ObservationIgnored var didSeedShowcase = false
    #endif
    /// The new-bundled-recipes pass (`seedBundledAdditions`) is running or done this launch; internal for that file.
    @ObservationIgnored var bundledAdditionsChecked = false

    init(
        persistence: PersistenceController = .shared,
        imageStore: RecipeImageStore = RecipeImageStore(),
        imageLocalizer: RecipeImageLocalizer = RecipeImageLocalizer(),
        storage: LocalStore = .shared,
        scheduleRetry: @escaping RetryScheduler = { retry in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { MainActor.assumeIsolated { retry() } }
        },
        followMovedRecipes: @escaping MovedRecipesFollower = { ids in
            guard !ids.isEmpty else { return true }
            let plansFollowed = MealPlanningManager.shared.followMovedRecipes(ids)
            let collectionsFollowed = CollectionManager.shared.followMovedRecipes(ids)
            return plansFollowed && collectionsFollowed
        }
    ) {
        self.followMovedRecipes = followMovedRecipes
        self.persistence = persistence
        self.scheduleRetry = scheduleRetry
        self.storage = storage
        self.imageStore = imageStore
        self.imageLocalizer = imageLocalizer
        self.editedSampleIDs = Self.storedEditedSampleIDs(in: storage)
        // The launch load gives up after a few retries; a store opened after unlock would leave the list empty.
        persistence.whenStoreOpensLate { [weak self] in self?.load() }
    }

    /// Loads the library, seeding starter + bundled recipes on first run.
    func load() {
        // Re-read so a Reset (which clears the stored ids, then loads) starts from none.
        editedSampleIDs = Self.storedEditedSampleIDs(in: storage)
        // Unread after an empty load: until this one lands the screens show loading, not "No recipes".
        if couldNotReadLibrary { isLoading = true }
        couldNotReadLibrary = false
        loadRecipes(retryAttempt: 0)
    }

    func loadAfterErase() {
        recipes = []
        isLoading = true
        load()
    }

    /// Tries a load that couldn't read the library again, up to 5 times (`scheduleRetry`). After that the recipes on
    /// screen stay, or with none the screens say it couldn't be read.
    private func retryLoad(after attempt: Int) {
        guard attempt < 5 else {
            Self.logger.error("❌ The library couldn't be read after \(attempt) retries")
            couldNotReadLibrary = isLoading || recipes.isEmpty
            return
        }
        let generation = loadGeneration
        scheduleRetry { [weak self] in
            // A newer load has read the library meanwhile, or is seeding it; trying again would discard its result.
            guard let self, self.loadGeneration == generation else { return }
            self.loadRecipes(retryAttempt: attempt + 1)
        }
    }

    private func loadRecipes(retryAttempt: Int) {
        // Corrupted-store recovery reloads the store late, so retry — one early empty fetch shouldn't strand the user with a blank list.
        guard persistence.isStoreLoaded else { return retryLoad(after: retryAttempt) }

        // Fetch off the main thread so a large library doesn't freeze the UI.
        loadGeneration += 1
        let generation = loadGeneration
        Task {
            let read = await persistence.readLibrary()
            // A Reset during the fetch started a newer load; seeding from this one's old library would use up its flags.
            guard generation == loadGeneration else { return }
            // Seeding an unread library as if it were empty would use up the flags too.
            guard var fetched = read else { return retryLoad(after: retryAttempt) }
            let whole = Self.loadReadsWholeLibrary(
                holdsWholeLibrary: holdsWholeLibrary, generation: generation,
                catchUp: catchUp.map { ($0.generation, $0.succeeded) }
            )
            if let seeded = await seedIfNeeded(existing: fetched, storage: storage, libraryIsWhole: whole) {
                fetched = seeded
            }
            #if DEBUG
            fetched = seedUITestReimportRecipeIfRequested(into: fetched)
            fetched = seedUITestMissingAmountsRecipeIfRequested(into: fetched)
            seedUITestTonightPlanIfRequested(from: fetched)
            seedUITestStillGotIfRequested(from: fetched)
            seedUITestUseSoonIfRequested()
            fetched = seedUITestCookbookIfRequested(into: fetched)
            fetched = seedShowcaseIfRequested(into: fetched)
            #endif
            // Ignore a stale fetch superseded by a newer load.
            guard generation == loadGeneration else { return }
            // With iCloud sync on, another device's built-in recipes arrive with the same ids as this one's.
            if await persistence.mergeSyncedRecipeCopies(of: RecipeCopyMerge.repeatedIDs(in: fetched)) {
                fetched = await persistence.readLibrary() ?? fetched
            }
            // The merge runs off the main thread, so a newer load may have started meanwhile.
            guard generation == loadGeneration else { return }
            fetched = RecipeCopyMerge.oneCopyEach(fetched)
            // Repair flags first: dedupe only removes sample copies, and legacy samples lacked the flag.
            let repaired = await repairLegacySampleFlags(in: fetched)
            // Before the dedupe, which would drop a legacy copy's cooks along with it.
            let moved = await moveLegacyBuiltIns(
                in: repaired, storage: storage, isSyncing: persistence.isSyncing, libraryIsWhole: whole)
            // The passes below judge the store as it is now; a newer load's library wins.
            guard generation == loadGeneration else { return }
            let deduped = removeDuplicateCopies(from: moved)
            let refreshed = await refreshStaleSamples(in: deduped, storage: storage)
            // Decodes the bundle once, off the main thread, before the first split reads it.
            _ = await Task.detached(priority: .utility) { PicturelessRecipes.shippedWithoutArt.count }.value
            // The repair and refresh await too; a newer load's library wins.
            guard generation == loadGeneration else { return }
            #if DEBUG
            recipes = Self.libraryForUITesting(refreshed, arguments: ProcessInfo.processInfo.arguments)
            #else
            recipes = refreshed
            #endif
            isLoading = false
            couldNotReadLibrary = false
            if let catchUp, generation >= catchUp.generation {
                isImportingFromICloud = false
                if catchUp.succeeded { hasCaughtUpWithICloud = true }
                self.catchUp = nil
            }
            keepWebPictures(of: recipes)
            clearPhotosErasedElsewhere(storage: storage)
            syncPhotosWithICloud()
        }
    }

    /// One-time repair: older builds saved the bundled/starter samples without `isSampleRecipe`, so they counted
    /// as user-collected and unlocked every collection badge on the first cook. Re-flag copies matching a sample
    /// by name (never imported ones), then drop the collection badges that only those copies had earned.
    private func repairLegacySampleFlags(in library: [RecipeModel]) async -> [RecipeModel] {
        let key = "legacySampleFlagsRepaired_v1"
        guard !storage.bool(forKey: key) else { return library }
        storage.set(true, forKey: key)

        let bundled = await Task.detached(priority: .utility) { BundledRecipeCatalog.load() }.value
        let sampleNames = Set((bundled + SeedRecipeProvider.recipes).map { $0.name.nameKey })
        var repaired = library
        var fixedCount = 0
        for index in repaired.indices
        where !repaired[index].isSampleRecipe
            && repaired[index].importedFromURL == nil
            && sampleNames.contains(repaired[index].name.nameKey) {
            repaired[index].isSampleRecipe = true
            if persistence.updateRecipe(repaired[index]) {
                // The store now holds tidy tags; keep the same here so the sample refresh sees it unchanged.
                repaired[index].tags = RecipeTagList.shown(repaired[index].tags)
                fixedCount += 1
            }
        }
        let collected = repaired.filter { !$0.isSampleRecipe }.count
        BadgeManager.shared.revokeUnearnedCollectionBadges(collectedCount: collected)
        if fixedCount > 0 {
            Self.logger.info("Re-flagged \(fixedCount) legacy sample recipes; \(collected) user recipes remain")
        }
        return repaired
    }

    /// Versioned one-time pass: bundled samples and starters are seeded once, so installs keep pre-curation copies (steps parsed
    /// as ingredients, etc.). Rewrites untouched ones with today's content; edited copies are never overwritten.
    /// Internal so tests can run it with an isolated `storage` and stand-in bundle data.
    func refreshStaleSamples(
        in library: [RecipeModel],
        storage: LocalStore = .shared,
        bundle: @escaping @Sendable () -> (current: [RecipeModel], history: [RecipeModel]) = {
            (BundledRecipeCatalog.load(), BundledRecipeCatalog.loadHistory())
        }
    ) async -> [RecipeModel] {
        let key = "bundledSampleRefreshVersion"
        guard BundledRecipeCatalog.needsSampleRefresh(lastRunVersion: storage.integer(forKey: key)) else {
            return library
        }
        let refreshes = await Task.detached(priority: .utility) { () -> [RecipeModel]? in
            let data = bundle()
            guard let sources = BundledRecipeCatalog.refreshSources(
                bundled: data.current, bundledHistory: data.history
            ) else { return nil }
            return BundledRecipeCatalog.sampleUpdates(library: library, current: sources.current, history: sources.history)
        }.value
        // Bundle data missing or unreadable: leave the version unmarked so the next launch retries.
        guard let refreshes else { return library }
        // One background save; on failure keep the old copies and retry next launch. A copy changed since `library`
        // was read (an iCloud import mid-refresh) is skipped, and the version stays unmarked so the next launch
        // decides again from the copy as it is then.
        let snapshots = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard let update = await persistence.updateRecipesInBackground(refreshes, unlessChangedSince: snapshots) else {
            return library
        }
        if update.written.count == refreshes.count {
            storage.set(BundledRecipeCatalog.sampleRefreshVersion, forKey: key)
        } else {
            Self.logger.info("Skipped \(refreshes.count - update.written.count) sample recipes changed during the refresh")
        }
        // A skipped copy shows as the store holds it now, never the stale snapshot a later save would write back.
        let written = refreshes.filter { update.written.contains($0.id) }.map(Self.asStored)
        let byID = Dictionary(
            written.map { ($0.id, $0) } + update.kept.map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        guard !byID.isEmpty else { return library }
        Self.logger.info("Refreshed \(update.written.count) stale sample recipes")
        return library.map { byID[$0.id] ?? $0 }
    }

    /// One-time cleanup of duplicate sample copies (see `BackupMerge.duplicateRecipeIDs`) left by old re-seeding
    /// builds. Runs once per install so it can never touch copies made later. Goes straight to persistence rather
    /// than `delete(id:)` so image files shared with the kept copy are never removed.
    private func removeDuplicateCopies(from library: [RecipeModel]) -> [RecipeModel] {
        let key = "duplicateSampleCopiesRemoved_v1"
        guard !storage.bool(forKey: key) else { return library }
        storage.set(true, forKey: key)
        let duplicates = BackupMerge.duplicateRecipeIDs(in: library)
        guard !duplicates.isEmpty else { return library }
        for id in duplicates {
            persistence.deleteRecipe(withId: id)
        }
        Self.logger.info("Removed \(duplicates.count) duplicate recipe copies")
        return library.filter { !duplicates.contains($0.id) }
    }

    static let logger = AppLogger.logger(category: "RecipeStore")

    #if DEBUG
    /// `-ui-empty-library`: the in-memory list (`recipes`, so `browsableRecipes`) reads as empty after every load and
    /// refresh while the store keeps every recipe, so a UI test reaches the empty pickers' Add a recipe (F11) without
    /// deleting what later tests on the same simulator use. A save still shows its recipe; Siri reads the store.
    /// What a load shows: nothing under `LaunchArgument.emptyLibrary`, recipes with a picture under `.seedShowcase`,
    /// else the library as read.
    nonisolated static func libraryForUITesting(_ library: [RecipeModel], arguments: [String]) -> [RecipeModel] {
        if LaunchArgument.emptyLibrary.isPassed(in: arguments) { return [] }
        return LaunchArgument.seedShowcase.isPassed(in: arguments) ? ShowcaseSeed.withPictures(library) : library
    }

    /// UI-test hook (`-seed-reimport-recipe`): one recipe that kept its original text, named to sort first, so the
    /// Screenshots workflow can capture the "Re-import from original" menu. Idempotent via a fixed id.
    private func seedUITestReimportRecipeIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard LaunchArgument.seedReimportRecipe.isPassed(),
              let id = UUID(uuidString: "5EED0000-0000-4000-8000-00000000A001"),
              !library.contains(where: { $0.id == id }) else { return library }
        let recipe = Self.uiTestSoup(id: id)
        guard persistence.saveRecipeModel(recipe) else { return library }
        return library + [recipe]
    }

    /// The recipe `-seed-reimport-recipe` adds. It stays on the simulator and sorts first in the meal picker, so it can
    /// be the only meal a later test finds planned.
    nonisolated static func uiTestSoup(id: UUID) -> RecipeModel {
        let original = "1-Pot Tomato Soup\nIngredients\n4 tomatoes\n1 onion\n500 ml stock\nMethod\nSoften the onion.\nAdd tomatoes and stock, simmer 20 minutes, blend."
        return RecipeModel(
            id: id, name: "1-Pot Tomato Soup", category: "Main", difficulty: "Basic",
            prepTime: "5 minutes", cookingTime: "25 minutes", baseServings: 2,
            ingredients: [
                Ingredient(baseQuantity: 4, unit: "", name: "tomatoes"),
                Ingredient(baseQuantity: 1, unit: "", name: "onion"),
                Ingredient(baseQuantity: 500, unit: "ml", name: "stock")
            ],
            prePrepInstructions: [], instructions: ["Soften the onion."], notes: "",
            sourceText: original
        )
    }

    /// UI-test hook (`-seed-missing-amounts-recipe`): a recipe whose ingredients mostly lack amounts, named to sort
    /// first, so Screenshots can capture the "Estimate amounts" review sheet. Idempotent via a fixed id.
    private func seedUITestMissingAmountsRecipeIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard LaunchArgument.seedMissingAmountsRecipe.isPassed(),
              let id = UUID(uuidString: "5EED0000-0000-4000-8000-00000000A002"),
              !library.contains(where: { $0.id == id }) else { return library }
        let recipe = RecipeModel(
            id: id, name: "1-Bowl Banana Bread", category: "Dessert", difficulty: "Basic",
            prepTime: "10 minutes", cookingTime: "50 minutes", baseServings: 8,
            ingredients: ["ripe bananas", "plain flour", "light brown sugar", "butter, melted"].map {
                Ingredient(baseQuantity: 0, unit: "", name: $0)
            } + [Ingredient(baseQuantity: 1, unit: "tsp", name: "baking soda")],
            prePrepInstructions: [], instructions: ["Mash the bananas.", "Stir everything together.", "Bake 50 minutes."],
            notes: ""
        )
        guard persistence.saveRecipeModel(recipe) else { return library }
        return library + [recipe]
    }

    /// UI-test hook (`-seed-tonight-plan`): plans tonight's dinner (first bundled recipe by name) so Screenshots can
    /// capture Discover's "Tonight: X · Cook" line. Leaves an existing dinner plan alone. Picks from the bundled
    /// recipes, so a seeded recipe another test added ("1-Bowl Banana Bread") never becomes tonight's dinner.
    private func seedUITestTonightPlanIfRequested(from library: [RecipeModel]) {
        let planner = MealPlanningManager.shared
        guard LaunchArgument.seedTonightPlan.isPassed() else { return }
        let now = Date()
        let sorted = library.filter(\.isSampleRecipe).sorted { $0.name < $1.name }
        // Not one cooked today (an earlier UI test on the shard may have): that plan would count as cooked, and Today
        // wouldn't lead with it.
        let uncooked = sorted.first { !Calendar.current.isDate($0.lastCookedAt ?? .distantPast, inSameDayAs: now) }
        if planner.mealPlan(for: now, mealTime: .dinner) == nil, let recipe = uncooked {
            planner.addMealPlan(MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: now, mealTime: .dinner))
        }
    }

    /// UI-test hook (`-seed-still-got`): the first perishable (keeps under three weeks) the next week's plan needs goes
    /// At home three weeks ago, so Groceries asks "Still got the …?". Replaced once per launch (not per reload, which would re-ask mid-test) so
    /// the answer from the last run doesn't stick.
    private func seedUITestStillGotIfRequested(from library: [RecipeModel]) {
        guard LaunchArgument.seedStillGot.isPassed(), !didSeedStillGot else { return }
        let kitchen = KitchenInventoryManager.shared
        let summary = MealPlanningManager.shared.weekShoppingSummary(forWeekStarting: Date(), recipes: library)
        guard let need = Self.stillGotNeed(in: summary, inventoryNames: kitchen.inventoryItems.map(\.name)),
              let longAgo = Calendar.current.date(byAdding: .day, value: -21, to: Date()) else { return }
        didSeedStillGot = true
        for stale in kitchen.items where stale.name.nameKey == need.name.nameKey { kitchen.removeItem(stale) }
        kitchen.merge(items: [KitchenItem(name: need.name, category: CategoryClassifier.normalizedCategory(nil, for: need.name),
                                          dateAdded: longAgo)],
                      inventory: [])
    }

    /// The food `-seed-still-got` puts At home: the plan's first that keeps under three weeks and isn't tracked.
    static func stillGotNeed(in summary: WeekShoppingSummary, inventoryNames: [String]) -> WeekShoppingSummary.Item? {
        summary.items.first { need in
            (ShelfLife.shared.days(name: need.name, category: CategoryClassifier.normalizedCategory(nil, for: need.name)) ?? .max) < 21
                && !inventoryNames.contains { $0.nameKey == need.name.nameKey }
        }
    }

    /// UI-test hook (`-seed-use-soon`): spinach going off today and lemons in three days, plus coriander At home three
    /// weeks (past its two-week estimate, so At home asks "still good?"), so Screenshots can
    /// capture Today's "Use it up" nudge (going off today outranks a prep-ahead plan an earlier test left for tomorrow). The bundled recipes use both. Replaced each launch so a reused simulator
    /// never keeps yesterday's dates.
    private func seedUITestUseSoonIfRequested() {
        guard LaunchArgument.seedUseSoon.isPassed() else { return }
        let kitchen = KitchenInventoryManager.shared
        for (name, days) in [("Spinach", 0), ("Lemons", 3)] {
            for stale in kitchen.inventoryItems where stale.name == name { kitchen.removeInventoryItem(stale) }
            guard let expiry = Calendar.current.date(byAdding: .day, value: days, to: Date()) else { continue }
            kitchen.addInventoryItem(KitchenInventoryModel(
                name: name, category: .produce, quantity: 1, unit: "", storageLocation: .fridge, expiryDate: expiry
            ))
        }
        for stale in kitchen.items where stale.name.nameKey == "coriander" { kitchen.removeItem(stale) }
        guard let longAgo = Calendar.current.date(byAdding: .day, value: -21, to: Date()) else { return }
        kitchen.merge(items: [KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)],
                      inventory: [])
    }

    /// UI-test hook (`-seed-cookbook`): marks the first five recipes by name cooked on different days with stars, so Screenshots can
    /// capture My Cookbook with many pages. Recipes already cooked keep their history.
    private func seedUITestCookbookIfRequested(into library: [RecipeModel]) -> [RecipeModel] {
        guard LaunchArgument.seedCookbook.isPassed() else { return library }
        // The same five (first by name) every launch, so repeated loads never add more pages.
        // Not yet merged: synced copies can share an id, so keep the first rather than trap.
        let picks = Dictionary(library.sorted { $0.name < $1.name }.prefix(5).enumerated().map { ($1.id, $0 + 1) },
                               uniquingKeysWith: { first, _ in first })
        var seededCooks: [Date] = []
        let seeded = library.map { recipe in
            guard recipe.lastCookedAt == nil, let rank = picks[recipe.id],
                  let cookedAt = Calendar.current.date(byAdding: .day, value: -rank * 3, to: Date()) else { return recipe }
            var cooked = recipe
            cooked.cookCount = rank
            cooked.lastCookedAt = cookedAt
            cooked.rating = 6 - rank
            guard persistence.saveRecipeModel(cooked, includingCookHistory: true) else { return recipe }
            // One log entry per cook (the latest on `lastCookedAt`, earlier ones a week apart).
            seededCooks += (0..<rank).compactMap { Calendar.current.date(byAdding: .day, value: -7 * $0, to: cookedAt) }
            return cooked
        }
        // The cook log too, so the streak and cook counts agree with the pages.
        CookingStreakManager.shared.merge(cookDates: seededCooks)
        return seeded
    }
    #endif

    /// One-time seeding: starters for an empty library, plus the bundled collection (once, even for existing
    /// libraries that hold none of it); after that, bundled recipes added since (`seedBundledAdditions`).
    /// Returns the refetched library, or nil if nothing was seeded.
    /// Flags are set before awaiting so a concurrent load doesn't seed twice, and reset if the save fails so the
    /// next launch retries instead of stranding the user with an empty library.
    /// Internal so tests can run it with an isolated `storage`, a stand-in sync state and stand-in bundled recipes.
    func seedIfNeeded(
        existing: [RecipeModel],
        storage: LocalStore = .shared,
        isSyncing: Bool? = nil,
        hasICloudAccount: @escaping @Sendable () async -> Bool? = { await CloudSyncStore.hasICloudAccount() },
        libraryIsWhole: Bool? = nil,
        bundled: @escaping @Sendable () -> [RecipeModel] = { BundledRecipeCatalog.load() }
    ) async -> [RecipeModel]? {
        let startersKey = "seedRecipesLoaded"
        let bundledKey = "bundledRecipesSeeded_v1"
        // The flags belong to the store file the seeds went into: a fresh file (recovery moved an unreadable store
        // aside) is empty again and seeds again. Installs from before this key adopt the open file as theirs, so
        // recipes the cook deleted don't come back with the update. With sync on and an iCloud account, iCloud
        // refills a fresh file — seeding fixed ids there would export recipes the cook deleted back to every
        // device. Signed out, nothing refills it, so it seeds; while CloudKit can't say, it waits a launch.
        let fileKey = "seededStoreFileID"
        var reseed = false
        if let file = persistence.storeFileID {
            let recorded = storage.string(forKey: fileKey)
            var adopt = recorded != file
            if let recorded, recorded != file {
                if !(isSyncing ?? persistence.isSyncing) {
                    reseed = true
                } else {
                    let account = await hasICloudAccount()
                    // A load that ran during the wait may have adopted this file and seeded it already.
                    guard storage.string(forKey: fileKey) == recorded else { return nil }
                    switch account {
                    case false?: reseed = true
                    case true?: break
                    case nil: adopt = false
                    }
                }
            }
            if adopt { storage.set(file, forKey: fileKey) }
        }
        if storage.bool(forKey: Self.seedInFullKey) {
            reseed = true
            storage.removeObject(forKey: Self.seedInFullKey)
        }
        if reseed {
            storage.set(false, forKey: startersKey)
            storage.set(false, forKey: bundledKey)
            storage.removeObject(forKey: Self.offeredBundledIDsKey)
        }
        // The offer record is only written after a seed, so it stands in for a flag that was lost; seeding again
        // would bring back every built-in the cook deleted.
        if !storage.bool(forKey: startersKey) || !storage.bool(forKey: bundledKey),
           Self.offeredBundledIDs(in: storage) != nil {
            Self.logger.info("A seed flag is missing but the offer record is there; not seeding again")
            storage.set(true, forKey: startersKey)
            storage.set(true, forKey: bundledKey)
        }
        let seedStarters = existing.isEmpty && !storage.bool(forKey: startersKey)
        let seedBundled = !storage.bool(forKey: bundledKey)
        guard seedStarters || seedBundled else {
            return await seedBundledAdditions(
                existing: existing, storage: storage, isSyncing: isSyncing ?? persistence.isSyncing,
                libraryIsWhole: libraryIsWhole ?? holdsWholeLibrary, hasICloudAccount: hasICloudAccount, bundled: bundled
            )
        }
        if seedStarters { storage.set(true, forKey: startersKey) }
        if seedBundled {
            storage.set(true, forKey: bundledKey)
            // This seed offers the whole bundle; a load during it must not run the additions pass with no record yet.
            bundledAdditionsChecked = true
        }

        var toSeed = seedStarters ? SeedRecipeProvider.recipes : []
        var catalogIDs: Set<UUID> = []
        if seedBundled {
            // Decode the bundled JSON off the main actor — it's a few hundred recipes.
            let catalog = await Task.detached(priority: .userInitiated) { bundled() }.value
            let existingIDs = Set(existing.map(\.id))
            catalogIDs = Set(catalog.map(\.id))
            // Flag and record both lost: a library already holding a bundled recipe was seeded before, so the missing ones
            // were deleted. The additions pass still offers the 20 breakfasts of 14 Dec 2026. A recovered file or a
            // Reset seeds in full.
            if !reseed, !existingIDs.isDisjoint(with: catalogIDs) {
                Self.logger.info("Seed records missing but the library holds bundled recipes; not seeding again")
                storage.set(true, forKey: startersKey)
                bundledAdditionsChecked = false
                return await seedBundledAdditions(
                    existing: existing, storage: storage, isSyncing: isSyncing ?? persistence.isSyncing,
                    libraryIsWhole: libraryIsWhole ?? holdsWholeLibrary, hasICloudAccount: hasICloudAccount, bundled: bundled
                )
            }
            toSeed += catalog.filter { !existingIDs.contains($0.id) }
        }
        guard !toSeed.isEmpty else {
            if !catalogIDs.isEmpty { Self.recordOfferedBundledIDs(catalogIDs, in: storage) }
            return nil
        }
        guard await persistence.seedRecipes(toSeed) else {
            if seedStarters { storage.set(false, forKey: startersKey) }
            if seedBundled {
                storage.set(false, forKey: bundledKey)
                bundledAdditionsChecked = false
            }
            // The retry offers the whole bundle too, even if iCloud has brought back a bundled recipe by then.
            if reseed { Self.requestFullSeed(in: storage) }
            return nil
        }
        if !catalogIDs.isEmpty { Self.recordOfferedBundledIDs(catalogIDs, in: storage) }
        return await library(existing, adding: toSeed)
    }

    /// The library just after `seeded` was saved; when it can't be read back, what it must hold now.
    func library(_ existing: [RecipeModel], adding seeded: [RecipeModel]) async -> [RecipeModel] {
        await persistence.readLibrary() ?? existing + seeded.map(Self.asStored)
    }

    /// With sync off the store is the whole library; with it on, only once a load after a successful iCloud import
    /// has landed and no import has started since.
    nonisolated static func holdsWholeLibrary(
        loaded: Bool, syncing: Bool, caughtUpWithICloud: Bool, importing: Bool
    ) -> Bool {
        loaded && (!syncing || (caughtUpWithICloud && !importing))
    }

    /// Whether load `generation` reads the whole library: already caught up, or started by (or after) a successful
    /// import's end with no import since (`iCloudImport` clears `catchUp` when one starts). `holdsWholeLibrary` only
    /// turns true once that load lands, too late for the passes inside it.
    nonisolated static func loadReadsWholeLibrary(
        holdsWholeLibrary: Bool, generation: Int, catchUp: (generation: Int, succeeded: Bool)?
    ) -> Bool {
        holdsWholeLibrary || catchUp.map { $0.succeeded && generation >= $0.generation } ?? false
    }

    /// An import started: the library may be partial until it ends. Ended: reload so `recipes` has all it brought;
    /// the library counts as whole once that load lands (and, the first time, only after a successful import).
    func iCloudImport(_ phase: ICloudImportPhase) {
        switch phase {
        case .started:
            isImportingFromICloud = true
            catchUp = nil
        case .ended(let succeeded):
            guard persistence.isStoreLoaded else { return }
            load()
            catchUp = (loadGeneration, succeeded)
        }
    }

    /// Awaitable reload from the store (pull to refresh, `refreshesLibrary()`). A failed read keeps the
    /// recipes on screen.
    func refresh() async -> Bool {
        #if DEBUG
        if LaunchArgument.failedRefresh.isPassed() { return false }
        #endif
        guard let fetched = await persistence.readLibrary() else { return false }
        #if DEBUG
        recipes = Self.libraryForUITesting(fetched, arguments: ProcessInfo.processInfo.arguments)
        #else
        recipes = fetched
        #endif
        // Readable again: the launch passes the failed load never reached are still due.
        if couldNotReadLibrary { load() }
        return true
    }

    /// Persists a change and upserts it into the in-memory library so observers update; returns false (state untouched) on failure.
    /// Servings chosen on the recipe's page stay there: saved, a photo taken while cooking for 8 would make every
    /// collection and plan buy for 8 from then on.
    @discardableResult
    func save(_ recipe: RecipeModel) -> Bool {
        persist(keepingSavedServings(recipe))
    }

    private func keepingSavedServings(_ recipe: RecipeModel) -> RecipeModel {
        recipes.first { $0.id == recipe.id }.map { recipe.keepingServings(of: $0) } ?? recipe
    }

    private func persist(_ recipe: RecipeModel) -> Bool {
        guard persistence.saveRecipeModel(recipe) else { return false }
        let recipe = Self.asStored(recipe)
        let before = recipes.first { $0.id == recipe.id }
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes[index] = recipe
        } else {
            recipes.append(recipe)
        }
        keepWebPictures(of: [recipe])
        syncPhotosWithICloud(removing: RecipePhotoSync.removedPaths(before: before, after: recipe, library: recipes))
        return true
    }

    /// `recipe` as a save stores it (tags tidied, one per name), so the in-memory library matches the store.
    private static func asStored(_ recipe: RecipeModel) -> RecipeModel {
        var stored = recipe
        stored.tags = RecipeTagList.shown(recipe.tags)
        return stored
    }

    /// Persists a new recipe and appends it. Returns false on failure.
    @discardableResult
    func add(_ recipe: RecipeModel) -> Bool {
        save(recipe)
    }

    func delete(id: UUID) {
        // Clean up owned image files so deleting a recipe doesn't leak orphaned hero/gallery photos on disk.
        let deleted = recipes.first { $0.id == id }
        if let recipe = deleted {
            if let hero = recipe.imageName { imageStore.deleteIfLocal(hero) }
            recipe.photoNames.forEach { imageStore.deleteIfLocal($0) }
            removeKeptPicture(of: recipe)
        }
        recipes.removeAll { $0.id == id }
        persistence.deleteRecipe(withId: id)
        syncPhotosWithICloud(removing: RecipePhotoSync.removedPaths(before: deleted, after: nil, library: recipes))
    }

    func saveEdit(_ recipe: RecipeModel) -> Bool {
        // The editor saves at the recipe's own servings, which clears a scale an older build saved with a photo.
        let isScaled = recipe.currentServings != recipe.baseServings
        guard persist(isScaled ? keepingSavedServings(recipe) : recipe) else { return false }
        if recipe.isSampleRecipe { recordEdited([recipe.id], in: storage) }
        return true
    }

    /// Remembers built-ins whose text is the cook's own.
    func recordEdited(_ ids: [UUID], in storage: LocalStore) {
        guard !editedSampleIDs.isSuperset(of: ids) else { return }
        editedSampleIDs.formUnion(ids)
        Self.recordEditedSampleIDs(ids, in: storage)
        splitPictureless()
    }

    /// Adds to the stored ids alone; a store already loaded reads them at its next `load()`.
    static func recordEditedSampleIDs(_ ids: [UUID], in storage: LocalStore) {
        let recorded = storedEditedSampleIDs(in: storage).union(ids)
        storage.setEncodable(recorded.sorted { $0.uuidString < $1.uuidString }, forKey: editedSampleIDsKey)
    }

    private static func storedEditedSampleIDs(in storage: LocalStore) -> Set<UUID> {
        Set(storage.decodable([UUID].self, forKey: editedSampleIDsKey) ?? [])
    }

    func addToMyRecipes(_ recipe: RecipeModel) -> Bool {
        save(PicturelessRecipes.addedToMyRecipes(recipe))
    }

    private func splitPictureless() {
        let split = PicturelessRecipes.split(
            recipes, withoutArt: PicturelessRecipes.shippedWithoutArt, planned: plannedRecipeIDs, edited: editedSampleIDs)
        browsableRecipes = split.shown
        picturelessRecipes = split.hidden.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Upserts an already-persisted recipe into the in-memory library without re-writing — for ops (recordCook/updateRating) that persist via their own path but still need the observable array synced.
    /// Those paths don't write servings, so the library keeps the ones it has.
    func sync(_ recipe: RecipeModel) {
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes[index] = recipe.keepingServings(of: recipes[index])
        }
    }
}
