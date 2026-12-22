import Foundation

/// How a set use-by is kept in the inventory: each rule takes the rows and returns the new ones;
/// `KitchenInventoryManager` saves them and moves the reminders.
extension UseByDate {
    /// `inventory` with `date` (nil = "No date") set for an At home item. `row` carries it; `replaced` are the
    /// earlier date-only rows of that name, whose reminders no longer apply.
    static func setting(
        _ date: Date?, for item: KitchenItem, in inventory: [KitchenInventoryModel], now: Date
    ) -> (inventory: [KitchenInventoryModel], row: KitchenInventoryModel, replaced: [KitchenInventoryModel]) {
        let row = KitchenInventoryModel(
            name: item.name, category: .other, quantity: max(item.quantity, 1), unit: item.unit,
            // Never before the put-away date, or the row would read as an earlier purchase's (`setRow`).
            purchaseDate: max(now, item.dateAdded), expiryDate: date
        )
        let rest = dropping([item.name], from: inventory)
        return (rest.inventory + [row], row, rest.dropped)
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
}
