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

    /// `isCupboardMeasure`: a spoonful, a pinch or no amount at all, so one is enough however many recipes need it.
    typealias Line = WeekShoppingSummary.Item
    typealias Amount = (quantity: Int, unit: String, isCupboardMeasure: Bool)

    /// A grocery line: normalized buy-name, whole-number quantity (1 to the most a line holds) and unit, for the recipe scaled by
    /// `scaleFactor` (current servings ÷ base). Returns nil when the ingredient has no usable name.
    static func item(from ingredient: Ingredient, scaleFactor: Double = 1) -> Line? {
        let buyName = IngredientNormalizer.normalize(ingredient.mainIngredientName)
        // Descriptors alone ("Frozen") leave no food; listing the words as written beats dropping the line unseen.
        let name = buyName.isEmpty ? ingredient.name.trimmed : buyName
        guard !name.isEmpty else { return nil }

        let amount = Self.amount(of: ingredient, scaleFactor: scaleFactor)
        return Line(name: name, quantity: amount.quantity, unit: amount.unit, isCupboardMeasure: amount.isCupboardMeasure,
                    namesItsKind: SpoonfulCover.namesItsKind(ingredient.name, listedAs: name))
    }

    /// The amount to buy: a cupboard measure as one, part of a bulk unit in its smaller unit, the rest to the nearest whole.
    static func amount(of ingredient: Ingredient, scaleFactor: Double = 1) -> Amount {
        let unitKey = canonicalUnitKey(ingredient.unit)
        // No amount and no unit is "salt, to taste" or a garnish: as with a spoonful, one is enough.
        let hasNoAmount = ingredient.baseQuantity == 0 && ingredient.unit.trimmed.isEmpty
        if hasNoAmount || cupboardUnits.contains(unitKey) {
            return (quantity: 1, unit: "", isCupboardMeasure: true)
        }

        let amount = max(0, ingredient.baseQuantity * scaleFactor)
        if amount != amount.rounded(), let smaller = smallerUnit[unitKey] {
            return (quantity: ShoppingListModel.wholeQuantity(amount * smaller.factor, unit: smaller.unit), unit: smaller.unit,
                    isCupboardMeasure: false)
        }
        // Round anything else to the nearest whole (1.5 cups → 2), never below 1.
        return (quantity: ShoppingListModel.wholeQuantity(amount, unit: ingredient.unit), unit: ingredient.unit,
                isCupboardMeasure: false)
    }

    /// How many of a recipe's ingredients changed Groceries, how many were cupboard measures of a food already to buy, and how
    /// many met a line already holding the most it can.
    struct AddResult: Equatable {
        var added = 0
        var alreadyListed = 0
        var atLimit = 0

        /// Adds `line` to Groceries and counts what happened to it; `covering` are the `SpoonfulCover` foods to buy.
        @MainActor
        fileprivate mutating func add(_ line: Line, covering: Set<String>, to shopping: any ShoppingListManaging) {
            if line.isSpoonful(ofAny: covering)
                || (line.isCupboardMeasure && ShoppingListModel.isToBuy(name: line.name, unit: line.unit, in: shopping.items)) {
                alreadyListed += 1
            } else if shopping.addItem(name: line.name, quantity: line.quantity, unit: line.unit, category: nil) {
                added += 1
            } else {
                atLimit += 1
            }
        }
    }

    /// Adds `ingredients` to Groceries, scaled as in `item(from:scaleFactor:)`; ones with no usable name are skipped.
    @MainActor
    static func add(
        _ ingredients: [Ingredient], scaleFactor: Double, to shopping: any ShoppingListManaging
    ) -> AddResult {
        add([ingredients.compactMap { item(from: $0, scaleFactor: scaleFactor) }], to: shopping).first ?? AddResult()
    }

    /// Adds each recipe's `lines` to Groceries; one result per recipe, in order. A spoonful is skipped when any of the
    /// recipes, or Groceries, has an amount of that food to buy (`SpoonfulCover`), whichever comes first.
    @MainActor
    static func add(_ lines: [[Line]], to shopping: any ShoppingListManaging) -> [AddResult] {
        let covering = SpoonfulCover.foods(in: lines.flatMap { $0 })
            .union(SpoonfulCover.foods(in: shopping.items.filter { !$0.isChecked }))
        return lines.map { recipe in
            var result = AddResult()
            for line in recipe { result.add(line, covering: covering, to: shopping) }
            return result
        }
    }
}

