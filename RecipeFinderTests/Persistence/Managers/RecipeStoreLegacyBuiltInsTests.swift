import Foundation
import Testing
@testable import RecipeFinder

/// Built-ins seeded before 3 Nov 2026 under random ids move to their bundled ids (owner #47): they get their picture
/// or hide, take today's text, and keep what the cook did to them, their plans and their collections.
@MainActor
@Suite("RecipeStore legacy built-ins")
struct RecipeStoreLegacyBuiltInsTests {

    /// One install: its own database, defaults, planner and collections.
    @MainActor private struct Install {
        let persistence = PersistenceController(inMemory: true)
        let storage = LocalStore(userDefaults: InMemoryDefaults())
        let plans: MealPlanningManager
        let collections: CollectionManager

        init(plans planned: [MealPlanModel] = [], collections grouped: [RecipeCollection] = []) {
            plans = TestManagers.mealPlanning(storage: storage, mealPlanStore: InMemoryMealPlanStore(planned))
            collections = CollectionManager(storage: storage, collectionStore: InMemoryCollectionStore(grouped))
        }

        func store() -> RecipeStore {
            RecipeStore(persistence: persistence, storage: storage, followMovedRecipes: { [plans, collections] ids in
                let plansFollowed = plans.followMovedRecipes(ids)
                return collections.followMovedRecipes(ids) && plansFollowed
            })
        }
    }

    private static let lastMonth = Date().addingTimeInterval(-30 * 86_400)
    private static let nextMonth = Date().addingTimeInterval(30 * 86_400)

    nonisolated private static let curry = TestFixtures.recipe(
        name: "Chickpea Curry", ingredients: TestFixtures.ingredients(["chickpeas"]), instructions: ["Simmer gently."],
        isSampleRecipe: true)
    nonisolated private static let earlierCurry = TestFixtures.recipe(
        id: curry.id, name: "Mum's Chickpea Curry", ingredients: TestFixtures.ingredients(["chickpeas"]),
        instructions: ["Cook it."], isSampleRecipe: true)

    /// The fingerprints of what `legacy(_:)` makes, so the pass knows its text.
    nonisolated private static let seeded = Set(["Chickpea Curry", "mum's  chickpea curry", "Mum's Chickpea Curry"].map {
        LegacySeedText.fingerprint(of: TestFixtures.recipe(
            name: $0, ingredients: TestFixtures.ingredients(["tin of chickpeas"]), instructions: ["Old method."]))
    })

    /// A copy as the old seeding left it: a shipped name, old text and a random id.
    private func legacy(_ name: String = curry.name, cooks: Int = 0, last: Date? = nil) -> RecipeModel {
        TestFixtures.recipe(
            name: name, ingredients: TestFixtures.ingredients(["tin of chickpeas"]), instructions: ["Old method."],
            isSampleRecipe: true, cookCount: cooks, lastCookedAt: last)
    }

    /// Runs the pass on what `install` holds, with `curry` as the whole bundle.
    @discardableResult
    private func move(
        _ store: RecipeStore, _ install: Install, isSyncing: Bool = false, whole: Bool = true, account: Bool? = true
    ) async -> [RecipeModel] {
        await store.moveLegacyBuiltIns(
            in: await install.persistence.fetchRecipesAsync(), storage: install.storage, isSyncing: isSyncing,
            libraryIsWhole: whole, hasICloudAccount: { account },
            current: { [Self.curry] }, history: { [Self.earlierCurry] }, seeded: { Self.seeded })
    }

    private func isDone(_ install: Install) -> Bool {
        install.storage.bool(forKey: RecipeStore.legacyBuiltInsMovedKey)
    }

    // MARK: - What a copy becomes

    @Test("an untouched copy becomes the bundled recipe with today's text", arguments: ["Chickpea Curry", "mum's  chickpea curry"])
    func untouchedCopyBecomesTheBundledRecipe(name: String) async throws {
        let install = Install()
        #expect(await install.persistence.seedRecipes([legacy(name)]))

        let library = await move(install.store(), install)

        #expect(library.map(\.id) == [Self.curry.id])
        let stored = await install.persistence.fetchRecipesAsync()
        #expect(stored.map(\.id) == [Self.curry.id])
        #expect(stored.first?.name == Self.curry.name)
        #expect(stored.first?.instructions == ["Simmer gently."])
        #expect(isDone(install))
    }

