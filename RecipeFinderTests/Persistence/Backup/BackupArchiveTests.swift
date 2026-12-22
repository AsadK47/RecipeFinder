import Testing
import Foundation
@testable import RecipeFinder

@Suite struct BackupArchiveTests {

    private static func sampleRecipe(name: String) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "5 min", cookingTime: "10 min", instructions: ["Do the thing."])
    }

    private static func makeArchive() -> BackupArchive {
        BackupArchive(
            exportedAt: Date(timeIntervalSince1970: 1_700_000_000), // integer secs → exact ISO-8601 round-trip
            recipes: [sampleRecipe(name: "Soup"), sampleRecipe(name: "Stew")]
        )
    }

    // MARK: - Round trip

    @Test func encodeThenDecode_preservesCoreContent() throws {
        let original = Self.makeArchive()

        let data = try BackupCodec.encode(original)
        let restored = try BackupCodec.decode(data)

        #expect(restored.schemaVersion == BackupArchive.currentSchemaVersion)
        #expect(restored.exportedAt == original.exportedAt)
        #expect(restored.recipes.map(\.id) == original.recipes.map(\.id))
        #expect(restored.recipes.map(\.name) == ["Soup", "Stew"])
    }

    @Test func emptyStores_roundTripAsEmpty_notNil() throws {
        let restored = try BackupCodec.decode(try BackupCodec.encode(BackupArchive()))
        #expect(restored.recipes.isEmpty)
        #expect(restored.shoppingList.isEmpty)
        #expect(restored.kitchenItems.isEmpty)
        #expect(restored.kitchenInventory.isEmpty)
        #expect(restored.mealPlans.isEmpty)
        #expect(restored.badges.isEmpty)
        #expect(restored.collections.isEmpty)
    }

    @Test func collections_roundTripPreservesNameColorAndMembership() throws {
        let recipeID = UUID()
        var archive = BackupArchive()
        let collection = RecipeCollection(name: "Party Food", colorName: .pink, recipeIDs: [recipeID])
        archive.collections = [collection]

        let restored = try BackupCodec.decode(try BackupCodec.encode(archive))

        let c = try #require(restored.collections.first)
        #expect(c.id == collection.id)
        #expect(c.name == "Party Food")
        #expect(c.colorName == .pink)
        #expect(c.contains(recipeID))
    }

    /// Old backups (before collections were added) must decode without error,
    /// arriving with an empty collections array rather than throwing `.corruptedData`.
    @Test func decode_oldArchiveWithoutCollectionsKey_decodesAsEmpty() throws {
        let json = """
        {
          "schemaVersion": \(BackupArchive.currentSchemaVersion),
          "exportedAt": "2024-01-01T00:00:00Z",
          "recipes": [],
          "shoppingList": [],
          "kitchenItems": [],
          "kitchenInventory": [],
          "mealPlans": [],
          "badges": {}
        }
        """
        let data = Data(json.utf8)
        let restored = try BackupCodec.decode(data)
        #expect(restored.collections.isEmpty)
        #expect(restored.cookDates.isEmpty)
    }

    /// A present-but-malformed optional field must not cost the cook their recipes: restore keeps the rest and
    /// treats that field as empty (the failure is logged, not thrown).
    @Test(arguments: [
        ("collections", "\"not a list\"" as String),
        ("cookDates", "[\"not a date\"]" as String)
    ])
    func decode_malformedOptionalField_stillRestoresRecipes(key: String, badJSON: String) throws {
        var archive = Self.makeArchive()
        archive.collections = [RecipeCollection(name: "Party Food", colorName: .pink, recipeIDs: [UUID()])]
        archive.cookDates = [Date(timeIntervalSince1970: 1_700_000_000)]
        let good = try BackupCodec.encode(archive)
        var object = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        object[key] = try JSONSerialization.jsonObject(with: Data(badJSON.utf8), options: .fragmentsAllowed)
        let data = try JSONSerialization.data(withJSONObject: object)

        let restored = try BackupCodec.decode(data)

        #expect(restored.recipes.map(\.name).sorted() == ["Soup", "Stew"])
        #expect(restored.collections.isEmpty == (key == "collections"))
        #expect(restored.cookDates.isEmpty == (key == "cookDates"))
    }

    /// One odd amount on a grocery, At home or use-by line must not cost the cook the whole backup.
    @Test(arguments: ["shoppingList", "kitchenItems", "kitchenInventory"], ["1.5", "1e30", "\"2\"", "\"a few\""])
    func decode_damagedAmount_stillRestoresEverything(key: String, badJSON: String) throws {
        var archive = Self.makeArchive()
        archive.shoppingList = [ShoppingListModel(name: "Milk")]
        archive.kitchenItems = [KitchenItem(name: "Eggs", category: "Dairy & Eggs")]
        archive.kitchenInventory = [KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "pint")]
        let good = try BackupCodec.encode(archive)
        var object = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        var lines = try #require(object[key] as? [[String: Any]])
        lines[0]["quantity"] = try JSONSerialization.jsonObject(with: Data(badJSON.utf8), options: .fragmentsAllowed)
        object[key] = lines
        let data = try JSONSerialization.data(withJSONObject: object)

        let restored = try BackupCodec.decode(data)

        #expect(restored.recipes.map(\.name) == ["Soup", "Stew"])
        #expect(restored.shoppingList.map(\.name) == ["Milk"])
        #expect(restored.kitchenItems.map(\.name) == ["Eggs"])
        #expect(restored.kitchenInventory.map(\.name) == ["Milk"])
    }

    // MARK: - Schema guard

    @Test func decode_rejectsNewerSchemaVersion() throws {
        var future = Self.makeArchive()
        future.schemaVersion = BackupArchive.currentSchemaVersion + 1
        let data = try BackupCodec.encode(future)

        #expect(throws: BackupError.unsupportedSchemaVersion(
            found: BackupArchive.currentSchemaVersion + 1,
            supported: BackupArchive.currentSchemaVersion
        )) {
            try BackupCodec.decode(data)
        }
    }

    @Test func decode_rejectsGarbage() {
        let garbage = Data("not a backup".utf8)
        #expect(throws: BackupError.corruptedData) {
            try BackupCodec.decode(garbage)
        }
    }

    @Test func fileExtension_isStable() {
        #expect(BackupCodec.fileExtension == "recipefinderbackup")
    }

    @Test func defaultFilename_usesGregorianDateWhateverTheDeviceCalendar() throws {
        var components = DateComponents()
        components.calendar = Calendar(identifier: .gregorian)
        components.year = 2026; components.month = 11; components.day = 5; components.hour = 12
        let date = try #require(components.date)
        #expect(BackupCodec.defaultFilename(for: date) == "RecipeFinder-Backup-2026-11-05")
    }
}
