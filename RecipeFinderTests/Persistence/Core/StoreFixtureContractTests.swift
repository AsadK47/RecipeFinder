import Testing
import CoreData
import CryptoKit
import Foundation
@testable import RecipeFinder

/// Data contract (Kaizen (d) slice 2): a store written by `RecipeModel 17` and committed in `Fixtures/CoreData`
/// opens through the app's own `PersistenceController` with today's model and keeps every row and stored value.
/// Unlike `CoreDataMigrationTests` (which writes its old store at test time from the bundled `.mom`), the file here
/// is frozen, so editing a shipped model version in place — instead of adding a new version — fails this test.
///
/// The fixture was written once on CI (Build & Test 50317388118, 2026-12-18) by the bundled `RecipeModel 17.mom`
/// with history tracking on, then `Recipe.ingredients` / `dietaryInfo` were set to real JSON so the app's read path
/// decodes it. Both files are pinned by SHA-256: **never regenerate or edit them** — a cook's v17 store on a phone
/// can't be regenerated either. When this fails, fix the model (revert an in-place edit, add a new model version,
/// rename with a renaming identifier), not the fixture. Each value is derived from entity + attribute name
/// (`value(entity:attribute:type:)`); `RecipeModel17.manifest.json` lists the v17 attributes.
@MainActor
@Suite struct StoreFixtureContractTests {

    // MARK: - Fixture files

