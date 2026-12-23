import Foundation

/// Maps a recipe `Ingredient` onto a shopping-list line, so the "add to groceries" paths carry the
/// quantity and unit instead of dropping them to a bare "flour 1". Pure + static so it's unit-testable.
enum RecipeShoppingList {
    /// Cupboard measures: you buy a jar or bottle, not "⅛ tsp". Grocery quantities are whole numbers, so these
    /// used to round up to "1 tsp" and then sum across recipes into nonsense like "Salt 2 tsp".
    /// Canonical tokens (`UnitConversion.canonicalUnit`), so "Tbs", "cucharadita" and "大さじ" count too.
    private static let cupboardUnits: Set<String> = [
        "tsp", "tbsp", "pinch", "dash", "splash", "drizzle", "sprinkle", "to taste",
    ]

    /// Bulk units whose fractional amounts are better expressed as a whole smaller unit (0.5 kg → 500 g).
    /// Keyed by canonical token: "kilo", "litros" and "pounds" step down like "kg", "l" and "lbs".
    private static let smallerUnit: [String: (unit: String, factor: Double)] = [
        "kg": ("g", 1000), "l": ("ml", 1000), "lbs": ("oz", 16),
    ]

    /// `UnitConversion.canonicalUnit`, retried without a trailing full stop ("tbsp." → "tbsp") when the unit as
    /// written isn't a known spelling — a dot inside one ("c. à s.") is part of the spelling.
    static func canonicalUnitKey(_ unit: String) -> String {
        let canonical = UnitConversion.canonicalUnit(unit)
        if UnitConversion.unitSynonyms[canonical] != nil { return canonical }
        return UnitConversion.canonicalUnit(unit.trimmingCharacters(in: .whitespaces.union(.init(charactersIn: "."))))
    }

    /// A grocery line: normalized buy-name, whole-number quantity (1 to the most a line holds) and unit, for the recipe scaled by
    /// `scaleFactor` (current servings ÷ base). Returns nil when the ingredient has no usable name.
    static func item(from ingredient: Ingredient, scaleFactor: Double = 1) -> (name: String, quantity: Int, unit: String)? {
        let buyName = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        // Descriptors alone ("Frozen") leave no food; listing the words as written beats dropping the line unseen.
        let name = buyName.isEmpty ? ingredient.name.trimmed : buyName
        guard !name.isEmpty else { return nil }

        let amount = Self.amount(of: ingredient, scaleFactor: scaleFactor)
        return (name: name, quantity: amount.quantity, unit: amount.unit)
    }

    /// The amount to buy: a cupboard measure as one, part of a bulk unit in its smaller unit, the rest to the nearest whole.
    static func amount(of ingredient: Ingredient, scaleFactor: Double = 1) -> (quantity: Int, unit: String) {
        let unitKey = canonicalUnitKey(ingredient.unit)
        if cupboardUnits.contains(unitKey) {
            return (quantity: 1, unit: "")
        }

        let amount = max(0, ingredient.baseQuantity * scaleFactor)
        if amount != amount.rounded(), let smaller = smallerUnit[unitKey] {
            return (quantity: ShoppingListModel.wholeQuantity(amount * smaller.factor, unit: smaller.unit), unit: smaller.unit)
        }
        // Round anything else to the nearest whole (1.5 cups → 2), never below 1.
        return (quantity: ShoppingListModel.wholeQuantity(amount, unit: ingredient.unit), unit: ingredient.unit)
    }

    /// How many of a recipe's ingredients changed Groceries, and how many met a line already holding the most it can.
    struct AddResult: Equatable {
        var added = 0
        var atLimit = 0
    }

    /// Adds `ingredients` to Groceries, scaled as in `item(from:scaleFactor:)`; ones with no usable name are skipped.
    @MainActor
    static func add(
        _ ingredients: [Ingredient], scaleFactor: Double, to shopping: any ShoppingListManaging
    ) -> AddResult {
        var result = AddResult()
        for ingredient in ingredients {
            guard let item = Self.item(from: ingredient, scaleFactor: scaleFactor) else { continue }
            if shopping.addItem(name: item.name, quantity: item.quantity, unit: item.unit, category: nil) {
                result.added += 1
            } else {
                result.atLimit += 1
            }
        }
        return result
    }
}
