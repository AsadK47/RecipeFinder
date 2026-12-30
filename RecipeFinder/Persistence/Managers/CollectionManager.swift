import SwiftUI

private let logger = AppLogger.logger(category: "CollectionManager")

/// Behavioural seam so views depend on this protocol, not the `CollectionManager` singleton, and tests can inject a fake.
@MainActor
protocol CollectionManaging: AnyObject, Observable {
    var collections: [RecipeCollection] { get }
    func collection(withID id: UUID) -> RecipeCollection?
    func createCollection(name: String, color: CollectionColor)
    func rename(_ collection: RecipeCollection, to name: String)
    func recolor(_ collection: RecipeCollection, to color: CollectionColor)
    func delete(_ collection: RecipeCollection)
    func remove(recipeID: UUID, from collection: RecipeCollection)
    @discardableResult func toggle(recipeID: UUID, in collection: RecipeCollection) -> Bool
}

private struct CollectionManagingKey: EnvironmentKey {
    // SwiftUI reads environment defaults on the main actor, so assuming main-actor isolation is safe.
    static var defaultValue: any CollectionManaging {
        MainActor.assumeIsolated { CollectionManager.shared }
    }
}

extension EnvironmentValues {
    /// Injected collections store; defaults to the shared singleton, override with `.environment(\.collections, fake)` in tests/previews.
    var collections: any CollectionManaging {
        get { self[CollectionManagingKey.self] }
        set { self[CollectionManagingKey.self] = newValue }
    }
}

@MainActor
@Observable
final class CollectionManager: CollectionManaging {
    static let shared = CollectionManager()

    /// Collections live in `CollectionEntity` rows; the old `LocalStore` blob is kept current for one release.
    @ObservationIgnored private let mirror: MirroredSnapshot<RecipeCollection>
    @ObservationIgnored private let store: any CollectionStoring

    private(set) var collections: [RecipeCollection] = []

    private init() {
        let store = CoreDataCollectionStore(persistence: .shared)
        self.store = store
        self.mirror = CollectionManager.makeMirror(storage: .shared, store: store)
        loadCollections()
    }

    init(storage: LocalStore, collectionStore: any CollectionStoring) {
        self.store = collectionStore
        self.mirror = CollectionManager.makeMirror(storage: storage, store: collectionStore)
        loadCollections()
    }

    private static func makeMirror(storage: LocalStore, store: any CollectionStoring) -> MirroredSnapshot<RecipeCollection> {
        let blobKey = Constants.UserDefaultsKeys.collections
        return MirroredSnapshot(
            blobKey: blobKey, storage: storage,
            fetch: {
                let stored = try store.fetchCollections()
                guard !store.unreadableListIDs.isEmpty else { return stored }
                // With sync on the store wins over the kept copy, which would lose the list there too.
                let kept = storage.decodable([RecipeCollection].self, forKey: blobKey) ?? []
                return BackupMerge.fillingLists(store.unreadableListIDs, in: stored, from: kept)
            },
            replace: { try store.replaceCollections(with: $0) },
            sync: .iCloudRules(storage: storage, store: store, id: { $0.id })
        )
    }

    /// Erase & Reset: removes every collection. If the store can't delete now, the next launch finishes it.
    func removeAllCollections() {
        mirror.removeAll()
        loadCollections()
    }

    /// Re-reads the store, e.g. after another device's edits arrive through iCloud.
    func reload() {
        loadCollections()
    }

    private func loadCollections() {
        collections = mirror.load()
        // A list filled in while loading goes back to the store now, while there is still a copy to fill it from.
        let filledIn = collections.contains { !$0.recipeIDs.isEmpty && store.unreadableListIDs.contains($0.id) }
        guard filledIn else { return }
        do {
            // Lists alone, not a save: `collections` may be the kept copy, which can lack other devices' collections
            // and edits. If it fails, the next load tries again.
            try store.repairUnreadableLists(from: collections)
        } catch {
            logger.error("❌ Couldn't store a repaired recipe list: \(error.localizedDescription)")
        }
    }

    private func saveCollections(_ updated: [RecipeCollection]) {
        collections = updated
        mirror.save(updated)
    }

    // MARK: - CRUD