/// Which amounts to buy cover a spoonful of the same food: 500 ml of olive oil covers a tablespoon. Closed on purpose,
/// because a food left off the list is worse than one listed twice: one word can be two products for herbs, spices and
/// anything sold by the piece (a bunch of coriander, a teaspoon of ground coriander), so those list apart. Garlic is the
/// exception: a clove or head of it is always the fresh food a spoonful is chopped from.
enum SpoonfulCover {
    private static let measuredUnits: Set<String> = [
        "g", "kg", "oz", "lbs", "ml", "cl", "dl", "l", "cup", "fl oz", "pt", "qt", "gal",
    ]
    private static let aisles: Set<String> = [
        "Oils & Fats", "Sweeteners", "Baking Supplies", "Grains & Pasta", "Bakery", "Dairy & Eggs", "Sauces & Condiments",
        "Beverages",
    ]
    /// Words for a kind, wherever they stand; fresh and instant yeast are both just "yeast".
    private static let kindWords: Set<String> = ["dried", "fresh", "frozen", "canned", "ground", "powdered", "yeast"]

    /// Words a buy name may drop and still be the same food ("butter, melted", "extra virgin olive oil").
    private static let samePurchaseWords: Set<String> = [
        "extra", "virgin", "melted", "softened", "at", "room", "temperature", "cold", "chilled", "warm",
        "warmed", "lukewarm", "cubed", "diced", "chopped", "roughly", "finely", "sliced", "cut", "into", "pieces", "small",
        "sifted", "divided", "optional", "packed", "lightly", "heaped", "whisked", "beaten",
    ]

    private static let garlic = "garlic"
    private static let garlicUnits: Set<String> = ["clove", "head", "heads", "bulb", "bulbs"]
    /// What a recipe may say of ordinary garlic beside `samePurchaseWords`: its size, how it's cut, "(about 3 cloves)".
    private static let sameGarlicWords: Set<String> = samePurchaseWords.union([
        "fresh", "large", "medium", "whole", "peeled", "crushed", "minced", "pressed", "smashed", "grated", "halved",
        "thinly", "very", "and", "or", "about", "clove", "cloves",
    ])

    /// Whether `written` says which kind to buy: a kind word, or more than how it's prepared or used is missing from
    /// the name it's `listedAs` ("sugar, brown" → "Sugar", "avocado oil mayonnaise" → "Avocado Oil").
    static func namesItsKind(_ written: String, listedAs name: String) -> Bool {
        let kept = IngredientWordMatcher.words(in: IngredientNameFormatter.withoutUseNotes(written).lowercased())
        let dropped = Set(kept).subtracting(IngredientWordMatcher.words(in: name.lowercased()))
        if IngredientNormalizer.strictFoodKey(name) == garlic {
            return !dropped.allSatisfy { sameGarlicWords.contains($0) || $0.allSatisfy(\.isNumber) }
        }
        return !dropped.isSubset(of: samePurchaseWords) || saysKind(written)
    }

    private static func saysKind(_ name: String) -> Bool {
        !kindWords.isDisjoint(with: IngredientWordMatcher.words(in: name.lowercased()))
    }

    /// The foods (`strictFoodKey`) that `items` hold a covering amount of.
    static func foods(in items: [WeekShoppingSummary.Item]) -> Set<String> {
        Set(items.lazy.filter { !$0.isCupboardMeasure && !$0.namesItsKind }.compactMap { food(name: $0.name, unit: $0.unit) })
    }

    static func foods(in items: [ShoppingListModel]) -> Set<String> {
        Set(items.lazy.compactMap { food(name: $0.name, unit: $0.unit) })
    }

    private static func food(name: String, unit: String) -> String? {
        let unitKey = RecipeShoppingList.canonicalUnitKey(unit)
        if garlicUnits.contains(unitKey) {
            return IngredientNormalizer.strictFoodKey(name) == garlic ? garlic : nil
        }
        guard measuredUnits.contains(unitKey), !saysKind(name),
              aisles.contains(CategoryClassifier.categorize(name)) else { return nil }
        return IngredientNormalizer.strictFoodKey(name)
    }
}
