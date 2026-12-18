import Testing
import CoreData
import Foundation
@testable import RecipeFinder

/// Data contract (Kaizen (d) slice 2): a store written by `RecipeModel 17` and committed in `Fixtures/CoreData`
/// opens through the app's own `PersistenceController` with today's model and keeps every row and stored value.
/// Unlike `CoreDataMigrationTests` (which writes its old store at test time from the bundled `.mom`), the file here
/// is frozen, so editing a shipped model version in place — instead of adding a new version — fails this test.
/// `RecipeModel17.manifest.json` lists the v17 attributes; every one must still exist and hold its value. Dropping
/// a stored attribute on purpose means editing the manifest in the same commit (owner OK in the Log).
/// The fixture is never regenerated: if it is missing, the test writes one and prints it (zlib + base64) in its
/// failure so it can be committed from the CI log.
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

    nonisolated static func uuid(_ seed: String) -> UUID {
        let hex = String(format: "%016llx%016llx", fnv(seed), fnv(seed + "#"))
        let parts = [hex.prefix(8), hex.dropFirst(8).prefix(4), hex.dropFirst(12).prefix(4),
                     hex.dropFirst(16).prefix(4), hex.dropFirst(20).prefix(12)]
        return UUID(uuidString: parts.joined(separator: "-")) ?? UUID()
    }

    /// The full row's id; the sparse row (id only) proves unset optionals survive too.
    nonisolated static func fullRowID(_ entity: String) -> UUID { uuid("\(entity)#full") }
    nonisolated static func sparseRowID(_ entity: String) -> UUID { uuid("\(entity)#sparse") }

    /// A non-default value for every attribute type in the v17 model, derived from entity + attribute name only.
    nonisolated static func value(entity: String, attribute: String, type: String) -> Any? {
        let key = "\(entity).\(attribute)"
        let seed = fnv(key) % 1000
        switch type {
        case "String": return key
        case "UUID": return attribute == "id" ? fullRowID(entity) : uuid(key)
        case "Date": return Date(timeIntervalSinceReferenceDate: 800_000_000 + Double(seed) * 3_600)
        case "Binary": return Data(key.utf8)
        case "Boolean": return true
        case "Integer 16", "Integer 32", "Integer 64": return Int(seed) + 7
        case "Double": return Double(seed) + 0.5
        case "Transformable": return [key, "second"]
        default: return nil
        }
    }

    nonisolated static func matches(_ stored: Any?, _ expected: Any?, type: String) -> Bool {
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

    // MARK: - Writing a fixture (only when none is committed)

    /// Writes the fixture with the bundled v17 model and the app's store options (history tracking on), in one file.
    private static func writeFixture(to url: URL, manifest: Manifest) throws {
        let momd = try #require(Bundle(for: PersistenceController.self).url(forResource: "RecipeModel", withExtension: "momd"))
        let model = try #require(NSManagedObjectModel(contentsOf: momd.appendingPathComponent("\(manifest.model).mom")))
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        try coordinator.addPersistentStore(ofType: NSSQLiteStoreType, configurationName: nil, at: url, options: [
            NSPersistentHistoryTrackingKey: true as NSNumber,
            NSSQLitePragmasOption: ["journal_mode": "DELETE"],
        ])
        let context = NSManagedObjectContext(concurrencyType: .mainQueueConcurrencyType)
        context.persistentStoreCoordinator = coordinator
        for (entityName, attributes) in manifest.entities {
            let entity = try #require(model.entitiesByName[entityName], "\(manifest.model) has no \(entityName)")
            #expect(Set(entity.attributesByName.keys) == Set(attributes.keys), "Manifest differs from \(entityName)")
            let full = NSManagedObject(entity: entity, insertInto: context)
            for (name, type) in attributes {
                full.setValue(value(entity: entityName, attribute: name, type: type), forKey: name)
            }
            let sparse = NSManagedObject(entity: entity, insertInto: context)
            sparse.setValue(sparseRowID(entityName), forKey: "id")
        }
        try context.save()
        try coordinator.remove(try #require(coordinator.persistentStores.first))
    }

    /// Prints the fixture in 4,000-character chunks so the CI log keeps every line.
    private static func recordFixtureForCommit(_ data: Data) throws {
        let packed = try (data as NSData).compressed(using: .zlib) as Data
        let text = packed.base64EncodedString()
        let chunks = stride(from: 0, to: text.count, by: 4_000).map { start in
            String(text.dropFirst(start).prefix(4_000))
        }
        for (index, chunk) in chunks.enumerated() {
            Issue.record("STORE-FIXTURE \(index + 1)/\(chunks.count) \(chunk)")
        }
        Issue.record("No committed store at \(storeFixture.path): commit the STORE-FIXTURE lines (raw deflate) there")
    }

    // MARK: - Tests

    @Test func committedV17StoreOpensWithTheCurrentModelAndKeepsEveryValue() throws {
        let manifest = try Self.manifest()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { _ = try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("RecipeModel.sqlite")

        guard FileManager.default.fileExists(atPath: Self.storeFixture.path) else {
            try Self.writeFixture(to: url, manifest: manifest)
            try Self.recordFixtureForCommit(try Data(contentsOf: url))
            return
        }
        try FileManager.default.copyItem(at: Self.storeFixture, to: url)

        let persistence = PersistenceController(storeURL: url)
        #expect(persistence.isStoreLoaded)
        #expect(persistence.loadError == nil)
        let context = persistence.container.viewContext
        let current = persistence.container.managedObjectModel

        for (entityName, attributes) in manifest.entities.sorted(by: { $0.key < $1.key }) {
            let entity = try #require(current.entitiesByName[entityName], "\(entityName) was dropped from the model")
            let rows = try context.fetch(NSFetchRequest<NSManagedObject>(entityName: entityName))
            let ids = Set(rows.compactMap { $0.value(forKey: "id") as? UUID })
            #expect(ids == [Self.fullRowID(entityName), Self.sparseRowID(entityName)], "\(entityName) lost a row")
            let full = try #require(rows.first(where: { $0.value(forKey: "id") as? UUID == Self.fullRowID(entityName) }))
            for (name, type) in attributes.sorted(by: { $0.key < $1.key }) {
                guard entity.attributesByName[name] != nil else {
                    Issue.record("\(entityName).\(name) was dropped from the model — stored values are lost")
                    continue
                }
                let expected = Self.value(entity: entityName, attribute: name, type: type)
                let stored = full.value(forKey: name)
                #expect(Self.matches(stored, expected, type: type),
                        "\(entityName).\(name): stored \(String(describing: stored)), expected \(String(describing: expected))")
            }
        }
    }

    /// The fixture must really be a v17 store, or the contract above proves nothing about upgrades.
    @Test func committedStoreWasWrittenByModel17() throws {
        try #require(FileManager.default.fileExists(atPath: Self.storeFixture.path), "No committed store fixture")
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(
            ofType: NSSQLiteStoreType, at: Self.storeFixture, options: nil)
        let momd = try #require(Bundle(for: PersistenceController.self).url(forResource: "RecipeModel", withExtension: "momd"))
        let v17 = try #require(NSManagedObjectModel(contentsOf: momd.appendingPathComponent("RecipeModel 17.mom")))
        #expect(v17.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata))
    }

    @Test func everyManifestTypeHasAValue() throws {
        for (entityName, attributes) in try Self.manifest().entities {
            for (name, type) in attributes {
                #expect(Self.value(entity: entityName, attribute: name, type: type) != nil, "\(entityName).\(name): \(type)")
            }
        }
    }
}
