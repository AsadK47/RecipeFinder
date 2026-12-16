import Foundation

/// Recipes bundled after an install seeded the collection: `bundledRecipesSeeded_v1` seeds once, so without this an
/// existing install never saw a newly bundled recipe (owner #43's 20 breakfasts).
extension RecipeStore {

    /// Every bundled id this install has been offered (seeded, or already in the library); missing on installs that
    /// seeded before it existed (`BundledRecipeCatalog.offeredBeforeRecord`). Cleared by Reset and a store-file reseed.
    static let offeredBundledIDsKey = "offeredBundledRecipeIDs"

    static func recordOfferedBundledIDs(_ ids: Set<UUID>, in storage: LocalStore) {
        storage.setEncodable(ids.map(\.uuidString).sorted(), forKey: offeredBundledIDsKey)
    }

    static func offeredBundledIDs(in storage: LocalStore) -> Set<UUID>? {
        storage.decodable([String].self, forKey: offeredBundledIDsKey).map { Set($0.compactMap(UUID.init(uuidString:))) }
    }

    /// Seeds bundled recipes never offered to this install, once per launch. Ids offered before stay out, so a
    /// recipe the cook deleted doesn't come back. With iCloud sync on it waits until the library is whole — another
    /// device may already have added them, and a copy seeded here would be a second one — unless there's no iCloud
    /// account to bring them. Returns the refetched library, or nil if nothing was seeded.
    func seedBundledAdditions(
        existing: [RecipeModel],
        storage: LocalStore,
        isSyncing: Bool,
        libraryIsWhole: Bool,
        hasICloudAccount: @escaping @Sendable () async -> Bool?,
        bundled: @escaping @Sendable () -> [RecipeModel]
    ) async -> [RecipeModel]? {
        // Set before awaiting so a concurrent load doesn't seed the same recipes twice.
        guard !bundledAdditionsChecked else { return nil }
        bundledAdditionsChecked = true
        let catalog = await Task.detached(priority: .utility) { bundled() }.value
        // An unreadable bundle can't say what's new; try again next launch.
        guard !catalog.isEmpty else { return nil }
        let catalogIDs = Set(catalog.map(\.id))
        // A built-in in Recently deleted is held too: seeding it again would bring back a recipe the cook deleted.
        let trash = await persistence.loadRecentlyDeleted(purgingWith: nil)
        guard trash.wasRead else {
            bundledAdditionsChecked = false
            return nil
        }
        let existingIDs = Set(existing.map(\.id)).union(trash.trash.map(\.id))
        let offered = Self.offeredBundledIDs(in: storage)
            ?? BundledRecipeCatalog.offeredBeforeRecord(catalogIDs: catalogIDs, existingIDs: existingIDs)
        let toSeed = BundledRecipeCatalog.unoffered(catalog: catalog, offered: offered, existingIDs: existingIDs)
        guard !toSeed.isEmpty else {
            Self.recordOfferedBundledIDs(offered.union(catalogIDs), in: storage)
            return nil
        }
        if isSyncing, !libraryIsWhole, await hasICloudAccount() != false {
            // The next load after iCloud catches up checks again.
            bundledAdditionsChecked = false
            return nil
        }
        guard await persistence.seedRecipes(toSeed) else {
            bundledAdditionsChecked = false
            return nil
        }
        Self.recordOfferedBundledIDs(offered.union(catalogIDs), in: storage)
        Self.logger.info("Seeded \(toSeed.count) newly bundled recipes")
        return await persistence.fetchRecipesAsync()
    }
}
