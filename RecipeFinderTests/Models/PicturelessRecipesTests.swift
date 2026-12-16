import Foundation
import Testing
@testable import RecipeFinder

/// Built-in recipes without a picture stay out of browsing until the cook makes one their own (owner 2026-12-13).
@MainActor @Suite struct PicturelessRecipesTests {
    private static func recipe(id: UUID = UUID(), name: String = "Plain Bun", sample: Bool = true) -> RecipeModel {
        RecipeModel(id: id, name: name, category: "Snack", difficulty: "Easy", prepTime: "5 minutes",
                    cookingTime: "10 minutes", baseServings: 2,
                    ingredients: [.init(baseQuantity: 1, unit: "", name: "bun")],
                    prePrepInstructions: [], instructions: ["Warm the bun."], notes: "", isSampleRecipe: sample)
    }

    private let pictured = Self.recipe(name: "Pictured")
    private let bare = Self.recipe(name: "Bare")
    private var bundled: [RecipeModel] { [pictured, bare] }
    private var withoutArt: Set<UUID> {
        PicturelessRecipes.withoutArt(bundled: bundled, available: [pictured.id.uuidString])
    }

    @Test func onlyRecipesWithoutBundledArtAreCandidates() {
        #expect(withoutArt == [bare.id])
    }

    @Test func untouchedBuiltInWithoutPictureIsHidden() {
        let split = PicturelessRecipes.split([pictured, bare], withoutArt: withoutArt)
        #expect(split.shown.map(\.id) == [pictured.id])
        #expect(split.hidden.map(\.id) == [bare.id])
    }

    @Test func cooksOwnRecipeIsNeverHidden() {
        var own = bare
        own.isSampleRecipe = false
        #expect(!PicturelessRecipes.isHidden(own, withoutArt: withoutArt))
    }

    @Test(arguments: ["favourite", "cooked", "rated", "tagged", "photo", "hero"])
    func copyTheCookTouchedStaysVisible(change: String) {
        var copy = bare
        switch change {
        case "favourite": copy.isFavorite = true
        case "cooked": copy.cookCount = 1
        case "rated": copy.rating = 4
        case "tagged": copy.tags = ["Weekend"]
        case "photo": copy.photoNames = ["RecipeImages/cooked.jpg"]
        default: copy.imageName = "RecipeImages/mine.jpg"
        }
        #expect(!PicturelessRecipes.isHidden(copy, withoutArt: withoutArt))
    }

    @Test func copySavedFromTheEditorStaysVisible() {
        let edited = Self.recipe(id: bare.id, name: "Bare, my way")
        #expect(!PicturelessRecipes.isHidden(edited, withoutArt: withoutArt, edited: [bare.id]))
        #expect(PicturelessRecipes.split([pictured, bare], withoutArt: withoutArt, edited: [bare.id]).hidden.isEmpty)
    }

    /// Owner #46: a copy seeded before the sample refresh (Sept–Nov 2026) matches no shipped text, so a text test
    /// read it as edited and it kept showing. Only a save from the editor counts as an edit now.
    @Test func untouchedCopyWhoseTextMatchesNoShippedVersionIsHidden() {
        let legacy = Self.recipe(id: bare.id, name: "Bare (2026 seed)")
        #expect(PicturelessRecipes.isHidden(legacy, withoutArt: withoutArt))
    }

    @Test func addToMyRecipesShowsItForGood() {
        let added = PicturelessRecipes.addedToMyRecipes(bare)
        #expect(!added.isSampleRecipe)
        #expect(BundledRecipeCatalog.hasSameContent(added, bare))
        #expect(PicturelessRecipes.split([pictured, added], withoutArt: withoutArt).hidden.isEmpty)
    }

    @Test func unreadableBundleHidesNothing() {
        #expect(PicturelessRecipes.split([pictured, bare], withoutArt: [:]).shown.count == 2)
    }

    @Test func plannedBuiltInStaysVisible() {
        let split = PicturelessRecipes.split([pictured, bare], withoutArt: withoutArt, planned: [bare.id])
        #expect(split.hidden.isEmpty)
    }

    /// The shipped bundle: every built-in without a bundled picture (50 of 352 on 2026-12-14: rejected.txt + 20 breakfasts awaiting art) hides,
    /// and every one shown has a picture. Counted from the bundle so it holds as pictures ship.
    @Test func shippedBundleHidesEveryBuiltInWithoutAPicture() {
        let bundledRecipes = BundledRecipeCatalog.load()
        let split = PicturelessRecipes.split(bundledRecipes, withoutArt: PicturelessRecipes.shippedWithoutArt)
        #expect(!split.hidden.isEmpty)
        #expect(split.hidden.count == bundledRecipes.count - BundledRecipeArt.availableIDs.count)
        #expect(split.shown.count == BundledRecipeArt.availableIDs.count)
        #expect(split.shown.allSatisfy { $0.heroImageName != nil })
        #expect(split.hidden.allSatisfy { $0.heroImageName == nil })
    }

    /// Starters are the cook's first recipes; they aren't part of the bundled catalogue and are never hidden.
    @Test func startersAreNotHidden() {
        let split = PicturelessRecipes.split(SeedRecipeProvider.recipes, withoutArt: PicturelessRecipes.shippedWithoutArt)
        #expect(split.hidden.isEmpty)
    }
}

