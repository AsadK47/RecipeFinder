import Testing
import Foundation
@testable import RecipeFinder

@Suite struct BackupMergeTests {

    /// A minimal `Identifiable` sample for exercising the generic union merge,
    /// independent of any specific store model.
    private struct Sample: Identifiable, Equatable {
        let id: UUID
        let title: String
    }

    private static func sample(_ title: String, id: UUID = UUID()) -> Sample {
        Sample(id: id, title: title)
    }

    private static func recipe(_ name: String, id: UUID = UUID()) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "5 min", cookingTime: "10 min", instructions: ["step"])
    }

    private static func badge(_ id: String, earned: Date? = nil) -> Badge {
        Badge(id: id, title: id, description: "", icon: "", color: "green", dateEarned: earned, isUnlocked: earned != nil)
    }

    // MARK: - merged(existing:incoming:) by identity

    @Test func merged_appendsOnlyNewIDs_preservingOrder() {
        let keep = Self.sample("A")
        let dupeID = UUID()
        let existing = [keep, Self.sample("B", id: dupeID)]
        let incoming = [Self.sample("B-again", id: dupeID), Self.sample("C")]

        let result = BackupMerge.merged(existing: existing, incoming: incoming)

        #expect(result.map(\.title) == ["A", "B", "C"]) // dupe id skipped; new appended in order
    }

    @Test func mergedWithAdditions_returnsOnlyAppendedItems() {
        let dupeID = UUID()
        let existing = [Self.sample("A", id: dupeID)]
        let incoming = [Self.sample("A-again", id: dupeID), Self.sample("B"), Self.sample("C")]

        let result = BackupMerge.mergedWithAdditions(existing: existing, incoming: incoming)

        #expect(result.merged.map(\.title) == ["A", "B", "C"])
        #expect(result.added.map(\.title) == ["B", "C"])
    }

    @Test func merged_intoEmpty_returnsIncoming() {
        let incoming = [Self.sample("A"), Self.sample("B")]
        #expect(BackupMerge.merged(existing: [Sample](), incoming: incoming).map(\.title) == ["A", "B"])
    }

    @Test func merged_noIncoming_returnsExistingUnchanged() {
        let existing = [Self.sample("A")]
        #expect(BackupMerge.merged(existing: existing, incoming: []).map(\.id) == existing.map(\.id))
    }

    // MARK: - mergedRecipes: id + normalized-name dedupe

    @Test func mergedRecipes_skipsSameId() {
        let id = UUID()
        let existing = [Self.recipe("Soup", id: id)]
        let incoming = [Self.recipe("Soup", id: id)]
        #expect(BackupMerge.mergedRecipes(existing: existing, incoming: incoming).count == 1)
    }

    @Test func mergedRecipes_skipsSameName_evenWithDifferentId() {
        let existing = [Self.recipe("Chicken Soup")]
        let incoming = [Self.recipe("  chicken soup  ")] // different id, same normalized name
        let result = BackupMerge.mergedRecipes(existing: existing, incoming: incoming)
        #expect(result.count == 1)
        #expect(result.first?.name == "Chicken Soup") // existing kept
    }

    @Test func mergedRecipes_keepsGenuinelyNew() {
        let existing = [Self.recipe("Soup")]
        let incoming = [Self.recipe("Stew"), Self.recipe("Pie")]
        #expect(BackupMerge.mergedRecipes(existing: existing, incoming: incoming).map(\.name) == ["Soup", "Stew", "Pie"])
    }

    // MARK: - mergedBadges: union, existing wins

    @Test func mergedBadges_unionsAndKeepsExistingOnCollision() {
        let mine = Date(timeIntervalSince1970: 1_000)
        let existing = ["first": Self.badge("first", earned: mine)]
        let incoming = [
            "first": Self.badge("first", earned: Date(timeIntervalSince1970: 2_000)), // collision
            "second": Self.badge("second", earned: Date(timeIntervalSince1970: 3_000))
        ]
        let result = BackupMerge.mergedBadges(existing: existing, incoming: incoming)
        #expect(Set(result.keys) == ["first", "second"])
        #expect(result["first"]?.dateEarned == mine) // existing preserved
    }

    @Test func mergedBadgesWithAdditions_reportsOnlyNewIDs() {
        let existing = ["first": Self.badge("first", earned: Date())]
        let incoming = ["first": Self.badge("first"), "second": Self.badge("second")]
        #expect(BackupMerge.mergedBadgesWithAdditions(existing: existing, incoming: incoming).addedIDs == ["second"])
    }

    // MARK: - duplicateRecipeIDs(in:)

    private static func copy(_ name: String, ingredients: [String] = ["egg"], cookCount: Int = 0,
                             isFavorite: Bool = false, isSample: Bool = true) -> RecipeModel {
        RecipeModel(name: name, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
                    baseServings: 2,
                    ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
                    prePrepInstructions: [], instructions: ["step"], notes: "",
                    isFavorite: isFavorite, isSampleRecipe: isSample, cookCount: cookCount)
    }

    @Test func duplicateRecipeIDs_keepsTheCookedCopyAndRemovesTheRest() {
        let plain1 = Self.copy("Pancakes")
        let cooked = Self.copy("Pancakes", cookCount: 2)
        let plain2 = Self.copy("pancakes ")   // same content, different case/spacing
        let remove = BackupMerge.duplicateRecipeIDs(in: [plain1, cooked, plain2])
        #expect(remove == [plain1.id, plain2.id])
    }

    @Test func duplicateRecipeIDs_ignoresSameNameWithDifferentIngredients() {
        let a = Self.copy("Curry", ingredients: ["chicken"])
        let b = Self.copy("Curry", ingredients: ["chickpeas"])
        #expect(BackupMerge.duplicateRecipeIDs(in: [a, b]).isEmpty)
    }

    @Test func duplicateRecipeIDs_prefersFavouriteThenUsersOwnOverSample() {
        let sample = Self.copy("Soup")
        let own = Self.copy("Soup", isSample: false)
        let favourite = Self.copy("Soup", isFavorite: true)
        #expect(BackupMerge.duplicateRecipeIDs(in: [sample, own, favourite]) == [sample.id])
        #expect(BackupMerge.duplicateRecipeIDs(in: [sample, own]) == [sample.id])
    }

    @Test func duplicateRecipeIDs_neverRemovesTheUsersOwnCopies() {
        let first = Self.copy("Chilli", isSample: false)
        let variant = Self.copy("Chilli", cookCount: 3, isSample: false)  // e.g. "Import Anyway", amounts edited
        #expect(BackupMerge.duplicateRecipeIDs(in: [first, variant]).isEmpty)
    }

    @Test func duplicateRecipeIDs_tieKeepsTheFirstCopy() {
        let first = Self.copy("Toast")
        let second = Self.copy("Toast")
        #expect(BackupMerge.duplicateRecipeIDs(in: [first, second]) == [second.id])
    }

    // MARK: - restoredUserState(existing:incoming:isPristineSample:)

    private static func sample(id: UUID, steps: [String] = ["step"], cookCount: Int = 0, lastCooked: Date? = nil,
                               favourite: Bool = false, rating: Int = 0, tags: [String] = [],
                               photos: [String] = [], isSample: Bool = true) -> RecipeModel {
        RecipeModel(id: id, name: "Dal", category: "Main", difficulty: "Basic", prepTime: "5 min",
                    cookingTime: "10 min", baseServings: 2,
                    ingredients: [Ingredient(baseQuantity: 1, unit: "cup", name: "lentils")],
                    prePrepInstructions: [], instructions: steps, notes: "", isFavorite: favourite, tags: tags,
                    isSampleRecipe: isSample, cookCount: cookCount, lastCookedAt: lastCooked, rating: rating,
                    photoNames: photos)
    }

    @Test func restoredUserState_ontoFreshSeed_keepsCooksFavouriteRatingTagsAndEdits() throws {
        let id = UUID()
        let cooked = Date(timeIntervalSince1970: 1_800_000_000)
        let fresh = Self.sample(id: id)
        let backup = Self.sample(id: id, steps: ["my way"], cookCount: 4, lastCooked: cooked, favourite: true,
                                 rating: 5, tags: ["weeknight"])

        let updates = BackupMerge.restoredUserState(existing: [fresh], incoming: [backup]) { _ in true }

        let merged = try #require(updates.first)
        #expect(updates.count == 1)
        #expect(merged.id == id)
        #expect(merged.cookCount == 4)
        #expect(merged.lastCookedAt == cooked)
        #expect(merged.isFavorite)
        #expect(merged.rating == 5)
        #expect(merged.tags == ["weeknight"])
        #expect(merged.instructions == ["my way"])
        #expect(merged.isSampleRecipe)
    }

    /// Older builds saved built-ins without the sample flag, so a backup's `false` can't tell an added built-in from
    /// a legacy copy: the stored flag wins, or restoring an old backup would bring every picture-less built-in back
    /// and count it as collected (`PicturelessRecipes`; an added one stays one tap away in Settings).
    @Test func restoredUserState_backupWithoutSampleFlagKeepsStoredFlag() {
        let id = UUID()
        let updates = BackupMerge.restoredUserState(
            existing: [Self.sample(id: id)], incoming: [Self.sample(id: id, isSample: false)]) { _ in true }
        let unflagged = updates.filter { !$0.isSampleRecipe }
        #expect(unflagged.isEmpty)
    }

    @Test func restoredUserState_editedCopyKeepsItsTextButMergesState() throws {
        let id = UUID()
        let stored = Self.sample(id: id, steps: ["edited here"], cookCount: 2, rating: 3, tags: ["a"],
                                 photos: ["RecipeImages/x.jpg"])
        let backup = Self.sample(id: id, steps: ["older"], cookCount: 1, favourite: true, rating: 4, tags: ["b", "a"])

        let updates = BackupMerge.restoredUserState(existing: [stored], incoming: [backup]) { _ in false }

        let merged = try #require(updates.first)
        #expect(merged.instructions == ["edited here"])
        #expect(merged.cookCount == 2)
        #expect(merged.rating == 3)
        #expect(merged.isFavorite)
        #expect(merged.tags == ["a", "b"])
        #expect(merged.photoNames == ["RecipeImages/x.jpg"])
    }

    /// `recipe` as a backup file reads it back once every "lentils" amount in the file is unreadable.
    private static func withUnreadableLentils(_ recipe: RecipeModel) throws -> RecipeModel {
        let good = try BackupCodec.encode(BackupArchive(recipes: [recipe]))
        var object = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        var recipes = try #require(object["recipes"] as? [[String: Any]])
        let lines = try #require(recipes[0]["ingredients"] as? [[String: Any]])
        recipes[0]["ingredients"] = lines.map { line in
            line["name"] as? String == "lentils" ? line.merging(["baseQuantity": "a few"]) { _, new in new } : line
        }
        object["recipes"] = recipes
        let restored = try BackupCodec.decode(JSONSerialization.data(withJSONObject: object))
        return try #require(restored.recipes.first)
    }

    /// Challenger 2026-12-22: the damaged amount read as 0, counted as the cook's edit and replaced the good one.
    @Test func restoredUserState_unreadableAmountLeavesTheStoredSampleAlone() throws {
        let stored = Self.sample(id: UUID())
        let backup = try Self.withUnreadableLentils(stored)

        #expect(BackupMerge.restoredUserState(existing: [stored], incoming: [backup]) { _ in true }.isEmpty)
    }

    @Test func restoredUserState_unreadableAmountKeepsTheStoredAmountAndTheBackupsEdits() throws {
        let id = UUID()
        let backup = try Self.withUnreadableLentils(Self.sample(id: id, steps: ["my way"]))

        let updates = BackupMerge.restoredUserState(existing: [Self.sample(id: id)], incoming: [backup]) { _ in true }

        let merged = try #require(updates.first)
        #expect(merged.instructions == ["my way"])
        #expect(merged.ingredients.map(\.baseQuantity) == [1])
    }

    /// A recipe that gives no amount is the cook's own choice, not damage: it still replaces the sample's.
    @Test func restoredUserState_anAmountTheCookRemovedStaysRemoved() throws {
        let id = UUID()
        var backup = Self.sample(id: id)
        backup.ingredients = [Ingredient(baseQuantity: 0, unit: "cup", name: "lentils")]

        let updates = BackupMerge.restoredUserState(existing: [Self.sample(id: id)], incoming: [backup]) { _ in true }

        #expect(updates.first?.ingredients.map(\.baseQuantity) == [0])
    }

    @Test func restoredUserState_unreadableAmountInAnotherGroupIsStillFilled() throws {
        let stored = Self.sample(id: UUID())
        var grouped = stored
        grouped.ingredients[0].section = "For the sauce"

        let updates = BackupMerge.restoredUserState(
            existing: [stored], incoming: [try Self.withUnreadableLentils(grouped)]) { _ in true }

        #expect(updates.isEmpty)
    }

    @Test func restoredUserState_unreadableAmountForOtherServingsIsNotFilled() throws {
        let backup = TestFixtures.recipe(name: "Dal", baseServings: 8, ingredients: [
            Ingredient(baseQuantity: 4, unit: "cup", name: "lentils")
        ])
        let stored = Self.sample(id: backup.id)

        let updates = BackupMerge.restoredUserState(
            existing: [stored], incoming: [try Self.withUnreadableLentils(backup)]) { _ in true }

        #expect(updates.first?.baseServings == 8)
        #expect(updates.first?.ingredients.map(\.baseQuantity) == [0])
    }

    /// Two lines of one food can't be told apart, so neither amount is guessed.
    @Test func restoredUserState_unreadableAmountIsNotGuessedBetweenTwoLines() throws {
        let id = UUID()
        var stored = Self.sample(id: id)
        stored.ingredients = [1, 3].map { Ingredient(baseQuantity: $0, unit: "cup", name: "lentils") }
        let backup = try Self.withUnreadableLentils(Self.sample(id: id, steps: ["my way"]))

        let updates = BackupMerge.restoredUserState(existing: [stored], incoming: [backup]) { _ in true }

        #expect(updates.first?.ingredients.map(\.baseQuantity) == [0])
    }

    /// Challenger 2026-12-11: tags were unioned by exact string, so restoring added " vegan" beside "Vegan".
    @Test(arguments: [(["Vegan"], [" vegan", "Quick"], ["Vegan", "Quick"]),
                      (["Vegan"], ["vegan\n"], ["Vegan"]),
                      ([], ["Quick", "quick ", "Spicy"], ["Quick", "Spicy"]),
                      // Reviewers 2026-12-12: a backup's blank or untidy tags landed as written.
                      ([], ["", "  ", " Spicy"], ["Spicy"]),
                      (["Vegan"], ["  Hot \t sauce\n"], ["Vegan", "Hot sauce"])])
    func restoredUserState_tagsUnionByNameKey(stored: [String], backup: [String], expected: [String]) {
        let id = UUID()
        let mine = Self.sample(id: id, tags: stored)
        let theirs = Self.sample(id: id, tags: backup)

        let updates = BackupMerge.restoredUserState(existing: [mine], incoming: [theirs]) { _ in false }

        #expect((updates.first?.tags ?? stored) == expected)
    }

    @Test func restoredUserState_nothingToChange_returnsNothing() {
        let id = UUID()
        let stored = Self.sample(id: id, cookCount: 2)
        #expect(BackupMerge.restoredUserState(existing: [stored], incoming: [stored]) { _ in true }.isEmpty)
        #expect(BackupMerge.restoredUserState(existing: [stored], incoming: [Self.sample(id: UUID(), cookCount: 9)]) { _ in true }.isEmpty)
    }
}
