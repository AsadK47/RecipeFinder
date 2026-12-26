import Foundation

/// How Groceries' list changes: each rule takes the lines and returns the new ones; `ShoppingListManager` saves them.
extension ShoppingListModel {
    /// `items` with `quantity` more of a food; `isNew` is false when a line already there took it. With every line of the
    /// food ticked, the first goes back to buy for `quantity`; `keepingBought` leaves it ticked and starts another line
    /// at its stores and aisle, so what's bought still counts toward what's needed. `store` is the one the list is
    /// showing (nil: all): a food whose lines are all hidden there gets another line, bought anywhere, so the cook sees
    /// the list change and each hidden line keeps its amount, tick and stores.
    static func adding(
        name: String, quantity: Int, unit: String, category: String?, keepingBought: Bool = false, at store: String? = nil,
        to items: [ShoppingListModel]
    ) -> (items: [ShoppingListModel], isNew: Bool) {
        var updated = items
        let lines = lineIndices(name: name, unit: unit, in: items)
        if !lines.contains(where: { !items[$0].isChecked && items[$0].isAvailable(at: store) }),
           let joined = joiningLineInOtherUnit(name: name, quantity: quantity, unit: unit, at: store, in: items) {
            return (joined, false)
        }
        guard let first = lines.first else {
            let aisle = CategoryClassifier.normalizedCategory(category, for: name, unit: unit)
            updated.append(ShoppingListModel(name: name, quantity: quantity, unit: unit, category: aisle))
            return (updated, true)
        }
        guard let index = lineToChange(lines.filter { items[$0].isAvailable(at: store) }, in: items) else {
            updated.append(another(like: items[first], quantity: quantity, stores: [], after: lines.map { items[$0] }))
            return (updated, true)
        }
        if updated[index].isChecked, keepingBought {
            let bought = updated[index]
            updated.append(another(like: bought, quantity: quantity, stores: bought.stores, after: lines.map { items[$0] }))
            return (updated, true)
        }
        if updated[index].isChecked {
            // A ticked line is already bought: what's added now is to buy, so it starts a fresh unticked amount.
            updated[index].isChecked = false
            updated[index].isCompleted = false
            updated[index].quantity = quantity
        } else {
            updated[index].quantity = min(updated[index].quantity + quantity, maxQuantity(unit: unit))
        }
        return (updated, false)
    }

    /// `items` with `quantity` added to a line of the food still to buy in the other of kg and g, l and ml, or lb and oz,
    /// as the smaller unit: 2 kg and 500 g are 2500 g. Nil when no line on screen can hold the sum, or when the food
    /// has another line in the smaller unit: iCloud sync would fold the two into the larger one. A staple keeps its own
    /// amount: it stays for next time, so a recipe's grams would be bought every week.
    private static func joiningLineInOtherUnit(
        name: String, quantity: Int, unit: String, at store: String?, in items: [ShoppingListModel]
    ) -> [ShoppingListModel]? {
        let added = RecipeShoppingList.inSmallerUnit(quantity, unit: unit)
        let foodKey = IngredientNormalizer.strictFoodKey(name)
        for index in items.indices where !items[index].isChecked && !items[index].isRecurring && items[index].isAvailable(at: store) {
            var line = items[index]
            let listed = RecipeShoppingList.inSmallerUnit(line.quantity, unit: line.unit)
            guard (added.factor == 1) != (listed.factor == 1),
                  UnitConversion.canonicalUnit(added.unit) == UnitConversion.canonicalUnit(listed.unit),
                  IngredientNormalizer.strictFoodKey(line.name) == foodKey else { continue }
            line.quantity = listed.quantity + added.quantity
            guard line.quantity <= maxQuantity(unit: added.unit) else { continue }
            if listed.factor > 1 {
                guard lineIndices(name: name, unit: added.unit, in: items).isEmpty else { continue }
                // A new row: iCloud merges field by field, so in place this unit could meet another device's kilos.
                line.id = line.topUpNumber == 0 ? UUID() : topUpID(line.topUpNumber)
                line.unit = added.unit
            }
            var updated = items
            updated[index] = line
            return updated
        }
        return nil
    }