    @Test("what the cook did to two copies and the bundled recipe is folded into one")
    func copiesFoldTogether() async throws {
        let install = Install()
        let older = Date(timeIntervalSince1970: 1_790_000_000)
        let newer = Date(timeIntervalSince1970: 1_795_000_000)
        var bundled = Self.curry
        bundled.cookCount = 1
        bundled.lastCookedAt = older
        bundled.imageName = "RecipeImages/bundled.jpg"
        var first = legacy(cooks: 2, last: newer)
        first.rating = 4
        first.tags = ["Weeknight"]
        first.photoNames = ["RecipeImages/first_g1.jpg"]
        first.imageName = "RecipeImages/first.jpg"
        var second = legacy(cooks: 3)
        second.isFavorite = true
        second.tags = ["weeknight", "Cheap"]
        #expect(await install.persistence.seedRecipes([bundled, first, second]))

        await move(install.store(), install)

        let stored = await install.persistence.fetchRecipesAsync()
        #expect(stored.count == 1)
        let recipe = try #require(stored.first)
        #expect(recipe.id == Self.curry.id)
        #expect(recipe.cookCount == 6)
        #expect(recipe.lastCookedAt == newer)
        #expect(recipe.rating == 4)
        #expect(recipe.isFavorite)
        #expect(Set(recipe.tags.map(\.nameKey)) == ["weeknight", "cheap"])
        #expect(recipe.tags.count == 2)
        #expect(recipe.imageName == "RecipeImages/bundled.jpg")
        // The copy's own hero stays with the recipe rather than leaving with the copy.
        #expect(recipe.photoNames == ["RecipeImages/first_g1.jpg", "RecipeImages/first.jpg"])
    }

    @Test("cooks another device already folded in aren't counted twice, and a recipe the cook added stays theirs")
    func foldedCooksCountOnce() async throws {
        let install = Install()
        let cooked = Date(timeIntervalSince1970: 1_795_000_000)
        var bundled = Self.curry
        bundled.cookCount = 5
        bundled.lastCookedAt = cooked
        bundled.isSampleRecipe = false
        // A restored backup holds the same cook without its fraction of a second.
        #expect(await install.persistence.seedRecipes([bundled, legacy(cooks: 2, last: cooked.addingTimeInterval(0.6))]))

        await move(install.store(), install)

        let stored = await install.persistence.fetchRecipesAsync()
        #expect(stored.map(\.cookCount) == [5])
        #expect(stored.first?.isSampleRecipe == false)
    }

    @Test("the cook's hero photo is kept, a web picture isn't")
    func heroOfTheCookIsKept() async throws {
        for (hero, kept) in [("RecipeImages/mine.jpg", "RecipeImages/mine.jpg"), ("https://example.com/a.jpg", "")] {
            let install = Install()
            var copy = legacy()
            copy.imageName = hero
            #expect(await install.persistence.seedRecipes([copy]))
            await move(install.store(), install)
            #expect(await install.persistence.fetchRecipesAsync().first?.imageName ?? "" == kept)
        }
    }

    @Test("a copy edited in the recipe editor keeps its text under the bundled id, even beside the bundled recipe")
    func editedCopyKeepsItsText() async throws {
        let install = Install()
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([Self.curry, copy]))
        install.storage.setEncodable([copy.id], forKey: RecipeStore.editedSampleIDsKey)

        await move(install.store(), install)