/// Through `RecipeStore`: what the tabs read and what Settings lists, and *Add to my recipes* surviving a reload.
@MainActor @Suite struct PicturelessRecipeStoreTests {
    private func shippedPictureless() throws -> RecipeModel {
        try #require(BundledRecipeCatalog.load().first { PicturelessRecipes.shippedWithoutArt.contains($0.id) })
    }

    private static func isolatedStorage() throws -> LocalStore {
        LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
    }

    private func makeStore(persistence: PersistenceController = PersistenceController(inMemory: true),
                           storage: LocalStore) -> RecipeStore {
        RecipeStore(persistence: persistence, storage: storage)
    }

    @Test func storeHidesPicturelessBuiltInFromBrowsing() throws {
        let store = makeStore(storage: try Self.isolatedStorage())
        let bare = try shippedPictureless()
        let pictured = try #require(BundledRecipeCatalog.load().first { $0.heroImageName != nil })
        store.recipes = [pictured, bare]
        #expect(store.browsableRecipes.map(\.id) == [pictured.id])
        #expect(store.picturelessRecipes.map(\.id) == [bare.id])
    }

    @Test func addToMyRecipesMovesItIntoRecipesAndPersists() async throws {
        let persistence = PersistenceController(inMemory: true)
        let store = makeStore(persistence: persistence, storage: try Self.isolatedStorage())
        let bare = try shippedPictureless()
        #expect(store.save(bare))
        #expect(store.picturelessRecipes.map(\.id) == [bare.id])

        #expect(store.addToMyRecipes(bare))

        #expect(store.picturelessRecipes.isEmpty)
        #expect(store.browsableRecipes.map(\.id) == [bare.id])
        let reloaded = await persistence.fetchRecipesAsync()
        #expect(reloaded.first { $0.id == bare.id }?.isSampleRecipe == false)
    }

    @Test func plannedRecipeShowsInStore() throws {
        let store = makeStore(storage: try Self.isolatedStorage())
        let bare = try shippedPictureless()
        store.recipes = [bare]
        store.plannedRecipeIDs = [bare.id]
        #expect(store.browsableRecipes.map(\.id) == [bare.id])
        #expect(store.picturelessRecipes.isEmpty)
    }

    /// Owner #46 on the owner's 2-year-old install: Moroccan Jackfruit 'Lamb' seeded as text no shipped version has.
    @Test func legacyCopyWithUnshippedTextIsHiddenInStore() throws {
        let store = makeStore(storage: try Self.isolatedStorage())
        let shipped = try shippedPictureless()
        let legacy = RecipeModel(
            id: shipped.id, name: shipped.name + " (old seed)", category: shipped.category,
            difficulty: shipped.difficulty, prepTime: shipped.prepTime, cookingTime: shipped.cookingTime,
            baseServings: shipped.baseServings, ingredients: shipped.ingredients,
            prePrepInstructions: shipped.prePrepInstructions, instructions: shipped.instructions,
            notes: shipped.notes, isSampleRecipe: true)
        store.recipes = [legacy]
        #expect(store.browsableRecipes.isEmpty)
        #expect(store.picturelessRecipes.map(\.id) == [shipped.id])
    }

    @Test func savingABuiltInFromTheEditorShowsItAndSurvivesARelaunch() throws {
        let persistence = PersistenceController(inMemory: true)
        let storage = try Self.isolatedStorage()
        let store = makeStore(persistence: persistence, storage: storage)
        let bare = try shippedPictureless()
        #expect(store.save(bare))
        #expect(store.picturelessRecipes.map(\.id) == [bare.id])

        #expect(store.saveEdit(bare))

        #expect(store.picturelessRecipes.isEmpty)
        #expect(store.browsableRecipes.map(\.id) == [bare.id])
        let relaunched = makeStore(persistence: persistence, storage: storage)
        relaunched.recipes = [bare]
        #expect(relaunched.browsableRecipes.map(\.id) == [bare.id])
    }

    @Test func aPlainSaveDoesNotCountAsAnEdit() throws {
        let store = makeStore(storage: try Self.isolatedStorage())
        let bare = try shippedPictureless()
        #expect(store.save(bare))
        #expect(store.picturelessRecipes.map(\.id) == [bare.id])
    }

    @Test func resetForgetsEditedBuiltIns() throws {
        let storage = try Self.isolatedStorage()
        let store = makeStore(storage: storage)
        let bare = try shippedPictureless()
        #expect(store.saveEdit(bare))
        #expect(store.picturelessRecipes.isEmpty)

        storage.clearAll()
        store.load()
        store.recipes = [bare]

        #expect(store.picturelessRecipes.map(\.id) == [bare.id])
    }

    /// Owner #46: a fresh library lists every built-in without a picture in Settings (50 of 352 on 2026-12-16: the 30 in
    /// tools/RecipeArt/rejected.txt + 20 breakfasts awaiting art). Lower this when art ships.
    @Test func freshLibraryListsEveryPicturelessBuiltInInSettings() throws {
        let store = makeStore(storage: try Self.isolatedStorage())
        store.recipes = BundledRecipeCatalog.load()
        #expect(store.picturelessRecipes.count == 50)
        #expect(Set(store.picturelessRecipes.map(\.id)) == PicturelessRecipes.shippedWithoutArt)
    }
}
