import CoreData
import Foundation
import Testing
@testable import RecipeFinder

/// A backup from before the built-ins moved to their bundled ids, restored after it, with the real bundle. The copy is
/// "Ferrero rocher milkshake", which the bundle has renamed since.
@MainActor
@Suite("Legacy built-ins in a backup")
struct LegacyBackupCopiesTests {

    private static let cooked = Date(timeIntervalSince1970: 1_790_000_000)
    private static let night = Date(timeIntervalSince1970: 1_800_000_000)

    /// Today's recipe for `RecipeStoreLegacyBuiltInsTests.realCopy()`.
    private static let bundled: RecipeModel? = {
        let name = RecipeStoreLegacyBuiltInsTests.realCopy().name.nameKey
        let id = BundledRecipeCatalog.loadHistory().first { $0.name.nameKey == name }?.id
        return BundledRecipeCatalog.load().first { $0.id == id }
    }()

    /// The copy as an old backup holds it, with what the cook did to it.
    private static func copy() -> RecipeModel {
        var copy = RecipeStoreLegacyBuiltInsTests.realCopy()
        copy.cookCount = 3
        copy.lastCookedAt = cooked
        copy.isFavorite = true
        copy.rating = 4
        return copy
    }

    /// `recipe` as a built-in whose steps the cook replaced.
    private static func edited(_ recipe: RecipeModel, id: UUID? = nil, to step: String) -> RecipeModel {
        TestFixtures.recipe(
            id: id ?? recipe.id, name: recipe.name, category: recipe.category, difficulty: recipe.difficulty,
            prepTime: recipe.prepTime, cookingTime: recipe.cookingTime, baseServings: recipe.baseServings,
            ingredients: recipe.ingredients, instructions: [step], isFavorite: recipe.isFavorite, isSampleRecipe: true,
            cookCount: recipe.cookCount, lastCookedAt: recipe.lastCookedAt, rating: recipe.rating)
    }

    /// A copy the cook edited, flagged as the November repair left it.
    private static func editedCopy() -> RecipeModel {
        edited(Self.copy(), to: "My way.")
    }

    /// A backup file of `recipes`, all planned and in one collection.
    private static func backup(_ recipes: [RecipeModel]) throws -> Data {
        try BackupCodec.encode(BackupArchive(
            recipes: recipes,
            mealPlans: recipes.map { MealPlanModel(recipeId: $0.id, recipeName: $0.name, date: night, mealTime: .dinner) },
            collections: [RecipeCollection(name: "Treats", recipeIDs: recipes.map(\.id))]))
    }

    private static func library(_ recipes: [RecipeModel]) async throws -> (BackupGoldenContractTests.Library, PersistenceController) {
        let persistence = PersistenceController(inMemory: true)
        #expect(await persistence.seedRecipes(recipes))
        return (try BackupGoldenContractTests.Library(persistence: persistence), persistence)
    }

    private static func editedIDs(_ library: BackupGoldenContractTests.Library) -> [UUID] {
        library.storage.decodable([UUID].self, forKey: RecipeStore.editedSampleIDsKey) ?? []
    }

    @Test("a copy becomes the bundled recipe with its cooks, plan and collection, whether the library holds it or not", arguments: [true, false])
    func copyBecomesTheBundledRecipe(isHeld: Bool) async throws {
        let bundled = try #require(Self.bundled)
        let copy = Self.copy()
        #expect(bundled.name.nameKey != copy.name.nameKey)
        let (library, _) = try await Self.library(isHeld ? [bundled] : [])

        try library.service.importData(try Self.backup([copy]))

        let restored = try library.service.makeArchive()
        #expect(restored.recipes.map(\.id) == [bundled.id])
        let recipe = try #require(restored.recipes.first)
        #expect(BundledRecipeCatalog.hasSameContent(recipe, bundled))
        #expect(recipe.isSampleRecipe)
        #expect(recipe.cookCount == 3)
        #expect(recipe.lastCookedAt == Self.cooked)
        #expect(recipe.isFavorite)
        #expect(recipe.rating == 4)
        #expect(restored.mealPlans.map(\.recipeId) == [bundled.id])
        #expect(restored.collections.map(\.recipeIDs) == [[bundled.id]])
        #expect(Self.editedIDs(library).isEmpty)
    }

    @Test("a copy the cook edited brings its text to the bundled recipe, which then counts as edited")
    func editedCopyKeepsItsText() async throws {
        let bundled = try #require(Self.bundled)
        let copy = Self.editedCopy()
        let (library, persistence) = try await Self.library([bundled])

        try library.service.importData(try Self.backup([copy]))

        #expect(persistence.fetchRecipes().map(\.id) == [bundled.id])
        #expect(persistence.fetchRecipes().first?.instructions == ["My way."])
        #expect(Self.editedIDs(library) == [bundled.id])
    }

