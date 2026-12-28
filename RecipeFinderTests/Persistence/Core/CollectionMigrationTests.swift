import Testing
import CoreData
import Foundation
@testable import RecipeFinder

/// Collection fake: an array, with switches to make reads or writes fail like a broken store.
@MainActor
final class InMemoryCollectionStore: CollectionStoring {
    var collections: [RecipeCollection]
    var failWrites = false
    var failNextReplace = false
    var failReads = false
    /// Accepts writes but silently keeps nothing, so the re-read check is what catches it.
    var dropWrites = false
    var unreadableListIDs: Set<UUID> = []

    init(_ collections: [RecipeCollection] = []) { self.collections = collections }

    func fetchCollections() throws -> [RecipeCollection] {
        if failReads { throw CollectionStoreError.storeUnavailable }
        return collections
    }

    func replaceCollections(with replacement: [RecipeCollection]) throws {
        if failWrites || failNextReplace {
            failNextReplace = false
            throw CollectionStoreError.storeUnavailable
        }
        if !dropWrites { collections = replacement }
    }

    func repairUnreadableLists(from source: [RecipeCollection]) throws {
        if failWrites { throw CollectionStoreError.storeUnavailable }
        collections = BackupMerge.fillingLists(unreadableListIDs, in: collections, from: source)
        unreadableListIDs.subtract(source.filter { !$0.recipeIDs.isEmpty }.map(\.id))
    }
}

/// Moving the collections blob out of `LocalStore` into `CollectionEntity` (Data safety 1/4, slice 3b).
@MainActor
@Suite struct CollectionMigrationTests {
    private let blobKey = Constants.UserDefaultsKeys.collections
    private let storage = LocalStore(userDefaults: UserDefaults(suiteName: UUID().uuidString)!)
    private let soups = RecipeCollection(name: "Soups", colorName: .green, recipeIDs: [UUID(), UUID()],
                                         createdAt: Date(timeIntervalSinceReferenceDate: 800_000_000))
    private let baking = RecipeCollection(name: "Baking", colorName: .orange, recipeIDs: [UUID()],
                                          createdAt: Date(timeIntervalSinceReferenceDate: 800_100_000))
    private var both: [RecipeCollection] { [soups, baking] }

    private func writeBlob(_ collections: [RecipeCollection]) {
        storage.setEncodable(collections, forKey: blobKey)
    }

    private func keptCopy() -> [RecipeCollection]? {
        storage.decodable([RecipeCollection].self, forKey: blobKey)
    }

    private func migrated() -> Bool {
        storage.bool(forKey: MirroredSnapshot<RecipeCollection>.flagKey(for: blobKey))
    }

    private func manager(_ store: any CollectionStoring) -> CollectionManager {
        CollectionManager(storage: storage, collectionStore: store)
    }

    // MARK: - iCloud sync (Data safety 2/4)

    @Test func withSyncOnACollectionAnotherDeviceAddedIsKept() {
        writeBlob([soups])
        let store = InMemoryCollectionStore()
        _ = manager(store)
        store.collections.append(baking)   // arrived from another device
        storage.set(true, forKey: SyncPreference.key)
        let sut = manager(store)
        #expect(sut.collections == both)
        #expect(store.collections == both)
        #expect(keptCopy() == both)
    }

    // MARK: - Migration

