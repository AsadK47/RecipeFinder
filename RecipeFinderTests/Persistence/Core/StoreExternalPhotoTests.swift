import Testing
import CoreData
import Foundation
@testable import RecipeFinder

/// Large photos (`RecipePhotoEntity.data`, `ProfileEntity.imageData`) allow external storage: once big enough Core
/// Data writes them to `.RecipeModel_SUPPORT/_EXTERNAL_DATA` beside the store and keeps only a reference in the
/// database. A store copy that leaves that folder behind has lost the photos, so the pre-upgrade copy
/// (`StoreBackup`) and recovery's set-aside copy (`.corrupt-<time>`) each carry it. Real SQLite stores in a temp
/// folder (Core Data framework exemption).
@MainActor
@Suite struct StoreExternalPhotoTests {
    /// Well over Core Data's external-storage threshold, so the bytes land in `_EXTERNAL_DATA`.
    private static let photo = Data((0..<600_000).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ 7) })
    private static let photoPath = "RecipePhotos/large.jpg"

    @Test func largePhotoIsKeptOutsideTheDatabase() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.storeWithLargePhoto(in: directory)

        let external = StoreBackup.supportFolder(for: storeURL).appendingPathComponent("_EXTERNAL_DATA")
        let files = try FileManager.default.contentsOfDirectory(atPath: external.path)
        #expect(!files.isEmpty, "Core Data should have written the photo to \(external.path)")
        #expect(StoreBackup.supportFolder(for: storeURL).lastPathComponent == ".RecipeModel_SUPPORT")
    }

    @Test func preUpgradeCopyOpensWithItsLargePhotos() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.storeWithLargePhoto(in: directory.appendingPathComponent("Store", isDirectory: true))

        let folder = try #require(
            try StoreBackup.backUp(storeURL: storeURL, into: directory.appendingPathComponent("StoreBackups"))
        )
        // The live store is gone: the copy must stand on its own.
        try FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())

        let copiedSupport = folder.appendingPathComponent(".RecipeModel_SUPPORT", isDirectory: true)
        try #require(FileManager.default.fileExists(atPath: copiedSupport.path), "the copy left the photo folder behind")
        #expect(try Self.photoBytes(inStoreAt: folder.appendingPathComponent("RecipeModel.sqlite")) == Self.photo)
    }

    @Test func setAsideCopyKeepsItsLargePhotosAndTheFreshStoreStartsWithout() throws {
        let directory = try Self.makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = try Self.storeWithLargePhoto(in: directory)

        // The first open fails unlocked with sync off → the store is moved aside and a fresh one opens.
        let opens = OpenCounter()
        let controller = PersistenceController(storeURL: storeURL, loadStores: opens.failFirst)
        #expect(controller.isStoreLoaded)
        #expect(opens.count == 2)
        #expect(Self.photoRows(in: controller.container.viewContext).isEmpty)

        let preserved = try #require(
            try FileManager.default.contentsOfDirectory(atPath: directory.path)
                .first { $0.hasPrefix("RecipeModel.sqlite.corrupt-") && !$0.hasSuffix("-wal") && !$0.hasSuffix("-shm") }
        )
        let suffix = String(preserved.dropFirst("RecipeModel.sqlite".count))
        let preservedSupport = directory.appendingPathComponent(".RecipeModel_SUPPORT" + suffix, isDirectory: true)
        try #require(FileManager.default.fileExists(atPath: preservedSupport.path), "recovery left the photo folder behind")

        // Rescue: put the set-aside files back under their own names in a new folder and open them.
        let rescue = directory.appendingPathComponent("Rescue", isDirectory: true)
        try FileManager.default.createDirectory(at: rescue, withIntermediateDirectories: true)
        for sidecar in ["", "-wal", "-shm"] {
            let source = directory.appendingPathComponent(preserved + sidecar)
            guard FileManager.default.fileExists(atPath: source.path) else { continue }
            try FileManager.default.copyItem(at: source, to: rescue.appendingPathComponent("RecipeModel.sqlite" + sidecar))
        }
        try FileManager.default.copyItem(at: preservedSupport, to: rescue.appendingPathComponent(".RecipeModel_SUPPORT"))
        #expect(try Self.photoBytes(inStoreAt: rescue.appendingPathComponent("RecipeModel.sqlite")) == Self.photo)
    }

    // MARK: - Helpers

    /// Fails the first open as an unreadable store would; later opens are real.
    @MainActor private final class OpenCounter {
        private(set) var count = 0
        func failFirst(
            _ container: NSPersistentContainer, _ done: @escaping (NSPersistentStoreDescription, (any Error)?) -> Void
        ) {
            count += 1
            guard count > 1 else {
                guard let description = container.persistentStoreDescriptions.first else {
                    Issue.record("The container has no store description to open")
                    return
                }
                done(description, NSError(domain: "StoreExternalPhotoTests", code: 1))
                return
            }
            container.loadPersistentStores(completionHandler: done)
        }
    }

    private static func makeDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    /// A real store in `folder` holding one large photo row, closed (WAL checkpointed) before it is returned.
    private static func storeWithLargePhoto(in folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("RecipeModel.sqlite")
        let writer = PersistenceController(storeURL: url)
        try #require(writer.isStoreLoaded)
        let context = writer.container.viewContext
        let row = NSEntityDescription.insertNewObject(forEntityName: RecipePhotoSync.entityName, into: context)
        row.setValue(UUID(), forKey: "id")
        row.setValue(photoPath, forKey: "path")
        row.setValue(photo, forKey: "data")
        row.setValue(Date(timeIntervalSince1970: 1_766_000_000), forKey: "updatedAt")
        try context.save()
        try close(writer)
        return url
    }

    private static func photoBytes(inStoreAt url: URL) throws -> Data? {
        let reader = PersistenceController(storeURL: url)
        try #require(reader.isStoreLoaded)
        defer { try? close(reader) }
        let rows = photoRows(in: reader.container.viewContext)
        #expect(rows.count == 1)
        return rows.first?.value(forKey: "data") as? Data
    }

    private static func photoRows(in context: NSManagedObjectContext) -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: RecipePhotoSync.entityName)
        request.returnsObjectsAsFaults = false
        do {
            return try context.fetch(request)
        } catch {
            Issue.record("Photo fetch failed: \(error)")
            return []
        }
    }

    private static func close(_ controller: PersistenceController) throws {
        let coordinator = controller.container.persistentStoreCoordinator
        for store in coordinator.persistentStores { try coordinator.remove(store) }
    }
}