    @Test("other text of the cook's in the bundled recipe stays, and so does the copy's, but for a copy moved there before", arguments: [true, false])
    func twoEditsBothStay(movedBefore: Bool) async throws {
        let stored = Self.edited(try #require(Self.bundled), to: "My new way.")
        let copy = Self.editedCopy()
        let (library, persistence) = try await Self.library([stored])
        if movedBefore { RecipeStore.recordMovedRecipeIDs([copy.id: stored.id], in: library.storage) }

        try library.service.importData(try Self.backup([copy]))

        let recipes = persistence.fetchRecipes()
        #expect(recipes.first { $0.id == stored.id }?.instructions == ["My new way."])
        #expect(recipes.first { $0.id == stored.id }?.cookCount == (movedBefore ? 3 : 0))
        #expect(recipes.first { $0.id == copy.id }?.instructions == (movedBefore ? nil : ["My way."]))
        #expect(recipes.count == (movedBefore ? 1 : 2))
        #expect(try library.service.makeArchive().mealPlans.map(\.recipeId) == [movedBefore ? stored.id : copy.id])
    }

    @Test("a recipe never renamed can't have the copy beside it, so the stored text stands and takes the copy's marks")
    func editsUnderOneNameFoldTheMarks() async throws {
        let current = BundledRecipeCatalog.load()
        let names = Dictionary(grouping: BundledRecipeCatalog.loadHistory(), by: \.id)
        let bundled = try #require(current.first { recipe in
            names[recipe.id, default: []].allSatisfy { $0.name.nameKey == recipe.name.nameKey }
        })
        var copy = Self.edited(bundled, id: UUID(), to: "My way.")
        copy.cookCount = 3
        copy.isFavorite = true
        let (library, _) = try await Self.library([Self.edited(bundled, to: "My new way.")])

        try library.service.importData(try Self.backup([copy]))

