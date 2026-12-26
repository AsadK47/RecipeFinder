import Foundation

/// How a set use-by is kept in the inventory: each rule takes the rows and returns the new ones;
/// `KitchenInventoryManager` saves them and moves the reminders.
extension UseByDate {
    /// `inventory` with `date` (nil = "No date") set for an At home item. `row` carries it; `replaced` are the rows whose
    /// dates, and so reminders, it takes over from: earlier date-only rows of that name are dropped, and a row the cook
    /// tracks with more stays without its date (one from an earlier purchase keeps it, `setRow`).
    static func setting(
        _ date: Date?, for item: KitchenItem, in inventory: [KitchenInventoryModel], now: Date
    ) -> (inventory: [KitchenInventoryModel], row: KitchenInventoryModel, replaced: [KitchenInventoryModel]) {
        let row = KitchenInventoryModel(
            name: item.name, category: .other, quantity: max(item.quantity, 1), unit: item.unit,
            // Never before the put-away date, or the row would read as an earlier purchase's (`setRow`).
            purchaseDate: max(now, item.dateAdded), expiryDate: date
        )
        let rest = dropping([item.name], from: inventory)
        var kept = rest.inventory
        var replaced = rest.dropped
        for index in kept.indices where kept[index].expiryDate != nil && isSetDate(kept[index], for: item) {
            replaced.append(kept[index])
            kept[index].expiryDate = nil
        }
        return (kept + [row], row, replaced)
    }

    /// `inventory` without the set dates that no longer count: a restore brings back a date-only row the cook has since
    /// replaced (each new date is a new row), or one from an earlier purchase, beside the At home item of that name.
    static func withoutReplacedDates(
        _ inventory: [KitchenInventoryModel], items: [KitchenItem]
    ) -> [KitchenInventoryModel] {
        let names = Set(items.map(\.name.nameKey))
        let setRowIDs = Set(items.compactMap { setRow(for: $0, in: inventory)?.id })
        return inventory.filter { row in
            setRowIDs.contains(row.id) || !isDateOnly(row) || !names.contains(row.name.nameKey)
        }
    }

    /// `inventory` without the dates set for these names. Rows the cook tracks with more than a date stay
    /// (`isDateOnly`).
    static func dropping(
        _ names: [String], from inventory: [KitchenInventoryModel]
    ) -> (inventory: [KitchenInventoryModel], dropped: [KitchenInventoryModel]) {
        let keys = Set(names.map(\.nameKey))
        let isDropped = { (row: KitchenInventoryModel) in keys.contains(row.name.nameKey) && isDateOnly(row) }
        return (inventory.filter { !isDropped($0) }, inventory.filter(isDropped))
    }

    /// `inventory` after Clear kitchen: every set date goes, with or without its food At home. One set on a phone that
    /// was offline can sync in after the food was cleared. Rows the cook tracks with more than a date stay (`isDateOnly`).
    static func clearing(
        _ inventory: [KitchenInventoryModel]
    ) -> (inventory: [KitchenInventoryModel], dropped: [KitchenInventoryModel]) {
        (inventory.filter { !isDateOnly($0) }, inventory.filter(isDateOnly))
    }

    /// Whether Clear kitchen would take a row off At home: a food, or a set date left in Use soon without its food.
    static func offersClear(
        items: [KitchenItem], inventory: [KitchenInventoryModel], now: Date, calendar: Calendar = .current
    ) -> Bool {
        !items.isEmpty || !rows(items: [], inventory: clearing(inventory).dropped, now: now, calendar: calendar).isEmpty
    }
}
