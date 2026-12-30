import Foundation

private let logger = AppLogger.logger(category: "BundledRecipes")

/// The bundled recipe collection (`RecipeSeed/recipes_seed.json`), pre-parsed off-device from the raw
/// `recipes_source.json` by `BundledRecipeCatalogTests` — first launch only decodes, never runs the text parser.
enum BundledRecipeCatalog {

    /// Decodes the bundled collection; empty (logged) if the resource is missing or corrupt so seeding never blocks launch.
    static func load(bundle: Bundle = .main) -> [RecipeModel] {
        decode(resource: "recipes_seed", bundle: bundle)
    }

    /// Every earlier shipped version of a bundled recipe that differs from today's (`recipes_seed_history.json`,
    /// generated from git history). Lets the refresh tell an untouched old copy from one the user edited.
    static func loadHistory(bundle: Bundle = .main) -> [RecipeModel] {
        decode(resource: "recipes_seed_history", bundle: bundle)
    }

    /// Fingerprints of the built-ins as the builds before 3 Nov 2026 seeded them (`LegacySeedText`).
    static func loadLegacySeedFingerprints(bundle: Bundle = .main) -> Set<String> {
        Set(decode(resource: "legacy_seed_fingerprints", bundle: bundle, as: [String].self) ?? [])
    }

    private static func decode(resource: String, bundle: Bundle) -> [RecipeModel] {
        decode(resource: resource, bundle: bundle, as: [RecipeModel].self) ?? []
    }

    private static func decode<T: Decodable>(resource: String, bundle: Bundle, as type: T.Type) -> T? {
        guard let url = bundle.url(forResource: resource, withExtension: "json") else {
            logger.error("❌ \(resource).json not found in bundle")
            return nil
        }
        do {
            return try JSONDecoder().decode(type, from: Data(contentsOf: url))
        } catch {
            logger.error("❌ Failed to decode \(resource).json: \(error.localizedDescription)")
            return nil
        }
    }

    // MARK: - Recipes added after an install first seeded

    /// Bundled ids added after installs had seeded the collection but before `RecipeStore` recorded which ids each
    /// install was offered: the 20 breakfasts of 14 Dec 2026 (owner #43). Never grows — later additions are found by
    /// comparing the bundle with the recorded ids.
    static let addedBeforeOfferRecord: Set<UUID> = Set([
        "05E207B5-6597-5DDF-9CC0-C26C4FC9B931",
        "6849A6BB-A6F5-51AE-9D27-232B6091C1F1",
        "3CD73E75-99D1-58D4-96D7-6DC41DB972A2",
        "EFCA1E11-8CA4-5F00-AA46-09CEDE3F5D6B",
        "A00DFA0D-41A6-53B5-A3F9-77BC618C4FC8",
        "8B37C77C-F78E-5863-9A28-BECAEAF1C838",
        "AF295453-A40A-5393-AC88-B55CEB25BBCB",
        "21A67DE0-8C7D-5542-A855-C54B2A07AA25",
        "AE92B2F7-B697-5D94-9B5C-ADD61FCDFE2C",
        "1E38BB3E-A452-5351-A606-2F6FEA28F947",
        "2299C95F-BBCA-57E3-9167-DB6CFC8B6BA6",
        "AC8C4DD6-9E0B-502F-9DCD-2277A0B04CF2",
        "B04F57C5-4398-5968-BE9A-524B866A99C7",
        "72030E40-6492-5D1F-B0A7-2678848E40B0",
        "AB0B0FAC-241F-5C01-821A-31D86BD49D4A",
        "BFBB89D7-D315-55F7-A779-6CFBC05612F9",
        "301E5900-1E05-587C-8AA1-F84F31D74E6C",
        "C5C6F073-D97F-58CE-A340-1A9DD1AA1A4F",
        "95C6C6F1-5B1D-592D-9120-1A39597B3FB2",
        "29406756-0D01-5159-81B2-2E3F5413496B"
    ].compactMap(UUID.init(uuidString:)))

    /// The ids an install that seeded before the record existed has been offered: every bundled id but the later
    /// additions — and those too once any of them is in the library (a first seed from a 14 Dec build took them all,
    /// so one missing there was deleted by the cook).
    static func offeredBeforeRecord(
        catalogIDs: Set<UUID>, existingIDs: Set<UUID>, later: Set<UUID> = addedBeforeOfferRecord
    ) -> Set<UUID> {
        later.isDisjoint(with: existingIDs) ? catalogIDs.subtracting(later) : catalogIDs
    }

    /// Bundled recipes to add to a library: never offered to this install (so a deleted one stays deleted) and not
    /// already in it (another device may have added it through iCloud).
    static func unoffered(catalog: [RecipeModel], offered: Set<UUID>, existingIDs: Set<UUID>) -> [RecipeModel] {
        catalog.filter { !offered.contains($0.id) && !existingIDs.contains($0.id) }
    }

    // MARK: - Stale-sample refresh

    /// Bump when `recipes_seed.json` (regenerate its history) or a starter (add its old copy to
    /// `SeedRecipeProvider.shippedVersions`) gains fixes that existing installs should pick up.
    static let sampleRefreshVersion = 32

    /// The refresh can only judge "untouched" against real data: an empty bundle or history (missing/corrupt JSON)
    /// must not mark the version done, or it would never retry.
    static func canCompleteSampleRefresh(current: [RecipeModel], history: [RecipeModel]) -> Bool {
        !current.isEmpty && !history.isEmpty
    }