        let restored = try library.service.makeArchive()
        #expect(restored.recipes.map(\.id) == [bundled.id])
        #expect(restored.recipes.map(\.instructions) == [["My new way."]])
        #expect(restored.recipes.map(\.cookCount) == [3])
        #expect(restored.recipes.map(\.isFavorite) == [true])
        #expect(restored.collections.map(\.recipeIDs) == [[bundled.id]])
    }

    @Test("a second edited copy of the same name doesn't push the moved recipe out")
    func secondEditDoesntReplaceTheMove() async throws {
        let bundled = try #require(Self.bundled)
        let copies = [Self.edited(Self.copy(), to: "One."), Self.edited(Self.copy(), to: "Two.")]
        let (library, persistence) = try await Self.library([])

        try library.service.importData(try Self.backup([bundled] + copies))

        let stored = try #require(persistence.fetchRecipe(withId: bundled.id))
        #expect(stored.instructions == ["One."] || stored.instructions == ["Two."])
        #expect(stored.cookCount == 3)
    }

    @Test("an edited copy stays beside a bundled recipe added to My recipes, and an untouched one still folds in")
    func addedToMyRecipesTakesNoText() async throws {
        var stored = try #require(Self.bundled)
        stored.isSampleRecipe = false
        let edited = Self.editedCopy()
        let (library, persistence) = try await Self.library([stored])

        try library.service.importData(try Self.backup([edited, Self.copy()]))

        #expect(Set(persistence.fetchRecipes().map(\.id)) == [stored.id, edited.id])
        #expect(persistence.fetchRecipe(withId: stored.id)?.cookCount == 3)
        #expect(persistence.fetchRecipe(withId: edited.id)?.instructions == ["My way."])
    }

    @Test("a copy stays as it was when the cook has a recipe of the bundled name instead", arguments: [true, false])
    func takenNameKeepsTheCopy(isInLibrary: Bool) async throws {
        let own = TestFixtures.recipe(name: try #require(Self.bundled).name, instructions: ["Mine."])
        let copy = Self.copy()
        let (library, _) = try await Self.library(isInLibrary ? [own] : [])

        try library.service.importData(try Self.backup(isInLibrary ? [copy] : [own, copy]))

        let restored = try library.service.makeArchive()
        #expect(Set(restored.recipes.map(\.id)) == [own.id, copy.id])
        #expect(restored.recipes.first { $0.id == copy.id }?.cookCount == 3)
        #expect(restored.mealPlans.contains { $0.recipeId == copy.id })
    }

    @Test("two copies and the bundled recipe in one backup become one, and restoring it again changes nothing")
    func copiesInTheBackupFoldTogether() async throws {
        var bundled = try #require(Self.bundled)
        bundled.cookCount = 1
        bundled.lastCookedAt = Self.cooked.addingTimeInterval(86_400)
        var second = Self.copy()
        second.cookCount = 2
        second.lastCookedAt = Self.cooked.addingTimeInterval(-86_400)
        let backup = try Self.backup([bundled, Self.copy(), second])
        let (library, persistence) = try await Self.library([])

        try library.service.importData(backup)
        let once = persistence.fetchRecipes()
        try library.service.importData(backup)

        #expect(once.map(\.id) == [bundled.id])
        #expect(once.map(\.cookCount) == [6])
        #expect(persistence.fetchRecipes() == once)
        #expect(try library.service.makeArchive().collections.map(\.recipeIDs) == [[bundled.id]])
    }

    @Test("a collection an earlier restore left on the old id follows, and built-ins edited before still count as edited")
    func earlierRestoreIsRepaired() async throws {
        let bundled = try #require(Self.bundled)
        let copy = Self.editedCopy()
        let backup = try Self.backup([copy])
        let (library, _) = try await Self.library([bundled])
        let collections = try BackupCodec.decode(backup).collections
        try library.service.restore(BackupArchive(collections: collections))
        let edited = UUID()
        library.storage.setEncodable([edited], forKey: RecipeStore.editedSampleIDsKey)

        try library.service.importData(backup)

        #expect(try library.service.makeArchive().collections.map(\.recipeIDs) == [[bundled.id]])
        #expect(RecipeStore.movedRecipeIDs(in: library.storage) == [copy.id: bundled.id])
        #expect(Set(Self.editedIDs(library)) == [edited, bundled.id])
    }

    @Test("a damaged cook count doesn't crash the restore")
    func hugeCookCounts() async throws {
        let copies = [Self.copy(), Self.copy()].map { copy in
            var copy = copy
            copy.cookCount = .max
            copy.lastCookedAt = nil
            return copy
        }

        let moved = LegacyBackupCopies().moved(
            in: copies, library: WholeLibrary(recipes: [], unreadableCount: 0), movedBefore: [:], unreadableAmounts: [])

        #expect(moved.recipes.map(\.cookCount) == [Int(Int32.max)])
    }

    @Test("a copy the library still holds under its old id stays there, readable or not", arguments: [true, false])
    func heldCopyStays(isReadable: Bool) async throws {
        let copy = Self.copy()
        var stored = copy
        stored.rating = 0
        let (library, persistence) = try await Self.library([stored])
        if !isReadable {
            let request = NSFetchRequest<NSManagedObject>(entityName: "Recipe")
            for row in try persistence.container.viewContext.fetch(request) {
                row.setValue(Data("damaged".utf8), forKey: "ingredients")
            }
            try persistence.container.viewContext.save()
            #expect(persistence.fetchRecipes().isEmpty)
        }

        try library.service.importData(try Self.backup([copy]))

        let restored = try library.service.makeArchive()
        #expect(restored.recipes.map(\.id) == [copy.id])
        #expect(restored.recipes.first?.rating == 4)
        #expect(restored.mealPlans.map(\.recipeId) == [copy.id])
        #expect(restored.collections.map(\.recipeIDs) == [[copy.id]])
    }

    @Test("the cook's own recipe of a shipped name comes back as it was")
    func ownRecipeStays() async throws {
        let own = TestFixtures.recipe(name: RecipeStoreLegacyBuiltInsTests.realCopy().name, instructions: ["Mine."])
        let (library, persistence) = try await Self.library([])

        try library.service.importData(try Self.backup([own]))

        #expect(persistence.fetchRecipes().map(\.id) == [own.id])
        #expect(persistence.fetchRecipes().first?.isSampleRecipe == false)
    }

    @Test("a copy with an amount the file couldn't give doesn't replace the bundled text")
    func unreadableAmountDoesntReplaceTheText() async throws {
        let bundled = try #require(Self.bundled)
        var copy = Self.copy()
        copy.isSampleRecipe = true
        let line = try #require(copy.ingredients.first)
        copy.ingredients[0] = line.withAmount(0, unit: line.unit)
        let (library, persistence) = try await Self.library([bundled])

        try library.service.restore(
            BackupArchive(recipes: [copy]), unreadableAmounts: [copy.ingredients[0].id])

        let stored = try #require(persistence.fetchRecipe(withId: bundled.id))
        #expect(BundledRecipeCatalog.hasSameContent(stored, bundled))
        #expect(persistence.fetchRecipe(withId: copy.id)?.cookCount == 3)
        #expect(Self.editedIDs(library).isEmpty)
    }

    @Test("with the bundle unreadable the backup is restored as it is", arguments: ["current", "history", "seeded"])
    func unreadableBundleChangesNothing(missing: String) {
        var copies = LegacyBackupCopies()
        switch missing {
        case "current": copies.current = { [] }
        case "history": copies.history = { [] }
        default: copies.seeded = { [] }
        }
        let copy = Self.copy()

        let moved = copies.moved(
            in: [copy], library: WholeLibrary(recipes: [], unreadableCount: 0), movedBefore: [:], unreadableAmounts: [])

        #expect(moved.recipes == [copy])
        #expect(moved.ids.isEmpty)
    }
}
