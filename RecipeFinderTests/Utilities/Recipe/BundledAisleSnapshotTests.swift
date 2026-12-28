import Testing
import Foundation
@testable import RecipeFinder

/// Kaizen (b) corpus snapshot: every distinct ingredient name in the bundled recipes (`recipes_seed.json`), filed the
/// way groceries file it, committed as `Fixtures/AisleCorpus/bundled-aisles.tsv`. Columns: seed name, the buy name
/// "Add to Groceries" files (`RecipeShoppingList.items`; "Salt + Black Pepper" when it's several), that line's aisle, and the aisle of the raw name
/// (`ShoppingListManager.addIngredients`) — both through `CategoryClassifier.normalizedCategory`, as `addItem` does.
/// Any classifier or normaliser edit that moves a bundled ingredient fails here with the moved lines, so a keyword
/// fix for one food can't quietly re-file 30 others (Baking Soda → Beverages, plurals folded four ways).
/// Accept a move by updating the TSV in the same commit — the diff is the review. Loaded via `#filePath`.
@Suite("Bundled ingredient → aisle snapshot")
struct BundledAisleSnapshotTests {

    private struct SeedRecipe: Decodable {
        struct Ingredient: Decodable { let name: String }
        let ingredients: [Ingredient]
    }

    /// One tab-separated `name<TAB>columns…` line per distinct lower-cased, trimmed ingredient name, sorted by name.
    static func snapshotLines(names: [String], columns: (String) -> [String]) -> [String] {
        let distinct = Set(names.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
            .filter { !$0.isEmpty }
        return distinct.sorted().map { ([$0] + columns($0)).joined(separator: "\t") }
    }

    /// How groceries file one seed name: buy name, its aisle, and the raw name's aisle ("-" when there's no buy line).
    static func groceryColumns(_ seedName: String) -> [String] {
        let ingredient = Ingredient(baseQuantity: 1, unit: "", name: seedName)
        let buyNames = RecipeShoppingList.items(from: ingredient).map(\.name.trimmed)
        let buyAisles = buyNames.map { CategoryClassifier.normalizedCategory(nil, for: $0) }
        let rawAisle = CategoryClassifier.normalizedCategory(nil, for: ingredient.name.trimmed)
        func column(_ values: [String]) -> String { values.isEmpty ? "-" : values.joined(separator: " + ") }
        return [column(buyNames), column(buyAisles), rawAisle]
    }

    /// Lines only in `committed` ("- ") or only in `fresh` ("+ "), keyed by name so a move reads as one pair.
    static func changes(committed: [String], fresh: [String]) -> [String] {
        let old = Set(committed), new = Set(fresh)
        let removed = committed.filter { !new.contains($0) }.map { "- \($0)" }
        let added = fresh.filter { !old.contains($0) }.map { "+ \($0)" }
        func name(_ line: String) -> String { String(line.dropFirst(2).prefix { $0 != "\t" }) }
        func rank(_ line: String) -> Int { line.hasPrefix("+") ? 1 : 0 }
        return (removed + added).sorted { (name($0), rank($0)) < (name($1), rank($1)) }
    }

    private static var repoTestsDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private static var snapshotURL: URL {
        repoTestsDirectory.appendingPathComponent("Fixtures/AisleCorpus/bundled-aisles.tsv")
    }

    private static func seedURL() -> URL? {
        var dir = repoTestsDirectory
        for _ in 0..<4 {
            let candidate = dir.appendingPathComponent("RecipeFinder/RecipeSeed/recipes_seed.json")
            if FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            dir = dir.deletingLastPathComponent()
        }
        return nil
    }

    // MARK: - Helpers

    @Test("names are trimmed, lower-cased, de-duplicated and sorted, one tab-separated line each")
    func linesAreNormalised() {
        let lines = Self.snapshotLines(names: ["Salt ", "salt", " Basil", "", "  "]) {
            $0 == "salt" ? ["salt", "Dried"] : ["basil", "Herbs"]
        }
        #expect(lines == ["basil\tbasil\tHerbs", "salt\tsalt\tDried"])
    }

    @Test("a moved ingredient shows as its old and new line, next to each other")
    func movedIngredientPairsUp() {
        let committed = ["baking soda\tBaking Supplies", "salt\tDried"]
        let fresh = ["baking soda\tBeverages", "salt\tDried", "zest\tProduce"]
        #expect(Self.changes(committed: committed, fresh: fresh) == [
            "- baking soda\tBaking Supplies", "+ baking soda\tBeverages", "+ zest\tProduce",
        ])
    }

    @Test("no changes when committed and fresh agree")
    func identicalHasNoChanges() {
        #expect(Self.changes(committed: ["a\tX"], fresh: ["a\tX"]).isEmpty)
    }

    // MARK: - Gate

    @Test("every bundled ingredient lands in the committed aisle")
    func bundledAislesMatchSnapshot() throws {
        let seed = try #require(Self.seedURL(), "recipes_seed.json not found from \(#filePath)")
        let recipes = try JSONDecoder().decode([SeedRecipe].self, from: Data(contentsOf: seed))
        let fresh = Self.snapshotLines(names: recipes.flatMap { $0.ingredients.map(\.name) },
                                       columns: Self.groceryColumns)
        #expect(fresh.count > 1_000, "the seed should hold well over 1,000 distinct ingredient names")

        let committedText = (try? String(contentsOf: Self.snapshotURL, encoding: .utf8)) ?? ""
        let committed = committedText.split(separator: "\n").map(String.init)
        let changes = Self.changes(committed: committed, fresh: fresh)
        guard !changes.isEmpty else { return }

        // Locally this rewrites the TSV so `git diff` shows the moves; on CI the message carries them.
        var rewritten = true
        do {
            try FileManager.default.createDirectory(at: Self.snapshotURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try (fresh.joined(separator: "\n") + "\n").write(to: Self.snapshotURL, atomically: true, encoding: .utf8)
        } catch {
            rewritten = false
        }
        Issue.record("""
            \(changes.count) bundled ingredient line(s) changed aisle — if intended, \
            \(rewritten ? "commit the rewritten" : "apply these lines to") \
            RecipeFinderTests/Fixtures/AisleCorpus/bundled-aisles.tsv:
            AISLE-SNAPSHOT-BEGIN
            \(changes.joined(separator: "\n"))
            AISLE-SNAPSHOT-END
            """)
    }
}
