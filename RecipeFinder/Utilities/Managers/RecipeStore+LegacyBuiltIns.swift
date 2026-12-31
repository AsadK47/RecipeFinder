import Foundation

/// The one-time pass that gives built-ins seeded before 3 Nov 2026 their bundled ids (`LegacyBuiltIns`, owner #47).
extension RecipeStore {
    static let legacyBuiltInsMovedKey = "legacyBuiltInsRekeyed_v1"

    /// Old recipe id to bundled id, written before the recipes move. Plans and collections can't join the recipes'
    /// save: with iCloud sync off their kept copy in `LocalStore` replaces rows changed behind it. Left by an app
    /// killed in between, it lets the next launch finish; kept for good, it catches a plan or collection that arrives
    /// later from another device under an old id.
    static let movedRecipeIDsKey = "movedLegacyBuiltInIDs"

    /// Those of `movedRecipeIDsKey` that left a restore's bundled recipe their cooks and other marks, but not their text.
    static let marksOnlyRecipeIDsKey = "movedLegacyBuiltInMarksOnlyIDs"

    /// Set with iCloud sync on once this device has held the whole library, so the next launch can run the pass.
    static let legacyBuiltInsDueKey = "legacyBuiltInsDue"

    /// Moves each legacy copy in `library` to its bundled id and returns the library as stored afterwards. It runs
    /// while nothing is on screen yet (`isLoading`): a recipe page open meanwhile would keep the old id, and lose the
    /// cook's Made it. With iCloud sync on it also needs this device to have held the whole library (now or on an
    /// earlier launch), as a bundled copy still on its way would add its cooks a second time. Anything left undone (a
    /// failed save, a recipe changed meanwhile, unreadable plans) leaves the pass unmarked, and the next launch
    /// carries on. Internal so tests can run it with an isolated `storage` and stand-in bundle data.
    func moveLegacyBuiltIns(
        in library: [RecipeModel],
        storage: LocalStore,
        isSyncing: Bool,
        libraryIsWhole: Bool,
        hasICloudAccount: @escaping @Sendable () async -> Bool? = { await CloudSyncStore.hasICloudAccount() },
        current: @escaping @Sendable () -> [RecipeModel] = { BundledRecipeCatalog.load() },
        history: @escaping @Sendable () -> [RecipeModel] = { BundledRecipeCatalog.loadHistory() },
        seeded: @escaping @Sendable () -> Set<String> = { BundledRecipeCatalog.loadLegacySeedFingerprints() }
    ) async -> [RecipeModel] {
        guard !storage.bool(forKey: Self.legacyBuiltInsMovedKey) else {
            // A load that read the store just before the pass saved would show copies that are gone.
            let stored = movedLegacyBuiltIns ? await persistence.readLibrary() : nil
            let latest = stored.map(RecipeCopyMerge.oneCopyEach) ?? library
            _ = followMovedRecipes(Self.movedRecipeIDs(in: storage).leaving(latest))
            return latest
        }
        if isSyncing, !libraryIsWhole, !storage.bool(forKey: Self.legacyBuiltInsDueKey),
           await hasICloudAccount() != false { return library }
        guard isLoading else {
            storage.set(true, forKey: Self.legacyBuiltInsDueKey)
            return library
        }

        let edited = editedSampleIDs
        let planned = await Task.detached(priority: .userInitiated) { () -> (moves: [LegacyBuiltIns.Move], candidateCount: Int)? in
            let bundled = current()
            let fingerprints = seeded()
            // An unreadable bundle can't say which copies are legacy or edited; try again next launch.
            guard !bundled.isEmpty, !fingerprints.isEmpty else { return nil }
            let ids = Set((bundled + SeedRecipeProvider.recipes).map(\.id))
            let count = LegacyBuiltIns.candidates(in: library, shippedIDs: ids, seeded: fingerprints).count
            guard count > 0 else { return ([], 0) }
            let earlier = history()
            guard !earlier.isEmpty else { return nil }
            let shipped = LegacyBuiltIns.Shipped(current: bundled, history: earlier, seeded: fingerprints)
            return (LegacyBuiltIns.moves(library: library, shipped: shipped, edited: edited), count)
        }.value
        guard let (moves, candidateCount) = planned else { return library }

        var movedIDs = Self.movedRecipeIDs(in: storage)
        guard !moves.isEmpty || !movedIDs.isEmpty else {
            storage.set(true, forKey: Self.legacyBuiltInsMovedKey)
            return library
        }
        for move in moves {
            for id in move.legacyIDs { movedIDs[id] = move.recipe.id }
        }
        Self.recordMovedRecipeIDs(movedIDs, in: storage)

        let snapshots = Dictionary(library.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard let written = await persistence.moveRecipes(moves, unlessChangedSince: snapshots) else {
            // A load running beside this one may have moved them already.
            return await persistence.readLibrary().map(RecipeCopyMerge.oneCopyEach) ?? library
        }
        movedLegacyBuiltIns = true
        // Not before the save: a bundled recipe marked edited would refuse the edited copy on the next try.
        recordEdited(moves.filter { $0.keepsOwnText && written.contains($0.recipe.id) }.map(\.recipe.id), in: storage)
        guard let stored = await persistence.readLibrary() else { return library }
        if followMovedRecipes(movedIDs.leaving(stored)), written.count == moves.count {
            storage.set(true, forKey: Self.legacyBuiltInsMovedKey)
        }
        let keptText = moves.filter(\.keepsOwnText).count
        let left = candidateCount - moves.flatMap(\.legacyIDs).count
        Self.logger.info("""
            Moved \(written.count) of \(moves.count) legacy built-in recipes to their bundled ids; \
            \(keptText) kept the cook's text, \(left) copies stay under their old id
            """)
        return RecipeCopyMerge.oneCopyEach(stored)
    }

    static func recordMovedRecipeIDs(_ ids: [UUID: UUID], in storage: LocalStore) {
        storage.setEncodable(ids, forKey: movedRecipeIDsKey)
    }

    static func movedRecipeIDs(in storage: LocalStore) -> [UUID: UUID] {
        storage.decodable([UUID: UUID].self, forKey: movedRecipeIDsKey) ?? [:]
    }

    static func recordMarksOnlyRecipeIDs(_ ids: Set<UUID>, in storage: LocalStore) {
        storage.setEncodable(ids, forKey: marksOnlyRecipeIDsKey)
    }

    static func marksOnlyRecipeIDs(in storage: LocalStore) -> Set<UUID> {
        storage.decodable(Set<UUID>.self, forKey: marksOnlyRecipeIDsKey) ?? []
    }
}

private extension [UUID: UUID] {
    /// The ids to follow in `library`: the old one is gone and the new one is there.
    func leaving(_ library: [RecipeModel]) -> [UUID: UUID] {
        let held = Set(library.map(\.id))
        return filter { !held.contains($0.key) && held.contains($0.value) }
    }
}
