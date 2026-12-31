import Foundation
import Testing
@testable import RecipeFinder

/// The Groceries header's suggestions, worked out once per keystroke rather than on every render (Inbox 2026-12-07:
/// At home search results took 3–5 s to show on CI).
@Suite("GrocerySuggestions")
struct GrocerySuggestionsTests {

    @Test("Either name for ginger powder finds it first", arguments: ["ground ginger", "Powdered ginger", "ginger powder"])
    func gingerPowderIsFoundByEitherName(query: String) {
        #expect(FoodsList.searchFoods(query: query).first == "Ginger Powder")
    }

    @Test(arguments: ["", "   "])
    func blankQueryShowsNothing(query: String) {
        #expect(GrocerySuggestions.make(query: query).rows.isEmpty)
    }

    @Test func matchesComeFromTheFoodCatalog() {
        let names = GrocerySuggestions.make(query: "garlic").rows.filter { !$0.isFreeText }.map(\.name)
        #expect(names == FoodsList.searchFoods(query: "garlic"))
        #expect(!names.isEmpty)
    }

    /// Typed text not in the catalog comes first as "Add …", trimmed, so the cook can add anything.
    @Test func unknownTextLeadsAsAFreeTextRow() throws {
        let rows = GrocerySuggestions.make(query: "  garlic paste from the jar ").rows
        let first = try #require(rows.first)
        #expect(first.isFreeText)
        #expect(first.name == "garlic paste from the jar")
        #expect(first.category == nil)
        #expect(rows.dropFirst().allSatisfy { !$0.isFreeText })
    }

    /// An exact catalog match (any case) is the catalog row; no duplicate "Add" row above it.
    @Test func exactMatchHasNoFreeTextRow() throws {
        let catalogName = try #require(FoodsList.searchFoods(query: "garlic").first)
        let rows = GrocerySuggestions.make(query: catalogName.uppercased()).rows
        #expect(!rows.contains { $0.isFreeText })
        #expect(rows.contains { $0.name == catalogName })
    }

    @Test func catalogRowsCarryTheirAisle() {
        let rows = GrocerySuggestions.make(query: "garlic").rows.filter { !$0.isFreeText }
        #expect(!rows.isEmpty)
        for row in rows {
            #expect(row.category == CategoryClassifier.suggestCategory(for: row.name))
        }
    }

    @Test func freeTextAndCatalogRowsHaveDistinctIDs() {
        let rows = GrocerySuggestions.make(query: "garlic paste").rows
        #expect(Set(rows.map { $0.id }).count == rows.count)
    }

    @Test func showsDividerOnlyBetweenFreeTextAndMatches() {
        // "garlic paste" isn't in the catalog but its first word finds Garlic: "Add …", divider, matches.
        #expect(GrocerySuggestions.make(query: "garlic paste").showsDivider)
        // Exact match: no free-text row, so nothing to divide.
        #expect(!GrocerySuggestions.make(query: "Garlic").showsDivider)
        // Nothing found: the free-text row alone.
        #expect(!GrocerySuggestions.make(query: "zzqqxx").showsDivider)
        #expect(GrocerySuggestions.make(query: "zzqqxx").rows.map { $0.name } == ["zzqqxx"])
    }

    // MARK: Already added

    @Test(arguments: [
        ("Milk", ["milk"], true),
        ("  Eggs ", ["Eggs"], true),
        ("Butter", ["Milk", "Eggs"], false),
        ("Milk", [], false),
        // One food under its UK/US name, singular or catalogue plural (`IngredientNormalizer.strictFoodKey`).
        ("Zucchini", ["Courgettes"], true),
        ("aubergine", ["Eggplants"], true),
        ("Carrots", ["carrot"], true),
        // Different foods stay apart, so the ✓ never blocks adding one.
        ("Dark soy sauce", ["Light soy sauce"], false),
        ("Salt", ["Sea salt and vinegar crisps"], false),
        ("Salmon", ["Smoked salmon fillet"], false),
        ("Flour", ["00 flour"], false),
        ("Peppers", ["Pepper"], false),
        ("Ground Beef", ["Mince"], false)
    ])
    func knowsWhatIsAlreadyAdded(name: String, names: [String], expected: Bool) {
        let keys = GrocerySuggestions.addedKeys(names)
        #expect(GrocerySuggestions.isAdded(name, in: keys) == expected)
        // Same answer as the add path's check, so the ✓ and the add guard never disagree.
        #expect(GroceriesMode.contains(name, in: names) == expected)
    }
}
