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

    /// The same for any other field of a use-by row.
    @Test(arguments: ["purchaseDate", "expiryDate", "isLowStock", "notes", "unit", "category", "storageLocation"])
    func decode_damagedUseByField_stillRestoresEverything(field: String) throws {
        var archive = Self.makeArchive()
        archive.kitchenInventory = ["Milk", "Eggs"].map {
            KitchenInventoryModel(name: $0, category: .dairy, quantity: 1, unit: "pint")
        }
        let good = try BackupCodec.encode(archive)
        var object = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        var rows = try #require(object["kitchenInventory"] as? [[String: Any]])
        rows[0][field] = ["soon"]
        object["kitchenInventory"] = rows
        let data = try JSONSerialization.data(withJSONObject: object)

        let restored = try BackupCodec.decode(data)

        #expect(restored.recipes.map(\.name) == ["Soup", "Stew"])
        #expect(restored.kitchenInventory.map(\.name) == ["Milk", "Eggs"])
    }

    /// The same for an amount on a recipe's ingredient: every recipe comes back, the damaged one included.
    @Test(arguments: ["\"2\"", "\"a few\"", "null", "[]"])
    func decode_damagedRecipeAmount_stillRestoresEverything(badJSON: String) throws {
        let flour = Ingredient(baseQuantity: 300, unit: "g", name: "flour")
        var archive = Self.makeArchive()
        archive.recipes.append(TestFixtures.recipe(name: "Bread", ingredients: [flour, flour.withAmount(5, unit: "g")]))
        let good = try BackupCodec.encode(archive)
        var object = try #require(try JSONSerialization.jsonObject(with: good) as? [String: Any])
        var recipes = try #require(object["recipes"] as? [[String: Any]])
        var lines = try #require(recipes[2]["ingredients"] as? [[String: Any]])
        lines[0]["baseQuantity"] = try JSONSerialization.jsonObject(with: Data(badJSON.utf8), options: .fragmentsAllowed)
        recipes[2]["ingredients"] = lines
        object["recipes"] = recipes
        let data = try JSONSerialization.data(withJSONObject: object)

        let restored = try BackupCodec.decode(data)

        #expect(restored.recipes.map(\.name) == ["Soup", "Stew", "Bread"])
        #expect(restored.recipes.last?.ingredients.map(\.writtenName) == ["flour", "flour"])
        #expect(restored.recipes.last?.ingredients.last?.baseQuantity == 5)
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

/// A recipe ingredient's amount from a damaged backup. Unreadable reads as 0, "no amount", rather than a
/// number the recipe never gave.
@Suite struct BackupIngredientAmountTests {
    private func json(_ amount: String) -> Data {
        Data("""
        {"id":"66666666-6666-4666-8666-666666666666","name":"plain flour","unit":"g",\
        "section":"For the sauce","baseQuantity":\(amount)}
        """.utf8)
    }

    @Test("A backup's odd amount still gives an ingredient", arguments: [
        ("\"2\"", 2), ("\" 2.5 \"", 2.5), ("\"a few\"", 0), ("\"inf\"", 0), ("\"nan\"", 0), ("null", 0), ("[]", 0),
        ("0", 0), ("0.25", 0.25), ("1500", 1500),
    ] as [(String, Double)])
    func oddBackupIngredientAmountsStillDecode(_ amount: String, _ expected: Double) throws {
        let flour = try BackupCodec.makeDecoder().decode(Ingredient.self, from: json(amount))
        #expect(flour.baseQuantity == expected)
        #expect(flour.id.uuidString == "66666666-6666-4666-8666-666666666666")
        #expect(flour.writtenName == "plain flour")
        #expect(flour.unit == "g")
        #expect(flour.section == "For the sauce")
    }

    @Test func aBackupIngredientWithoutAnAmountStillDecodes() throws {
        let data = Data(#"{"id":"66666666-6666-4666-8666-666666666666","name":"plain flour","unit":"g"}"#.utf8)
        let flour = try BackupCodec.makeDecoder().decode(Ingredient.self, from: data)
        #expect(flour.baseQuantity == 0)
        #expect(flour.isMissingAmount)
    }

    @Test("An unreadable amount never shows as a number", arguments: [MeasurementSystem.metric, .imperial],
          ["g", "kg", "ml", "cup", "oz", "lb", ""])
    func anUnreadableAmountShowsNoNumber(_ system: MeasurementSystem, _ unit: String) {
        let flour = Ingredient(baseQuantity: 0, unit: unit, name: "plain flour")
        #expect(IngredientLineText.amount(for: flour, scaleFactor: 2, system: system).quantity == nil)
    }

    /// A default would show as the recipe's own amount, and the next save would overwrite the stored text.
    @Test("A saved recipe's unreadable amount is refused", arguments: ["\"2\"", "null", "[]"])
    func savedIngredientsStayStrict(_ amount: String) {
        let data = json(amount)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(Ingredient.self, from: data) }
    }

    @Test("Every field survives both decoders", arguments: [nil, "For the sauce"] as [String?])
    func ingredientsRoundTripUnchanged(_ section: String?) throws {
        let original = Ingredient(baseQuantity: 1.0 / 3, unit: "cup", name: "plain flour, sifted", section: section)
        let data = try JSONEncoder().encode(original)
        for decoder in [JSONDecoder(), BackupCodec.makeDecoder()] {
            let decoded = try decoder.decode(Ingredient.self, from: data)
            #expect(decoded.id == original.id)
            #expect(decoded.baseQuantity == original.baseQuantity)
            #expect(decoded.unit == original.unit)
            #expect(decoded.writtenName == original.writtenName)
            #expect(decoded.section == section)
        }
    }
}