    /// What the refresh compares against: today's bundled recipes plus the starters, and every earlier shipped
    /// version of both. Nil while the bundle data can't be judged (`canCompleteSampleRefresh`), so the starters
    /// alone never mark a version done.
    static func refreshSources(
        bundled: [RecipeModel], bundledHistory: [RecipeModel],
        starters: [RecipeModel] = SeedRecipeProvider.recipes,
        starterHistory: [RecipeModel] = SeedRecipeProvider.shippedVersions
    ) -> (current: [RecipeModel], history: [RecipeModel])? {
        guard canCompleteSampleRefresh(current: bundled, history: bundledHistory) else { return nil }
        return (bundled + starters, bundledHistory + starterHistory)
    }

    static func needsSampleRefresh(lastRunVersion: Int, currentVersion: Int = sampleRefreshVersion) -> Bool {
        lastRunVersion < currentVersion
    }

    /// Every change the versioned sample pass makes: stale untouched copies rebuilt from today's bundle, then any
    /// sample still showing a hotlinked third-party photo cleared (those leaked the user's IP to recipe sites).
    static func sampleUpdates(library: [RecipeModel], current: [RecipeModel], history: [RecipeModel]) -> [RecipeModel] {
        var updates = Dictionary(
            staleSampleRefreshes(library: library, current: current, history: history).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let merged = library.map { updates[$0.id] ?? $0 }
        for cleared in remoteImageRemovals(library: merged) { updates[cleared.id] = cleared }
        return library.compactMap { updates[$0.id] }
    }

    /// Samples whose hero is a remote URL, with it removed so the placeholder shows. A photo the user chose is a
    /// local file and is kept; the user's own recipes are never touched.
    static func remoteImageRemovals(library: [RecipeModel]) -> [RecipeModel] {
        library.compactMap { recipe in
            guard recipe.isSampleRecipe, let image = recipe.imageName,
                  image.hasPrefix("https://") || image.hasPrefix("http://") else { return nil }
            var cleared = recipe
            cleared.imageName = nil
            return cleared
        }
    }

    /// The library's sample recipes that are an untouched earlier shipped version, rebuilt from the current
    /// bundled content with the user's own state (favourite, rating, cooks, photos, tags, chosen hero) kept.
    /// A copy matching no shipped version was edited by the user and is left alone — a miss is always safe.
    static func staleSampleRefreshes(
        library: [RecipeModel], current: [RecipeModel], history: [RecipeModel]
    ) -> [RecipeModel] {
        let currentByID = Dictionary(current.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let historyByID = Dictionary(grouping: history, by: \.id)
        return library.compactMap { stored in
            guard stored.isSampleRecipe,
                  let fresh = currentByID[stored.id],
                  let shipped = historyByID[stored.id],
                  ContentKey(stored) != ContentKey(fresh),
                  shipped.contains(where: { ContentKey($0) == ContentKey(stored) }) else { return nil }
            let bundledImages = Set(shipped.compactMap(\.imageName))
            var refreshed = fresh
            refreshed.isSampleRecipe = true
            refreshed.isFavorite = stored.isFavorite
            refreshed.rating = stored.rating
            refreshed.cookCount = stored.cookCount
            refreshed.lastCookedAt = stored.lastCookedAt
            refreshed.photoNames = stored.photoNames
            refreshed.tags = stored.tags
            if let image = stored.imageName, !image.isEmpty, !bundledImages.contains(image) { refreshed.imageName = image }
            if stored.baseServings == fresh.baseServings { refreshed.currentServings = stored.currentServings }
            return refreshed
        }
    }

    /// Whether `stored` is still the copy `snapshot` was read as: same text and the same user state the refresh carries
    /// over (favourite, rating, photos, tags, hero, servings). Cook history is re-read on write, so it isn't compared.
    static func isUnchanged(_ stored: RecipeModel, since snapshot: RecipeModel) -> Bool {
        hasSameContent(stored, snapshot)
            && stored.isFavorite == snapshot.isFavorite
            && stored.rating == snapshot.rating
            && stored.photoNames == snapshot.photoNames
            && stored.tags == snapshot.tags
            && stored.imageName == snapshot.imageName
            && stored.currentServings == snapshot.currentServings
            && stored.isSampleRecipe == snapshot.isSampleRecipe
    }

    /// Whether two copies have the same user-editable text (ingredient ids and hero image ignored).
    static func hasSameContent(_ a: RecipeModel, _ b: RecipeModel) -> Bool {
        ContentKey(a) == ContentKey(b)
    }

    /// The recipe text a user can edit. Ingredient ids are ignored (an edit may re-mint them) and the hero image
    /// is handled separately, so swapping the photo alone doesn't count as an edit.
    private struct ContentKey: Equatable {
        struct Line: Equatable { let name: String; let quantity: Double; let unit: String }
        let name, category, difficulty, prepTime, cookingTime, notes: String
        let baseServings: Int
        let ingredients: [Line]
        let prePrep, instructions: [String]
        let cuisine: String?
        let dietaryInfo: DietaryInfo

        init(_ r: RecipeModel) {
            name = r.name; category = r.category; difficulty = r.difficulty
            prepTime = r.prepTime; cookingTime = r.cookingTime; notes = r.notes
            baseServings = r.baseServings
            ingredients = r.ingredients.map { Line(name: $0.name, quantity: $0.baseQuantity, unit: $0.unit) }
            prePrep = r.prePrepInstructions; instructions = r.instructions
            cuisine = r.cuisine; dietaryInfo = r.dietaryInfo
        }
    }
}
