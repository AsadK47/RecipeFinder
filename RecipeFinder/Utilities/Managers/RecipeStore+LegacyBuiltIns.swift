import Foundation

/// The one-time pass that gives built-ins seeded before 3 Nov 2026 their bundled ids (`LegacyBuiltIns`, owner #47).
extension RecipeStore {
    static let legacyBuiltInsMovedKey = "legacyBuiltInsRekeyed_v1"

    /// Old recipe id to bundled id, written before the recipes move and cleared once plans and collections follow.
    /// They can't join the recipes' save: with iCloud sync off their kept copy in `LocalStore` replaces rows changed
    /// behind it. Left behind by an app killed in between, it lets the next launch finish.
    static let movedRecipeIDsKey = "movedLegacyBuiltInIDs"

    /// Moves each legacy copy in `library` to its bundled id and returns the library as stored afterwards. With iCloud
    /// sync on it waits until the library is whole, like `seedBundledAdditions`: a bundled copy still on its way would
    /// add its cooks a second time. Anything left undone (a failed save, a recipe changed meanwhile, unreadable plans)
    /// leaves the pass unmarked, and the next load carries on.
    /// Internal so tests can run it with an isolated `storage` and stand-in bundle data.
    func moveLegacyBuiltIns(
        in library: [RecipeModel],
        storage: LocalStore,
        isSyncing: Bool,
        libraryIsWhole: Bool,
        hasICloudAccount: @escaping @Sendable () async -> Bool? = { await CloudSyncStore.hasICloudAccount() },
        current: @escaping @Sendable () -> [RecipeModel] = { BundledRecipeCatalog.load() },
        history: @escaping @Sendable () -> [RecipeModel] = { BundledRecipeCatalog.loadHistory() }
    ) async -> [RecipeModel] {
        guard !storage.bool(forKey: Self.legacyBuiltInsMovedKey) else { return library }
        if isSyncing, !libraryIsWhole, await hasICloudAccount() != false { return library }

        let edited = editedSampleIDs
        let planned = await Task.detached(priority: .userInitiated) { () -> [LegacyBuiltIns.Move]? in
            let bundled = current()
            // An unreadable bundle can't say which copies are legacy; try again next launch.
            guard !bundled.isEmpty else { return nil }
            let shipped = Set((bundled + SeedRecipeProvider.recipes).map(\.id))
            guard !LegacyBuiltIns.candidates(in: library, shippedIDs: shipped).isEmpty else { return [] }
            let earlier = history()
            guard !earlier.isEmpty else { return nil }
            return LegacyBuiltIns.moves(library: library, current: bundled, history: earlier, edited: edited)
        }.value
        guard let moves = planned else { return library }

        var movedIDs = Self.movedRecipeIDs(in: storage)
        guard !moves.isEmpty || !movedIDs.isEmpty else {
            storage.set(true, forKey: Self.legacyBuiltInsMovedKey)
            return library
        }
        for move in moves {
            for id in move.legacyIDs { movedIDs[id] = move.recipe.id }
        }
        Self.recordMovedRecipeIDs(movedIDs, in: storage)
        recordEdited(moves.filter(\.keepsEditedText).map(\.recipe.id), in: storage)

        let snapshots = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard let written = await persistence.moveRecipes(moves, unlessChangedSince: snapshots),
              let stored = await persistence.readLibrary() else { return library }
        let remaining = Set(stored.map(\.id))
        let followed = followMovedRecipes(movedIDs.filter { !remaining.contains($0.key) })
        if followed, written == moves.count {
            storage.set(true, forKey: Self.legacyBuiltInsMovedKey)
            storage.removeObject(forKey: Self.movedRecipeIDsKey)
        }
        Self.logger.info("Moved \(written) of \(moves.count) legacy built-in recipes to their bundled ids")
        return RecipeCopyMerge.oneCopyEach(stored)
    }

    static func recordMovedRecipeIDs(_ ids: [UUID: UUID], in storage: LocalStore) {
        storage.setEncodable(ids, forKey: movedRecipeIDsKey)
    }

    static func movedRecipeIDs(in storage: LocalStore) -> [UUID: UUID] {
        storage.decodable([UUID: UUID].self, forKey: movedRecipeIDsKey) ?? [:]
    }
}
