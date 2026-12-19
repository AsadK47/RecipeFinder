import Foundation

/// The Groceries header's suggestions for what's typed: an "Add …" row for text the catalog doesn't know, then
/// catalog matches with their aisle. Worked out once per keystroke and held by the view, not rebuilt in `body`.
struct GrocerySuggestions: Equatable {
    struct Row: Equatable, Identifiable {
        let name: String
        let isFreeText: Bool
        /// The aisle for the row's icon; nil for the free-text row.
        let category: String?

        var id: String { isFreeText ? "add:\(name)" : name }
    }

    let rows: [Row]

    static let empty = GrocerySuggestions(rows: [])

    /// A divider sits between the "Add …" row and the matches below it.
    var showsDivider: Bool { rows.first?.isFreeText == true && rows.count > 1 }

    /// `search` is the food catalog; tests pass a fixed list.
    static func make(
        query: String, search: (String) -> [String] = { FoodsList.searchFoods(query: $0) }
    ) -> GrocerySuggestions {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return .empty }
        let matches = search(query)
        let key = trimmed.lowercased()
        var rows: [Row] = []
        if !matches.contains(where: { $0.lowercased() == key }) {
            rows.append(Row(name: trimmed, isFreeText: true, category: nil))
        }
        rows += matches.map { Row(name: $0, isFreeText: false, category: CategoryClassifier.suggestCategory(for: $0)) }
        return GrocerySuggestions(rows: rows)
    }

    /// Same-food keys (`IngredientNormalizer.strictFoodKey`) of what the side already holds, built once per render
    /// instead of once per row.
    static func addedKeys(_ names: [String]) -> Set<String> {
        Set(names.map { IngredientNormalizer.strictFoodKey($0) })
    }

    static func isAdded(_ name: String, in keys: Set<String>) -> Bool {
        keys.contains(IngredientNormalizer.strictFoodKey(name))
    }
}