        let stored = await install.persistence.fetchRecipesAsync()
        #expect(stored.map(\.id) == [Self.curry.id])
        #expect(stored.first?.instructions == ["Old method."])
        #expect(install.storage.decodable([UUID].self, forKey: RecipeStore.editedSampleIDsKey)?.contains(Self.curry.id) == true)
    }

    @Test("when the bundled recipe was edited too, the edited copy stays, so neither edit is lost")
    func twoEditsBothStay() async throws {
        let install = Install()
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([Self.curry, copy]))
        install.storage.setEncodable([copy.id, Self.curry.id], forKey: RecipeStore.editedSampleIDsKey)

        await move(install.store(), install)

        let stored = await install.persistence.fetchRecipesAsync()
        #expect(Set(stored.map(\.id)) == [Self.curry.id, copy.id])
        #expect(stored.first { $0.id == copy.id }?.instructions == ["Old method."])
    }

    @Test("text changed before edits were recorded, or on another device, stays under the bundled id")
    func unrecordedEditKeepsItsText() async throws {
        for withBundled in [false, true] {
            let install = Install()
            let copy = TestFixtures.recipe(
                name: Self.curry.name, ingredients: TestFixtures.ingredients(["tin of chickpeas"]),
                instructions: ["Old method.", "Add my chutney."], isSampleRecipe: true)
            #expect(await install.persistence.seedRecipes(withBundled ? [Self.curry, copy] : [copy]))

            await move(install.store(), install)

            let stored = await install.persistence.fetchRecipesAsync()
            #expect(stored.map(\.id) == [Self.curry.id])
            #expect(stored.first?.instructions == ["Old method.", "Add my chutney."])
            // Counted as edited, so it still shows when the bundled recipe has no picture.
            #expect(install.storage.decodable([UUID].self, forKey: RecipeStore.editedSampleIDsKey) == [Self.curry.id])
        }
    }

    @Test("a diet flag or an ingredient group the cook added makes the text theirs")
    func dietFlagOrGroupIsAnEdit() {
        let untouched = legacy()
        var flagged = untouched
        flagged.dietaryInfo.isVegan = true
        var grouped = untouched
        grouped.ingredients = untouched.ingredients.map {
            Ingredient(baseQuantity: $0.baseQuantity, unit: $0.unit, name: $0.writtenName, section: "For the sauce")
        }
        #expect(LegacySeedText.isUntouched(untouched, seeded: Self.seeded))
        #expect(!LegacySeedText.isUntouched(flagged, seeded: Self.seeded))
        #expect(!LegacySeedText.isUntouched(grouped, seeded: Self.seeded))
    }

    @Test("a copy the old repair never flagged moves while its text is untouched")
    func unflaggedCopyMoves() async throws {
        let install = Install()
        var copy = legacy(Self.earlierCurry.name, cooks: 2)
        copy.isSampleRecipe = false
        #expect(await install.persistence.seedRecipes([copy]))

        await move(install.store(), install)

        let stored = await install.persistence.fetchRecipesAsync()
        #expect(stored.map(\.id) == [Self.curry.id])
        #expect(stored.first?.isSampleRecipe == true)
        #expect(stored.first?.cookCount == 2)
        #expect(stored.first?.instructions == ["Simmer gently."])
    }

    @Test("a name never shipped, and the cook's own recipe of a shipped name, stay untouched")
    func otherRecipesStay() async throws {
        let install = Install()
        let garbled = legacy("Ingredients 2 tins")
        let own = TestFixtures.recipe(name: Self.curry.name, instructions: ["My way."])
        #expect(await install.persistence.seedRecipes([garbled, own]))
        let before = await install.persistence.fetchRecipesAsync()

        await move(install.store(), install)

        #expect(await install.persistence.fetchRecipesAsync() == before)
        #expect(isDone(install))
    }

    // MARK: - What points at it

    @Test("plans past and to come, collections and a Plan my week pass follow the recipe")
    func referencesFollow() async throws {
        let copy = legacy()
        let other = UUID()
        let install = Install(
            plans: [
                MealPlanModel(recipeId: copy.id, recipeName: copy.name, date: Self.lastMonth, mealTime: .dinner),
                MealPlanModel(recipeId: copy.id, recipeName: copy.name, date: Self.nextMonth, mealTime: .lunch),
                MealPlanModel(recipeId: other, recipeName: "Own", date: Self.nextMonth, mealTime: .dinner)
            ],
            collections: [
                RecipeCollection(name: "Both", recipeIDs: [other, copy.id, Self.curry.id]),
                RecipeCollection(name: "Neither", recipeIDs: [other])
            ])
        install.plans.rememberPassedDinner(copy.id)
        #expect(await install.persistence.seedRecipes([copy]))

        await move(install.store(), install)

        #expect(install.plans.mealPlans.map(\.recipeId) == [Self.curry.id, Self.curry.id, other])
        #expect(install.collections.collections.map(\.recipeIDs) == [[other, Self.curry.id], [other]])
        #expect(install.plans.recentlyPassedDinners() == [Self.curry.id])
        #expect(isDone(install))
    }

    @Test("closed after the recipes moved but before the plans did, the next launch finishes")
    func nextLaunchFinishesThePlans() async throws {
        let gone = UUID()
        let install = Install(plans: [
            MealPlanModel(recipeId: gone, recipeName: "Chickpea Curry", date: Self.nextMonth, mealTime: .dinner)
        ])
        #expect(await install.persistence.seedRecipes([Self.curry]))
        RecipeStore.recordMovedRecipeIDs([gone: Self.curry.id], in: install.storage)

        await move(install.store(), install)

        #expect(install.plans.mealPlans.map(\.recipeId) == [Self.curry.id])
        #expect(isDone(install))
    }

    @Test("while plans or collections can't be read, the pass stays due and remembers which ids moved")
    func unreadablePlansKeepThePassDue() async throws {
        let install = Install()
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([copy]))
        let unreadable = RecipeStore(persistence: install.persistence, storage: install.storage, followMovedRecipes: { _ in false })

        await move(unreadable, install)

        #expect(!isDone(install))
        #expect(RecipeStore.movedRecipeIDs(in: install.storage) == [copy.id: Self.curry.id])
    }

    // MARK: - When it runs

    @Test("a second run changes nothing")
    func secondRunChangesNothing() async throws {
        let install = Install()
        #expect(await install.persistence.seedRecipes([legacy(cooks: 2), legacy(cooks: 1)]))
        await move(install.store(), install)
        let once = await install.persistence.fetchRecipesAsync()
        // Even unmarked, as after a failed save.
        install.storage.set(false, forKey: RecipeStore.legacyBuiltInsMovedKey)

        await move(install.store(), install)

        #expect(await install.persistence.fetchRecipesAsync() == once)
        #expect(once.map(\.cookCount) == [3])
        #expect(isDone(install))
    }

    @Test("with iCloud sync on it waits for the whole library, unless no account will bring it")
    func syncingWaitsForTheWholeLibrary() async throws {
        let install = Install()
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([copy]))

        await move(install.store(), install, isSyncing: true, whole: false, account: true)
        #expect(await install.persistence.fetchRecipesAsync().map(\.id) == [copy.id])
        await move(install.store(), install, isSyncing: true, whole: false, account: nil)
        #expect(await install.persistence.fetchRecipesAsync().map(\.id) == [copy.id])
        #expect(!isDone(install))

        await move(install.store(), install, isSyncing: true, whole: false, account: false)
        #expect(await install.persistence.fetchRecipesAsync().map(\.id) == [Self.curry.id])
    }

    @Test("while recipes are on screen the pass waits, and the next launch runs it")
    func waitsWhileRecipesAreOnScreen() async throws {
        let install = Install()
        #expect(await install.persistence.seedRecipes([TestFixtures.recipe(name: "Own")]))
        install.storage.set(true, forKey: RecipeStore.legacyBuiltInsMovedKey)
        let open = try await launch(install)
        install.storage.set(false, forKey: RecipeStore.legacyBuiltInsMovedKey)
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([copy]))

        await move(open, install, isSyncing: true, whole: true)
        let waiting = Set(await install.persistence.fetchRecipesAsync().map(\.id))
        #expect(waiting.contains(copy.id))

        await move(install.store(), install, isSyncing: true, whole: false)
        let ids = Set(await install.persistence.fetchRecipesAsync().map(\.id))
        #expect(ids.contains(Self.curry.id) && !ids.contains(copy.id))
    }

    @Test("a collection arriving after the pass with an old id follows it on the next load")
    func lateCollectionFollows() async throws {
        let install = Install()
        let copy = legacy()
        #expect(await install.persistence.seedRecipes([copy]))
        await move(install.store(), install)
        install.collections.merge([RecipeCollection(name: "From the iPad", recipeIDs: [copy.id])])

        await move(install.store(), install)

        #expect(install.collections.collections.map(\.recipeIDs) == [[Self.curry.id]])
    }

    @Test("a copy cooked since the library was read is left for the next launch, cooks and all")
    func copyChangedMeanwhileWaits() async throws {
        let install = Install()
        let copy = legacy(cooks: 1)
        #expect(await install.persistence.seedRecipes([copy]))
        let read = await install.persistence.fetchRecipesAsync()
        await install.persistence.recordCook(withId: copy.id)

        let shown = await install.store().moveLegacyBuiltIns(
            in: read, storage: install.storage, isSyncing: false, libraryIsWhole: true,
            current: { [Self.curry] }, history: { [Self.earlierCurry] }, seeded: { Self.seeded })
        #expect(shown.map(\.id) == [copy.id])
        #expect(shown.first?.cookCount == 2)
        #expect(!isDone(install))

        await move(install.store(), install)
        #expect(await install.persistence.fetchRecipesAsync().map(\.cookCount) == [2])
        #expect(isDone(install))
    }

    // MARK: - Through a launch, with the real bundle

    /// Launches `install` as one that seeded long ago and has only this pass due.
    private func launch(_ install: Install) async throws -> RecipeStore {
        for key in ["seedRecipesLoaded", "bundledRecipesSeeded_v1", "legacySampleFlagsRepaired_v1",
                    "duplicateSampleCopiesRemoved_v1"] {
            install.storage.set(true, forKey: key)
        }
        RecipeStore.recordOfferedBundledIDs(Set(BundledRecipeCatalog.load().map(\.id)), in: install.storage)
        let store = install.store()
        store.load()
        for _ in 0..<1000 where store.isLoading { try await Task.sleep(for: .milliseconds(10)) }
        #expect(!store.isLoading)
        return store
    }

    @Test("after a launch a copy without a picture hides, a favourited one shows, and one with a picture shows it")
    func launchHidesAndDrawsLegacyCopies() async throws {
        let bundled = BundledRecipeCatalog.load()
        let bare = bundled.filter { PicturelessRecipes.shippedWithoutArt.contains($0.id) }
        let hidden = try #require(bare.first)
        let favourite = try #require(bare.last)
        let drawn = try #require(bundled.first { BundledRecipeArt.reference(for: $0.id) != nil })
        #expect(hidden.id != favourite.id)
        let install = Install()
        // Today's text under a random id: shipped, so not the cook's own.
        func copy(of recipe: RecipeModel) -> RecipeModel {
            var copy = recipe
            copy.id = UUID()
            return copy
        }
        var liked = copy(of: favourite)
        liked.isFavorite = true
        #expect(await install.persistence.seedRecipes([copy(of: hidden), liked, copy(of: drawn)]))

        let store = try await launch(install)

        #expect(store.picturelessRecipes.map(\.id) == [hidden.id])
        #expect(Set(store.browsableRecipes.map(\.id)) == [favourite.id, drawn.id])
        #expect(store.recipes.first { $0.id == favourite.id }?.isFavorite == true)
    }

    /// As the build of 9 Oct 2026 saved it (`tools/legacy-seed.py`), under a name the bundle no longer uses, so the
    /// old repair never flagged it.
    static func realCopy() -> RecipeModel {
        TestFixtures.recipe(
            name: "Ferrero rocher milkshake", category: "Main", difficulty: "Medium",
            prepTime: "10 minutes", cookingTime: "30 minutes", baseServings: 4,
            ingredients: [
                Ingredient(baseQuantity: 1, unit: "tbsp", name: "Nutella per person"),
                Ingredient(baseQuantity: 1, unit: "tbsp", name: "Crunchy peanut butter per person"),
                Ingredient(baseQuantity: 100, unit: "ml", name: "Milk per person"),
                Ingredient(baseQuantity: 0, unit: "", name: "Vanilla ice cream 1.5 scoops per person")
            ],
            instructions: ["Add in Nutella, peanut butter, milk and ice cream to blender to incorporate ingredients"])
    }

    @Test("a launch moves a real copy the old repair never flagged")
    func launchMovesARealCopy() async throws {
        let copy = Self.realCopy()
        #expect(BundledRecipeCatalog.loadLegacySeedFingerprints().contains(LegacySeedText.fingerprint(of: copy)))
        let install = Install()
        #expect(await install.persistence.seedRecipes([copy]))

        let store = try await launch(install)

        let target = try #require(BundledRecipeCatalog.loadHistory().first { $0.name.nameKey == copy.name.nameKey }).id
        #expect(store.recipes.map(\.id) == [target])
        #expect(store.recipes.first?.isSampleRecipe == true)
        #expect(store.recipes.first?.instructions != copy.instructions)
    }

    @Test("every bundled recipe is found by each name it has shipped under")
    func everyShippedNameFindsItsRecipe() {
        let bundled = BundledRecipeCatalog.load()
        let history = BundledRecipeCatalog.loadHistory()
        #expect(bundled.count > 300)
        for shipped in [bundled, history] {
            let copies = shipped.map { legacy($0.name) }
            let expected = Dictionary(zip(copies.map(\.id), shipped.map(\.id)), uniquingKeysWith: { first, _ in first })
            let seeded = Set(copies.map { LegacySeedText.fingerprint(of: $0) })
            let moves = LegacyBuiltIns.moves(
                library: copies, shipped: .init(current: bundled, history: history, seeded: seeded), edited: [])
            let found = Dictionary(
                moves.flatMap { move in move.legacyIDs.map { ($0, move.recipe.id) } }, uniquingKeysWith: { first, _ in first })
            #expect(found == expected)
        }
    }
}