    nonisolated private static var fixtureDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/CoreData")
    }

    private static var storeFixture: URL { fixtureDirectory.appendingPathComponent("RecipeModel17.sqlite") }
    private static var manifestFile: URL { fixtureDirectory.appendingPathComponent("RecipeModel17.manifest.json") }

    private static let pinnedHashes = [
        "RecipeModel17.sqlite": "f37d5ceda9737e771c327f66662d99a2fcbe9509eb32fdb7e98d69fa41ccd00d",
        "RecipeModel17.manifest.json": "221e4fb4dc301d05ee85fda0ec6275344f2cbb24855fd7a6f3577ba16fde0fca",
    ]

    private static let neverRegenerate = "a cook's v17 store can't be regenerated: revert any in-place edit of "
        + "RecipeModel 17 and add a new model version instead; never rewrite Fixtures/CoreData"

    struct Manifest: Decodable {
        let model: String
        /// Entity name → attribute name → Core Data attribute type as the `.xcdatamodel` spells it.
        let entities: [String: [String: String]]
    }

    private static func manifest() throws -> Manifest {
        try JSONDecoder().decode(Manifest.self, from: try Data(contentsOf: manifestFile))
    }

    // MARK: - Deterministic values

    /// FNV-1a: stable across launches, unlike `Hasher`.
    nonisolated static func fnv(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 { hash = (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3 }
        return hash
    }

    nonisolated static func uuid(_ seed: String) -> UUID? {
        let hex = String(format: "%016llx%016llx", fnv(seed), fnv(seed + "#"))
        let parts = [hex.prefix(8), hex.dropFirst(8).prefix(4), hex.dropFirst(12).prefix(4),
                     hex.dropFirst(16).prefix(4), hex.dropFirst(20).prefix(12)]
        return UUID(uuidString: parts.joined(separator: "-"))
    }

    /// The full row's id; the sparse row (id only) proves unset optional objects stay nil.
    nonisolated static func fullRowID(_ entity: String) -> UUID? { uuid("\(entity)#full") }
    nonisolated static func sparseRowID(_ entity: String) -> UUID? { uuid("\(entity)#sparse") }

    /// JSON the app decodes (`PersistenceController.mapToRecipeModel`), written into the fixture after generation.
    nonisolated static let ingredientsJSON = #"[{"id":"22222222-2222-4222-8222-222222222222","baseQuantity":0.5,"unit":"kg","name":"chicken thighs","section":"For the traybake"}]"#
    nonisolated static let dietaryInfoJSON = #"{"isVegetarian":false,"isVegan":false,"isGlutenFree":true,"isDairyFree":true,"isNutFree":true,"isLowCarb":false,"isKeto":false}"#

    /// A non-default value for every attribute type in the v17 model, derived from entity + attribute name only.
    nonisolated static func value(entity: String, attribute: String, type: String) -> Any? {
        let key = "\(entity).\(attribute)"
        let seed = fnv(key) % 1000
        switch (key, type) {
        case ("Recipe.ingredients", _): return Data(ingredientsJSON.utf8)
        case ("Recipe.dietaryInfo", _): return Data(dietaryInfoJSON.utf8)
        case (_, "String"): return key
        case (_, "UUID"): return attribute == "id" ? fullRowID(entity) : uuid(key)
        case (_, "Date"): return Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(seed) * 3_600)
        case (_, "Binary"): return Data(key.utf8)
        case (_, "Boolean"): return true
        case (_, "Integer 16"), (_, "Integer 32"), (_, "Integer 64"): return Int(seed) + 7
        case (_, "Double"): return Double(seed) + 0.5
        case (_, "Transformable"): return [key, "second"]
        default: return nil
        }
    }

    nonisolated static func matches(_ stored: Any?, _ expected: Any?, type: String) -> Bool {
        guard stored != nil, expected != nil else { return false }
        switch type {
        case "String": return stored as? String == expected as? String
        case "UUID": return stored as? UUID == expected as? UUID
        case "Date": return stored as? Date == expected as? Date
        case "Binary": return stored as? Data == expected as? Data
        case "Boolean": return stored as? Bool == expected as? Bool
        case "Integer 16", "Integer 32", "Integer 64": return stored as? Int == expected as? Int
        case "Double": return stored as? Double == expected as? Double
        case "Transformable": return stored as? [String] == expected as? [String]
        default: return false
        }
    }

    nonisolated static let attributeTypes: [String: NSAttributeType] = [
        "String": .stringAttributeType, "UUID": .UUIDAttributeType, "Date": .dateAttributeType,
        "Binary": .binaryDataAttributeType, "Boolean": .booleanAttributeType, "Integer 16": .integer16AttributeType,
        "Integer 32": .integer32AttributeType, "Integer 64": .integer64AttributeType, "Double": .doubleAttributeType,
        "Transformable": .transformableAttributeType,
    ]

    /// Types whose unset value is nil (not a scalar default such as 0 or NO).
    nonisolated static let objectTypes: Set<String> = ["String", "UUID", "Date", "Binary", "Transformable"]

    /// The current name of a v17 entity or property: itself, or the one whose renaming identifier points at it.
    nonisolated static func currentName(of v17Name: String, among candidates: [String: String?]) -> String? {
        if candidates[v17Name] != nil { return v17Name }
        return candidates.first { $0.value == v17Name }?.key
    }

    // MARK: - Opening the fixture

    /// A copy of the fixture in `folder`, so no read ever touches (or turns WAL on in) the committed file.
    private static func copyFixture(into folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("RecipeModel.sqlite")
        try FileManager.default.copyItem(at: storeFixture, to: url)
        return url
    }

    /// A copy of the fixture opened the way the app opens its store.
    private static func openCopy(in folder: URL) throws -> PersistenceController {
        PersistenceController(storeURL: try copyFixture(into: folder))
    }

    /// Closes the store before deleting its folder, so SQLite never writes to an unlinked file.
    private static func close(_ persistence: PersistenceController?, removing folder: URL) {
        if let coordinator = persistence?.container.persistentStoreCoordinator {
            for store in coordinator.persistentStores {
                do { try coordinator.remove(store) } catch { /* the folder goes next anyway */ }
            }
        }
        do { try FileManager.default.removeItem(at: folder) } catch { /* temp folder; the OS clears it */ }
    }

    // MARK: - Tests

    @Test func fixtureFilesAreUnchanged() throws {
        for (name, pinned) in Self.pinnedHashes.sorted(by: { $0.key < $1.key }) {
            let data = try Data(contentsOf: Self.fixtureDirectory.appendingPathComponent(name))
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            #expect(hash == pinned, "\(name) changed — \(Self.neverRegenerate)")
        }
    }

    /// The fixture must really be a store the shipped v17 model wrote, and the manifest must list that model's
    /// attributes, or the contract below proves nothing.
    @Test func committedStoreWasWrittenByModel17() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { Self.close(nil, removing: folder) }
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(
            ofType: NSSQLiteStoreType, at: try Self.copyFixture(into: folder), options: nil)
        let momd = try #require(Bundle(for: PersistenceController.self).url(forResource: "RecipeModel", withExtension: "momd"))
        let v17 = try #require(NSManagedObjectModel(contentsOf: momd.appendingPathComponent("RecipeModel 17.mom")))
        #expect(v17.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata),
                "RecipeModel 17.mom no longer matches the store it wrote — \(Self.neverRegenerate)")

        let manifest = try Self.manifest()
        #expect(Set(manifest.entities.keys) == Set(v17.entitiesByName.keys))
        for (name, entity) in v17.entitiesByName {
            let listed = manifest.entities[name] ?? [:]
            #expect(Set(listed.keys) == Set(entity.attributesByName.keys), "Manifest differs from v17 \(name)")
            for (attribute, type) in listed {
                #expect(entity.attributesByName[attribute]?.attributeType == Self.attributeTypes[type],
                        "Manifest type of \(name).\(attribute) differs from v17")
            }
        }
    }

    @Test func storeOpensWithoutRecovery() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = try Self.openCopy(in: folder)
        defer { Self.close(persistence, removing: folder) }

        #expect(persistence.isStoreLoaded)
        #expect(persistence.loadError == nil)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(files.filter { $0.contains(".corrupt-") }.isEmpty,
                "Recovery moved the v17 store aside (\(files)) — \(Self.neverRegenerate)")
    }

    @Test func everyV17RowAndValueSurvives() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = try Self.openCopy(in: folder)
        defer { Self.close(persistence, removing: folder) }
        let context = persistence.container.viewContext
        let current = persistence.container.managedObjectModel
        let entityNames = Dictionary(uniqueKeysWithValues: current.entities.compactMap { entity in
            entity.name.map { ($0, entity.renamingIdentifier) }
        })

        for (v17Entity, attributes) in try Self.manifest().entities.sorted(by: { $0.key < $1.key }) {
            let name = try #require(Self.currentName(of: v17Entity, among: entityNames),
                                    "\(v17Entity) was dropped from the model — \(Self.neverRegenerate)")
            let entity = try #require(current.entitiesByName[name])
            let rows = try context.fetch(NSFetchRequest<NSManagedObject>(entityName: name))
            let ids = Set(rows.compactMap { $0.value(forKey: "id") as? UUID })
            let expectedIDs = Set([Self.fullRowID(v17Entity), Self.sparseRowID(v17Entity)].compactMap { $0 })
            #expect(expectedIDs.count == 2 && ids == expectedIDs, "\(v17Entity) lost a row — \(Self.neverRegenerate)")
            let full = try #require(rows.first(where: { $0.value(forKey: "id") as? UUID == Self.fullRowID(v17Entity) }))
            let sparse = try #require(rows.first(where: { $0.value(forKey: "id") as? UUID == Self.sparseRowID(v17Entity) }))
            let attributeNames = entity.attributesByName.mapValues { $0.renamingIdentifier }

            for (v17Attribute, type) in attributes.sorted(by: { $0.key < $1.key }) {
                guard let attribute = Self.currentName(of: v17Attribute, among: attributeNames) else {
                    Issue.record("\(v17Entity).\(v17Attribute) was dropped from the model — \(Self.neverRegenerate)")
                    continue
                }
                #expect(entity.attributesByName[attribute]?.attributeType == Self.attributeTypes[type],
                        "\(v17Entity).\(v17Attribute) changed type from \(type)")
                if Self.objectTypes.contains(type), v17Attribute != "id" {
                    #expect(sparse.value(forKey: attribute) == nil, "\(v17Entity).\(v17Attribute): unset value came back set")
                }
                let expected = Self.value(entity: v17Entity, attribute: v17Attribute, type: type)
                let stored = full.value(forKey: attribute)
                #expect(Self.matches(stored, expected, type: type),
                        "\(v17Entity).\(v17Attribute): stored \(String(describing: stored)), expected \(String(describing: expected))")
            }
        }
    }

    /// The cook sees the v17 recipe through the app's own read path, not only as raw values.
    @Test func v17RecipeReadsBackInTheApp() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = try Self.openCopy(in: folder)
        defer { Self.close(persistence, removing: folder) }
        let id = try #require(Self.fullRowID("Recipe"))

        let recipe = try #require(persistence.fetchRecipes().first { $0.id == id })
        #expect(recipe.name == "Recipe.name")
        #expect(recipe.ingredients.map(\.baseQuantity) == [0.5])
        #expect(recipe.ingredients.first?.section == "For the traybake")
        #expect(recipe.instructions == ["Recipe.instructions", "second"])
        #expect(recipe.sourceText == "Recipe.sourceText")
        #expect(recipe.dietaryInfo.isGlutenFree)
    }

    /// A store opened without history tracking after having it goes read-only (root CLAUDE.md): the upgraded
    /// store must still take a write.
    @Test func upgradedStoreStillSaves() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let persistence = try Self.openCopy(in: folder)
        defer { Self.close(persistence, removing: folder) }
        let context = persistence.container.viewContext
        let row = NSEntityDescription.insertNewObject(forEntityName: "ShoppingStoreEntity", into: context)
        let id = UUID()
        row.setValue(id, forKey: "id")
        row.setValue("Corner shop", forKey: "name")

        try context.save()

        let request = NSFetchRequest<NSManagedObject>(entityName: "ShoppingStoreEntity")
        #expect(try context.fetch(request).count == 3)
    }

    @Test func everyManifestTypeHasAValue() throws {
        for (entityName, attributes) in try Self.manifest().entities {
            for (name, type) in attributes {
                #expect(Self.value(entity: entityName, attribute: name, type: type) != nil, "\(entityName).\(name): \(type)")
            }
        }
    }

    @Test func renamedNamesResolveThroughTheirRenamingIdentifier() {
        #expect(Self.currentName(of: "sourceText", among: ["sourceText": nil]) == "sourceText")
        #expect(Self.currentName(of: "sourceText", among: ["originalText": "sourceText"]) == "originalText")
        #expect(Self.currentName(of: "sourceText", among: ["notes": nil]) == nil)
    }
}