    func createCollection(name: String, color: CollectionColor = .blue) {
        let trimmed = name.trimmed
        guard !trimmed.isEmpty else { return }
        let collection = RecipeCollection(name: trimmed, colorName: color)
        var updated = collections
        updated.append(collection)
        logger.debug("✅ Created collection '\(trimmed)'")
        saveCollections(updated)
        HapticManager.shared.success()
    }

    func rename(_ collection: RecipeCollection, to name: String) {
        let trimmed = name.trimmed
        guard !trimmed.isEmpty else { return }
        var updated = collections
        guard let idx = updated.firstIndex(where: { $0.id == collection.id }) else { return }
        updated[idx].name = trimmed
        saveCollections(updated)
    }

    func recolor(_ collection: RecipeCollection, to color: CollectionColor) {
        var updated = collections
        guard let idx = updated.firstIndex(where: { $0.id == collection.id }) else { return }
        updated[idx].colorName = color
        saveCollections(updated)
    }

    func delete(_ collection: RecipeCollection) {
        var updated = collections
        updated.removeAll { $0.id == collection.id }
        logger.debug("✅ Deleted collection '\(collection.name)'")
        saveCollections(updated)
        HapticManager.shared.delete()
    }

    // MARK: - Recipe membership

    func add(recipeID: UUID, to collection: RecipeCollection) {
        var updated = collections
        guard let idx = updated.firstIndex(where: { $0.id == collection.id }) else { return }
        updated[idx].add(recipeID)
        saveCollections(updated)
        HapticManager.shared.light()
    }

    func remove(recipeID: UUID, from collection: RecipeCollection) {
        var updated = collections
        guard let idx = updated.firstIndex(where: { $0.id == collection.id }) else { return }
        updated[idx].remove(recipeID)
        saveCollections(updated)
    }

    /// Toggle recipe in/out of a collection; returns the new membership state.
    @discardableResult
    func toggle(recipeID: UUID, in collection: RecipeCollection) -> Bool {
        var updated = collections
        guard let idx = updated.firstIndex(where: { $0.id == collection.id }) else { return false }
        if updated[idx].contains(recipeID) {
            updated[idx].remove(recipeID)
            saveCollections(updated)
            return false
        } else {
            updated[idx].add(recipeID)
            saveCollections(updated)
            HapticManager.shared.light()
            return true
        }
    }

    /// Remove a deleted recipe from all collections.
    func purge(recipeID: UUID) {
        guard collections.contains(where: { $0.contains(recipeID) }) else { return }
        var updated = collections
        for idx in updated.indices {
            updated[idx].remove(recipeID)
        }
        saveCollections(updated)
    }

    /// Collections holding a recipe that got a new id (old id to new) hold it under that one, once and in its place.
    /// False when the collections couldn't be read, so they may still hold the old ids.
    func followMovedRecipes(_ ids: [UUID: UUID]) -> Bool {
        let updated = collections.map { collection in
            var followed = collection
            var seen = Set<UUID>()
            followed.recipeIDs = collection.recipeIDs.map { ids[$0] ?? $0 }.filter { seen.insert($0).inserted }
            return collection.recipeIDs.contains { ids[$0] != nil } ? followed : collection
        }
        if updated != collections { saveCollections(updated) }
        return !mirror.isUnreadable
    }

    /// All collections that contain the given recipe id.
    func collections(containing recipeID: UUID) -> [RecipeCollection] {
        collections.filter { $0.contains(recipeID) }
    }

    /// The collection with the given id, or nil if it no longer exists.
    func collection(withID id: UUID) -> RecipeCollection? {
        collections.first { $0.id == id }
    }

    // MARK: - Backup

    /// The collections whose recipe list can be read, and how many are shown empty because theirs can't.
    var readable: (collections: [RecipeCollection], unreadableCount: Int) {
        let readable = collections.filter { !$0.recipeIDs.isEmpty || !store.unreadableListIDs.contains($0.id) }
        return (readable, collections.count - readable.count)
    }

    func merge(_ incoming: [RecipeCollection]) {
        let existing = BackupMerge.fillingLists(store.unreadableListIDs, in: collections, from: incoming)
        saveCollections(BackupMerge.merged(existing: existing, incoming: incoming))
    }
}
