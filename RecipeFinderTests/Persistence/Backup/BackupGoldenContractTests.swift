import Testing
import Foundation
@testable import RecipeFinder

/// Data contract (Kaizen (d)): committed backups in `Fixtures/Backup` (`golden-<YYYY-MM-DD>.recipefinderbackup`) are
/// restored into an empty Core Data library, the app is "relaunched" from the store alone (fresh `LocalStore`, so no
/// kept-copy blob stands in), and the export must still hold every key and value of each golden. The newest golden
/// fills every field of every store with a non-default value, so it must also come back exactly and name every
/// stored property. Goldens are never rewritten: a cook's old backup is fixed too. A new field gets a new dated golden.
@MainActor
@Suite struct BackupGoldenContractTests {

    // MARK: - Goldens

    nonisolated private static var fixtureDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/Backup")
    }

    /// File names sort by date, so the last is the newest.
    nonisolated static let goldenNames: [String] = {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: fixtureDirectory.path)) ?? []
        return files.filter { $0.hasPrefix("golden-") && $0.hasSuffix(".\(BackupCodec.fileExtension)") }.sorted()
    }()

    private static func golden(_ name: String) throws -> Data {
        try Data(contentsOf: fixtureDirectory.appendingPathComponent(name))
    }

    private static func newestGolden() throws -> Data {
        try golden(try #require(goldenNames.last, "No golden backup in \(fixtureDirectory.path)"))
    }

    // MARK: - Library on Core Data

    /// Every store on one in-memory Core Data controller; schedulers are fakes so restore never reaches the real
    /// notification centre.
    @MainActor
    struct Library {
        let service: BackupService
        let shopping: ShoppingListManager
        let storage: LocalStore

        init(persistence: PersistenceController) throws {
            storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
            let badges = BadgeManager(storage: storage, badgeStore: CoreDataEarnedBadgeStore(persistence: persistence))
            shopping = ShoppingListManager(
                storage: storage, shoppingListStore: CoreDataShoppingListStore(persistence: persistence),
                badgeManager: badges)
            service = BackupService(
                recipeStore: persistence,
                shopping: shopping,
                kitchen: TestManagers.kitchen(
                    storage: storage, kitchenStore: CoreDataKitchenStore(persistence: persistence)),
                mealPlans: TestManagers.mealPlanning(
                    storage: storage, mealPlanStore: CoreDataMealPlanStore(persistence: persistence),
                    badgeManager: badges, reminders: FakeMealReminderScheduler(),
                    planNudges: FakePlanNudgeScheduler()),
                badges: badges,
                collections: CollectionManager(
                    storage: storage, collectionStore: CoreDataCollectionStore(persistence: persistence)),
                streak: CookingStreakManager(
                    storage: storage, cookDateStore: CoreDataCookDateStore(persistence: persistence),
                    reminders: CookingStreakManagerTests.FakeStreakReminderScheduler()),
                storage: storage
            )
        }
    }

    /// Restore into an empty library, then export from a second set of managers that reads only the store.
    private static func restoreAndRelaunch(_ data: Data) throws -> Data {
        let persistence = PersistenceController(inMemory: true)
        try Library(persistence: persistence).service.importData(data)
        return try Library(persistence: persistence).service.exportData().data
    }

    // MARK: - JSON helpers

    /// The JSON object without `exportedAt`, which a fresh export stamps with now.
    private static func comparable(_ data: Data) throws -> [String: Any] {
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "exportedAt")
        return object
    }

    /// Paths where `expected` holds a key or value `actual` lacks; arrays compare position by position.
    static func missing(_ expected: Any, in actual: Any, path: String = "") -> [String] {
        switch (expected, actual) {
        case let (e as [String: Any], a as [String: Any]):
            return e.sorted { $0.key < $1.key }.flatMap { key, value -> [String] in
                let child = path.isEmpty ? key : "\(path).\(key)"
                guard let other = a[key] else { return [child] }
                return missing(value, in: other, path: child)
            }
        case let (e as [Any], a as [Any]):
            guard e.count == a.count else { return ["\(path) (\(e.count) items, got \(a.count))"] }
            return zip(e, a).enumerated().flatMap { missing($1.0, in: $1.1, path: "\(path)[\($0)]") }
        default:
            return (expected as AnyObject).isEqual(actual) ? [] : ["\(path) (\(expected) → \(actual))"]
        }
    }

    /// A value's stored property names, as its JSON keys spell them (`Ingredient._name` is written as "name").
    static func fieldNames(_ value: Any) -> Set<String> {
        Set(Mirror(reflecting: value).children.compactMap(\.label).map { $0.hasPrefix("_") ? String($0.dropFirst()) : $0 })
    }

    // MARK: - Contracts

    @Test(arguments: goldenNames)
    func goldenRestoresWithEveryKeyAndValue(name: String) throws {
        let golden = try Self.golden(name)
        let exported = try Self.restoreAndRelaunch(golden)
        let lost = Self.missing(try Self.comparable(golden), in: try Self.comparable(exported))
        #expect(lost == [], "\(name): restored library lost \(lost)")
    }

    @Test func newestGoldenComesBackExactly() throws {
        let golden = try Self.newestGolden()
        let exported = try Self.restoreAndRelaunch(golden)
        let extra = Self.missing(try Self.comparable(exported), in: try Self.comparable(golden))
        #expect(extra == [], "Export holds \(extra) the newest golden lacks — add a new dated golden")
    }

    @Test func newestGoldenCodecRoundTripIsExact() throws {
        let golden = try Self.newestGolden()
        let written = try BackupCodec.encode(BackupCodec.decode(golden))
        let lost = Self.missing(try Self.comparable(golden), in: try Self.comparable(written))
        let extra = Self.missing(try Self.comparable(written), in: try Self.comparable(golden))
        #expect(lost == [], "Decoding lost \(lost)")
        #expect(extra == [], "Encoding added \(extra)")
    }

    /// Catches a new optional field too: nil is never encoded, so only the stored properties can show it's missing.
    @Test func newestGoldenNamesEveryStoredField() throws {
        let data = try Self.newestGolden()
        let archive = try BackupCodec.decode(data)
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        func object(_ key: String) throws -> [String: Any] {
            try #require((json[key] as? [[String: Any]])?.first, "golden has no \(key)")
        }
        let recipeJSON = try object("recipes")
        let ingredientJSON = try #require((recipeJSON["ingredients"] as? [[String: Any]])?.first)
        let dietJSON = try #require(recipeJSON["dietaryInfo"] as? [String: Any])
        let badgeJSON = try #require((json["badges"] as? [String: [String: Any]])?.values.first)

        let recipe = try #require(archive.recipes.first)
        let pairs: [(String, Any, [String: Any])] = [
            ("archive", archive, json),
            ("recipe", recipe, recipeJSON),
            ("ingredient", try #require(recipe.ingredients.first), ingredientJSON),
            ("dietaryInfo", recipe.dietaryInfo, dietJSON),
            ("shopping item", try #require(archive.shoppingList.first), try object("shoppingList")),
            ("kitchen item", try #require(archive.kitchenItems.first), try object("kitchenItems")),
            ("inventory item", try #require(archive.kitchenInventory.first), try object("kitchenInventory")),
            ("meal plan", try #require(archive.mealPlans.first), try object("mealPlans")),
            ("badge", try #require(archive.badges.values.first), badgeJSON),
            ("collection", try #require(archive.collections.first), try object("collections")),
        ]
        for (label, value, jsonObject) in pairs {
            let unnamed = Self.fieldNames(value).subtracting(jsonObject.keys).sorted()
            #expect(unnamed == [], "\(label): the newest golden lacks \(unnamed) — add a new dated golden")
        }
    }

    // MARK: - Helpers' own behaviour

    @Test func missingNamesLostKeysChangedValuesAndShortArrays() {
        let expected: [String: Any] = ["a": 1, "b": ["c": "x"], "d": [1, 2]]
        let actual: [String: Any] = ["b": ["c": "y"], "d": [1]]
        #expect(Self.missing(expected, in: actual) == ["a", "b.c (x → y)", "d (2 items, got 1)"])
        #expect(Self.missing(expected, in: expected) == [])
    }

    @Test func fieldNamesSpellIngredientNameAsWritten() {
        let names = Self.fieldNames(Ingredient(baseQuantity: 1, unit: "g", name: "salt"))
        #expect(names == ["id", "baseQuantity", "unit", "name", "section"])
    }
}
