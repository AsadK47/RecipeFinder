import Foundation

/// How Groceries' list changes: each rule takes the lines and returns the new ones; `ShoppingListManager` saves them.
extension ShoppingListModel {
    /// `items` with `quantity` more of a food; `isNew` is false when a line already there took it. With every line of the
    /// food ticked, the first goes back to buy for `quantity`; `keepingBought` leaves it ticked and starts another line
    /// at its stores and aisle, so what's bought still counts toward what's needed. `store` is the one the list is
    /// showing (nil: all): a line on screen takes the food before a hidden one, so the cook sees the list change.
    static func adding(
        name: String, quantity: Int, unit: String, category: String?, keepingBought: Bool = false, at store: String? = nil,
        to items: [ShoppingListModel]
    ) -> (items: [ShoppingListModel], isNew: Bool) {
        var updated = items
        guard let index = lineIndex(name: name, unit: unit, at: store, in: items) else {
            let aisle = CategoryClassifier.normalizedCategory(category, for: name)
            updated.append(ShoppingListModel(name: name, quantity: quantity, unit: unit, category: aisle))
            return (updated, true)
        }
        if updated[index].isChecked, keepingBought {
            let bought = updated[index]
            let topUps = lineIndices(name: name, unit: unit, in: items).map { items[$0].topUpNumber }
            updated.append(ShoppingListModel(
                id: topUpID((topUps.max() ?? 0) + 1), name: bought.name, quantity: quantity, unit: bought.unit, category: bought.category, stores: bought.stores))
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

    /// Whether `items` hold a line, not ticked, that `adding` would top up with this food in this unit.
    static func isToBuy(name: String, unit: String, in items: [ShoppingListModel]) -> Bool {
        lineIndex(name: name, unit: unit, at: nil, in: items).map { !items[$0].isChecked } ?? false
    }

    /// The line a food in this unit joins. Merge only when food AND unit match — summing across units ("200 g" + "2 cups")
    /// would be meaningless, so differing units stay as separate lines.
    /// Same key as Groceries' ✓ (`strictFoodKey`), so "Courgette" tops up a listed "Zucchini" the ✓ calls added.
    /// A line still to buy comes before a ticked one, so what's bought stays ticked while the food has a line to buy.
    /// Lines shown at `store` come before both.
    private static func lineIndex(name: String, unit: String, at store: String?, in items: [ShoppingListModel]) -> Int? {
        let all = lineIndices(name: name, unit: unit, in: items)
        let shown = all.filter { items[$0].isAvailable(at: store) }
        let matches = shown.isEmpty ? all : shown
        return matches.first { !items[$0].isChecked } ?? matches.first
    }

    /// Every line of a food in this unit.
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