    @Test func everyBlobCollectionBecomesARowInOrderAndTheKeyIsMarked() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        #expect(store.collections == both)
        #expect(sut.collections == both)
        #expect(migrated())
    }

    @Test func theOldBlobIsKeptForOneRelease() {
        writeBlob(both)
        _ = manager(InMemoryCollectionStore())
        #expect(keptCopy() == both)
    }

    @Test func aMigratedKeyIsNotCopiedAgain() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        _ = manager(store)
        store.failWrites = true   // a second copy would throw and fall back to the blob
        let again = manager(store)
        #expect(again.collections == both)
        #expect(migrated())
    }

    @Test func noBlobMeansNothingToMoveAndIsMarked() {
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        #expect(sut.collections.isEmpty)
        #expect(migrated())
    }

    @Test func aCorruptBlobIsKeptAsideAndTheStoreIsLeftAlone() {
        storage.set(Data("not json".utf8), forKey: blobKey)
        let store = InMemoryCollectionStore([soups])
        let sut = manager(store)
        #expect(sut.collections == [soups])
        #expect(store.collections == [soups])
        #expect(storage.data(forKey: blobKey + ".corrupt") == Data("not json".utf8))
    }

    @Test func aFailedWriteLeavesTheKeyUnmarkedAndTheCookKeepsTheirCollections() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        store.failWrites = true
        let sut = manager(store)
        #expect(!migrated())
        #expect(sut.collections == both)
    }

    @Test func aWriteThatDoesNotStickFailsTheCheck() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        store.dropWrites = true
        let sut = manager(store)
        #expect(!migrated())
        #expect(sut.collections == both)
    }

    @Test func aRetryAfterAHalfFinishedRunDoesNotDuplicate() {
        writeBlob(both)
        let store = InMemoryCollectionStore([soups])   // first run saved one row, then the app died
        let sut = manager(store)
        #expect(store.collections == both)
        #expect(sut.collections == both)
    }

    // MARK: - Changes while the store can't be used

    @Test func editsMadeWhileTheStoreCouldNotBeWrittenAreMovedNextLaunchWithoutDuplicates() {
        let store = InMemoryCollectionStore()
        _ = manager(store)                     // empty store, migrated
        store.collections = both
        store.failWrites = true
        let broken = manager(store)
        broken.rename(soups, to: "Winter soups")
        broken.createCollection(name: "Quick", color: .red)

        store.failWrites = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.map(\.name) == ["Winter soups", "Baking", "Quick"])
        #expect(store.collections.map(\.name) == ["Winter soups", "Baking", "Quick"])
        #expect(migrated())
    }

    @Test func aDeleteMadeWhileTheStoreCannotBeReadStaysDeleted() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        _ = manager(store)
        store.failReads = true
        let broken = manager(store)
        #expect(broken.collections == both)   // kept copy is current
        broken.delete(soups)

        store.failReads = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections == [baking])
        #expect(store.collections == [baking])
    }

    @Test func aSingleRenameWhoseSaveFailsIsKeptNextLaunch() {
        writeBlob(both)
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        store.failWrites = true
        sut.rename(soups, to: "Winter soups")

        store.failWrites = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.map(\.name) == ["Winter soups", "Baking"])
        #expect(store.collections.map(\.name) == ["Winter soups", "Baking"])
    }

    @Test func anUnreadableStoreWithNoKeptCopyIsNeverOverwritten() {
        let store = InMemoryCollectionStore(both)   // e.g. kept copy was corrupt and set aside
        _ = manager(store)
        store.failReads = true
        let broken = manager(store)
        #expect(broken.collections.isEmpty)
        broken.createCollection(name: "Quick")
        broken.purge(recipeID: soups.recipeIDs[0])

        store.failReads = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections == both)
        #expect(store.collections == both)
    }

    @Test func aChangeWhoseSaveFailsIsKeptNextLaunch() {
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        store.failWrites = true
        sut.createCollection(name: "Weeknight")

        store.failWrites = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.map(\.name) == ["Weeknight"])
        #expect(store.collections.map(\.name) == ["Weeknight"])
    }

    @Test func aStoreThatComesBackEmptyIsRefilledFromTheKeptCopy() {
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        sut.createCollection(name: "Weeknight")   // after the move: the kept copy must stay current
        store.collections = []                     // recovery replaced an unreadable store with an empty one
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.map(\.name) == ["Weeknight"])
        #expect(store.collections.map(\.name) == ["Weeknight"])
    }

    @Test func aKeptCopyNewerThanTheStoreWinsNextLaunch() {
        // The app was killed between writing the kept copy and the store, or an older blob-only build ran in between.
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        sut.createCollection(name: "Weeknight")
        var renamed = sut.collections
        renamed[0].name = "School nights"
        writeBlob(renamed)
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections == renamed)
        #expect(store.collections == renamed)
    }

    @Test func deletingTheLastCollectionIsNotUndoneByTheRefill() {
        let store = InMemoryCollectionStore([soups])
        let sut = manager(store)
        sut.delete(soups)
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.isEmpty)
    }

    // MARK: - Manager on entities

    @Test func editsGoToTheStoreAndTheKeptCopy() {
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        sut.createCollection(name: "Weeknight", color: .teal)
        sut.recolor(sut.collections[0], to: .pink)
        #expect(store.collections == sut.collections)
        #expect(keptCopy() == sut.collections)
        #expect(store.collections.first?.colorName == .pink)
    }

    @Test func removeAllCollectionsEmptiesTheStore() {
        let store = InMemoryCollectionStore(both)
        let sut = manager(store)
        sut.removeAllCollections()
        #expect(sut.collections.isEmpty)
        #expect(store.collections.isEmpty)
        #expect(manager(store).collections.isEmpty)
    }

    @Test func resetAsSettingsRunsItClearsCollections() {
        // ResetSettingsView: LocalStore.clearAll() (drops blob + flag), then removeAllCollections().
        writeBlob(both)
        let store = InMemoryCollectionStore()
        let sut = manager(store)
        storage.clearAll()
        sut.removeAllCollections()
        #expect(sut.collections.isEmpty)
        #expect(manager(store).collections.isEmpty)
    }

    @Test func aResetWhoseDeleteFailsIsFinishedNextLaunch() {
        let store = InMemoryCollectionStore(both)
        let sut = manager(store)
        store.failWrites = true
        sut.removeAllCollections()
        #expect(sut.collections.isEmpty)

        store.failWrites = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.isEmpty)
        #expect(store.collections.isEmpty)
    }

    @Test func collectionsMadeAfterAFailedResetSurviveTheRetriedWipe() {
        let store = InMemoryCollectionStore(both)
        let sut = manager(store)
        store.failWrites = true
        sut.removeAllCollections()
        sut.createCollection(name: "Fresh start")

        store.failWrites = false
        let nextLaunch = manager(store)
        #expect(nextLaunch.collections.map(\.name) == ["Fresh start"])
        #expect(store.collections.map(\.name) == ["Fresh start"])
    }

    // MARK: - Core Data store (framework exemption: in-memory SQLite, like CoreDataStorePersistenceTests)

    @Test func coreDataStoreRoundTripsEveryFieldInOrder() throws {
        let sut = CoreDataCollectionStore(persistence: PersistenceController(inMemory: true))
        try sut.replaceCollections(with: [baking, soups])
        #expect(try sut.fetchCollections() == [baking, soups])
        try sut.replaceCollections(with: [soups, baking])
        #expect(try sut.fetchCollections() == [soups, baking])
    }

    @Test func coreDataStoreUpdatesRowsInPlaceAndDropsRemovedOnes() throws {
        let persistence = PersistenceController(inMemory: true)
        let sut = CoreDataCollectionStore(persistence: persistence)
        try sut.replaceCollections(with: both)
        var renamed = soups
        renamed.name = "Winter soups"
        renamed.recipeIDs.append(UUID())
        try sut.replaceCollections(with: [renamed])
        #expect(try sut.fetchCollections() == [renamed])
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        let rows = try persistence.container.viewContext.fetch(request)
        #expect(rows.count == 1)
        #expect(rows.first?.value(forKey: "name") as? String == "Winter soups")
        try sut.replaceCollections(with: [])
        #expect(try sut.fetchCollections().isEmpty)
    }

    @Test func coreDataStoreUpdatesExistingRowsInsteadOfReinserting() throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        let sut = CoreDataCollectionStore(persistence: persistence)
        try sut.replaceCollections(with: both)
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        let idsBefore = Set(try context.fetch(request).map(\.objectID))

        var renamed = soups
        renamed.name = "Winter soups"
        try sut.replaceCollections(with: [renamed, baking])
        #expect(Set(try context.fetch(request).map(\.objectID)) == idsBefore)
    }

    @Test func coreDataStoreCleansUpRowsWithASharedOrMissingId() throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        let sut = CoreDataCollectionStore(persistence: persistence)
        try sut.replaceCollections(with: [soups])
        let entity = try #require(NSEntityDescription.entity(forEntityName: CoreDataCollectionStore.entityName,
                                                             in: context))
        NSManagedObject(entity: entity, insertInto: context).setValue(soups.id, forKey: "id")   // a sync duplicate
        _ = NSManagedObject(entity: entity, insertInto: context)                                 // no id at all
        try context.save()

        try sut.replaceCollections(with: [soups])
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        #expect(try context.count(for: request) == 1)
        #expect(try sut.fetchCollections() == [soups])
    }

    @Test func coreDataStoreKeepsOtherCollectionsWhenOneRowIsUnreadable() throws {
        let persistence = PersistenceController(inMemory: true)
        let context = persistence.container.viewContext
        let sut = CoreDataCollectionStore(persistence: persistence)
        try sut.replaceCollections(with: both)
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        request.predicate = NSPredicate(format: "id == %@", soups.id as CVarArg)
        try context.fetch(request).first?.setValue(Data("not json".utf8), forKey: "recipeIDs")
        try context.save()

        let fetched = try sut.fetchCollections()
        #expect(fetched.map(\.name) == ["Soups", "Baking"])
        #expect(fetched.first?.recipeIDs.isEmpty == true)
        #expect(fetched.last == baking)
    }

    // MARK: - A recipe list that can't be read

    /// A real store holding both collections, with the recipe list of Soups replaced by `damage`.
    private func damagedStore(_ damage: Data?) throws -> (store: CoreDataCollectionStore, context: NSManagedObjectContext) {
        let persistence = PersistenceController(inMemory: true)
        let store = CoreDataCollectionStore(persistence: persistence)
        try store.replaceCollections(with: both)
        let context = persistence.container.viewContext
        try row(of: soups, in: context).setValue(damage, forKey: "recipeIDs")
        try context.save()
        return (store, context)
    }

    private func row(of collection: RecipeCollection, in context: NSManagedObjectContext) throws -> NSManagedObject {
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        request.predicate = NSPredicate(format: "id == %@", collection.id as CVarArg)
        return try #require(try context.fetch(request).first)
    }

    nonisolated private static let damages: [Data?] = [Data("not json".utf8), nil]

    /// With sync on the store wins over the kept copy, so the emptied collection was written over the good copy.
    @Test(arguments: [true, false], damages)
    func anUnreadableRecipeListComesFromTheKeptCopy(syncOn: Bool, damage: Data?) throws {
        let (store, context) = try damagedStore(damage)
        writeBlob(both)
        storage.set(true, forKey: MirroredSnapshot<RecipeCollection>.flagKey(for: blobKey))
        storage.set(syncOn, forKey: SyncPreference.key)

        let sut = manager(store)
        #expect(sut.collections == both)
        #expect(keptCopy() == both)
        let data = try #require(try row(of: soups, in: context).value(forKey: "recipeIDs") as? Data)
        #expect(try JSONDecoder().decode([UUID].self, from: data) == soups.recipeIDs)
    }

    /// iCloud sync can leave two rows of one collection; the readable one holds the list, even when it's empty and the
    /// kept copy isn't: the cook may have emptied it on another device.
    @Test(arguments: [true, false])
    func anUnreadableRecipeListComesFromTheCollectionsOtherRow(emptied: Bool) throws {
        let (store, context) = try damagedStore(Data("not json".utf8))
        writeBlob(both)
        let recipes: [UUID] = emptied ? [] : [UUID()]
        let entity = try #require(NSEntityDescription.entity(forEntityName: CoreDataCollectionStore.entityName, in: context))
        let second = NSManagedObject(entity: entity, insertInto: context)
        second.setValue(soups.id, forKey: "id")
        second.setValue(try JSONEncoder().encode(recipes), forKey: "recipeIDs")
        second.setValue(Int32(5), forKey: "sortOrder")
        try context.save()
        storage.set(true, forKey: MirroredSnapshot<RecipeCollection>.flagKey(for: blobKey))
        storage.set(true, forKey: SyncPreference.key)

        let sut = manager(store)
        #expect(sut.collection(withID: soups.id)?.recipeIDs == recipes)
        #expect(sut.readable.unreadableCount == 0)

        sut.rename(baking, to: "Cakes")   // a save folds the two rows into one
        #expect(try store.fetchCollections().map(\.recipeIDs) == [recipes, baking.recipeIDs])
        #expect(store.unreadableListIDs.isEmpty)
    }

    /// Once repaired, the list is the cook's again: emptying it isn't damage.
    @Test func aRepairedCollectionTheCookEmptiesStaysEmpty() throws {
        let (store, _) = try damagedStore(Data("not json".utf8))
        writeBlob(both)
        let sut = manager(store)
        for recipe in soups.recipeIDs { sut.remove(recipeID: recipe, from: soups) }
        #expect(sut.readable.unreadableCount == 0)

        sut.merge([soups])

        #expect(sut.collection(withID: soups.id)?.recipeIDs.isEmpty == true)
    }

    /// Marking the kept copy as newer would let it undo another device's later edits.
    @Test func aRepairThatCantBeSavedDoesNotOutrankTheStore() {
        let store = InMemoryCollectionStore([soups, baking])
        writeBlob(both)
        storage.set(true, forKey: MirroredSnapshot<RecipeCollection>.flagKey(for: blobKey))
        storage.set(true, forKey: SyncPreference.key)
        store.collections[0].recipeIDs = []
        store.unreadableListIDs = [soups.id]
        store.failWrites = true
        #expect(manager(store).collections == both)

        store.failWrites = false
        store.collections[1].name = "Cakes"   // renamed on another device
        #expect(manager(store).collections.map(\.name) == ["Soups", "Cakes"])
    }

    /// When a load can't use the store, the app runs on the kept copy, which may lack another device's collections.
    @Test func aRepairAfterAFailedLoadKeepsCollectionsTheKeptCopyLacks() {
        var damaged = soups
        damaged.recipeIDs = []
        let store = InMemoryCollectionStore([damaged, baking])
        store.unreadableListIDs = [soups.id]
        store.failNextReplace = true
        writeBlob([soups])
        storage.set(true, forKey: SyncPreference.key)
        // One rename keeps the kept copy different from the store, so the load has to write.
        store.collections[0].name = "Old soups"

        #expect(manager(store).collections == [soups])

        #expect(!store.failNextReplace)
        #expect(store.collections.map(\.id) == [soups.id, baking.id])
        #expect(store.collections.map(\.recipeIDs) == [soups.recipeIDs, baking.recipeIDs])
    }

    /// iCloud duplicates can both be damaged: both are repaired where they are.
    @Test func aRepairUpdatesRowsInPlace() throws {
        let (store, context) = try damagedStore(Data("not json".utf8))
        let entity = try #require(NSEntityDescription.entity(forEntityName: CoreDataCollectionStore.entityName, in: context))
        let second = NSManagedObject(entity: entity, insertInto: context)
        second.setValue(soups.id, forKey: "id")
        second.setValue(Int32(5), forKey: "sortOrder")
        try context.save()
        let request = NSFetchRequest<NSManagedObject>(entityName: CoreDataCollectionStore.entityName)
        let rowsBefore = Set(try context.fetch(request).map(\.objectID))
        #expect(try store.fetchCollections().count == 3)

        try store.repairUnreadableLists(from: [soups])

        #expect(Set(try context.fetch(request).map(\.objectID)) == rowsBefore)
        #expect(!context.hasChanges)
        #expect(store.unreadableListIDs.isEmpty)
        #expect(try store.fetchCollections().map(\.recipeIDs) == [soups.recipeIDs, baking.recipeIDs, soups.recipeIDs])
    }

    /// Nothing on this device can repair it, but a later save must not store it as empty, here or on other devices.
    @Test(arguments: [true, false])
    func savingAnotherCollectionLeavesAnUnreadableListAsItIs(syncOn: Bool) throws {
        let damage = Data("not json".utf8)
        let (store, context) = try damagedStore(damage)
        storage.set(syncOn, forKey: SyncPreference.key)

        let sut = manager(store)
        sut.rename(baking, to: "Cakes")

        #expect(try store.fetchCollections().map(\.name) == ["Soups", "Cakes"])
        #expect(try row(of: soups, in: context).value(forKey: "recipeIDs") as? Data == damage)
    }

    @Test func aRecipeAddedToACollectionWithAnUnreadableListIsKept() throws {
        let (store, _) = try damagedStore(Data("not json".utf8))
        let sut = manager(store)
        let recipe = UUID()
        sut.add(recipeID: recipe, to: soups)
        #expect(manager(store).collection(withID: soups.id)?.recipeIDs == [recipe])
        #expect(sut.readable.unreadableCount == 0)
    }

    @Test(arguments: damages)
    func aRestoreBringsAnUnreadableListBack(damage: Data?) throws {
        let (store, _) = try damagedStore(damage)
        let sut = manager(store)
        #expect(sut.readable.unreadableCount == 1)

        sut.merge(both)

        #expect(sut.collections == both)
        #expect(sut.readable.unreadableCount == 0)
        #expect(manager(store).collections == both)
    }

    /// The backup's copy fills the list alone: the name and colour here are the cook's latest.
    @Test func aRestoreOntoAnUnreadableListKeepsTheNameAndColour() throws {
        let (store, _) = try damagedStore(Data("not json".utf8))
        let sut = manager(store)
        var older = soups
        older.name = "Old soups"
        older.colorName = .red
        sut.merge([older])
        #expect(sut.collections == both)
    }

    /// A collection the cook emptied reads fine, so a backup doesn't fill it again.
    @Test func aRestoreLeavesACollectionTheCookEmptied() throws {
        let store = CoreDataCollectionStore(persistence: PersistenceController(inMemory: true))
        var emptied = soups
        emptied.recipeIDs = []
        try store.replaceCollections(with: [emptied])
        let sut = manager(store)
        #expect(sut.readable.unreadableCount == 0)
        sut.merge([soups])
        #expect(sut.collections == [emptied])
    }
}