    /// One more line of a food already on `lines`, with `line`'s name, unit and aisle. Its id is the next top-up's:
    /// iCloud sync folds ordinary lines of one food into one, which would undo it.
    private static func another(
        like line: ShoppingListModel, quantity: Int, stores: [String], after lines: [ShoppingListModel]
    ) -> ShoppingListModel {
        ShoppingListModel(
            id: topUpID((lines.map(\.topUpNumber).max() ?? 0) + 1), name: line.name, quantity: quantity, unit: line.unit,
            category: line.category, stores: stores)
    }

    /// Whether `items` hold a line, not ticked, that `adding` would top up with this food in this unit.
    static func isToBuy(name: String, unit: String, in items: [ShoppingListModel]) -> Bool {
        lineIndices(name: name, unit: unit, in: items).contains { !items[$0].isChecked }
    }

    /// The line, of a food's `lines`, that takes more of it. A line still to buy comes before a ticked one, so what's
    /// bought stays ticked while the food has a line to buy.
    private static func lineToChange(_ lines: [Int], in items: [ShoppingListModel]) -> Int? {
        lines.first { !items[$0].isChecked } ?? lines.first
    }

    /// Every line of a food in this unit. Summing across units ("200 g" + "2 cups") would be meaningless, so differing
    /// units stay as separate lines, but for the pairs `joiningLineInOtherUnit` adds up.
    /// Same key as Groceries' ✓ (`strictFoodKey`), so "Courgette" tops up a listed "Zucchini" the ✓ calls added.
    private static func lineIndices(name: String, unit: String, in items: [ShoppingListModel]) -> [Int] {
        let foodKey = IngredientNormalizer.strictFoodKey(name)
        let unitKey = UnitConversion.canonicalUnit(unit)
        return items.indices.filter {
            IngredientNormalizer.strictFoodKey(items[$0].name) == foodKey && UnitConversion.canonicalUnit(items[$0].unit) == unitKey
        }
    }

    /// What *Put away* moves At home: ticked one-off items (staples stay on the list for next time).
    static func boughtToPutAway(_ items: [ShoppingListModel]) -> [String] {
        items.filter { $0.isChecked && !$0.isRecurring }.map(\.name)
    }

    /// `items` without the ticked ones in `ids`: one-offs leave, staples stay unticked. Unticked ids are ignored.
    static func clearingTicked(_ ids: Set<UUID>, from items: [ShoppingListModel]) -> [ShoppingListModel] {
        items.compactMap { $0.isChecked && ids.contains($0.id) ? $0.keptForNextTime : $0 }
    }

    /// What a full clear leaves: the staples, unticked.
    static func clearingAll(_ items: [ShoppingListModel]) -> [ShoppingListModel] {
        items.compactMap(\.keptForNextTime)
    }

    /// A staple, unticked; nil for a one-off, which leaves the list when it's cleared.
    private var keptForNextTime: ShoppingListModel? {
        guard isRecurring else { return nil }
        var staple = self
        staple.isChecked = false
        return staple
    }

    /// `items` with `store` set on (or taken off) every one in `ids`.
    static func settingStore(
        _ store: String, assigned: Bool, on ids: Set<UUID>, in items: [ShoppingListModel]
    ) -> [ShoppingListModel] {
        items.map { item in
            guard ids.contains(item.id) else { return item }
            var updated = item
            updated.stores.removeAll { $0 == store }
            if assigned { updated.stores.append(store) }
            return updated
        }
    }

    /// `items` with `store` called `newName` wherever it's set.
    static func renamingStore(_ store: String, to newName: String, in items: [ShoppingListModel]) -> [ShoppingListModel] {
        items.map { item in
            var updated = item
            updated.stores = item.stores.map { $0 == store ? newName : $0 }
            return updated
        }
    }

    /// `stores`, then any other store `items` carry, in the order they first appear.
    static func stores(_ stores: [String], addingThoseOn items: [ShoppingListModel]) -> [String] {
        var all = stores
        for store in items.flatMap(\.stores) where !all.contains(store) {
            all.append(store)
        }
        return all
    }
}
