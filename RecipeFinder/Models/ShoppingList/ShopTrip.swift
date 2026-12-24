import Foundation

/// "I'm in the shop": what's still to get, in aisle order, and what's already in the basket (ticked = bought).
/// Same-name items share one row ("Carrots · 454 g + 2 cups"), so the cook picks them up once.
struct ShopTrip: Equatable {
    static let empty = ShopTrip(items: [], store: nil)

    /// One thing to pick up: every list item with this name (case and spaces ignored) in this aisle.
    struct Row: Identifiable, Equatable {
        /// The first of `items` in list order — not tick order, so the row keeps its id as it's ticked.
        let first: ShoppingListModel
        let items: [ShoppingListModel]

        /// Same units add up ("2 cups" + "1 cup" → "3 cups"); different ones join ("454 g + 2 cups"). Ticked items in a
        /// unit with more to buy are left out, so with 2 bought the row says what's left. Empty for a lone 1 with no
        /// unit, as on To buy (`ShopTrip.amount(_:)`).
        let amount: String

        init(first: ShoppingListModel, rest: [ShoppingListModel] = []) {
            self.first = first
            items = [first] + rest
            let unitsToBuy = Set(items.filter { !$0.isChecked }.map { UnitConversion.canonicalUnit($0.unit) })
            let counted = items.filter { !$0.isChecked || !unitsToBuy.contains(UnitConversion.canonicalUnit($0.unit)) }
            var totals: [(unit: String, key: String, quantity: Int)] = []
            for item in counted {
                let key = UnitConversion.canonicalUnit(item.unit)
                if let index = totals.firstIndex(where: { $0.key == key }) {
                    totals[index].quantity += item.quantity
                } else {
                    totals.append((item.unit, key, item.quantity))
                }
            }
            amount = counted.count == 1
                ? counted.map { ShopTrip.amount($0) }.joined()
                : totals.map { ShopTrip.amount(quantity: $0.quantity, unit: $0.unit) }.joined(separator: " + ")
        }

        var id: UUID { first.id }
        var name: String { first.name }
        var category: String { first.category }
        /// In the basket once every item in it is ticked.
        var isChecked: Bool { items.allSatisfy(\.isChecked) }
        /// The items a tap flips: unticked ones when the row isn't done yet, else all of them (untick the row).
        var idsToToggle: [UUID] {
            isChecked ? items.map(\.id) : items.filter { !$0.isChecked }.map(\.id)
        }

        /// `idsToToggle`, but unticking a row undoes this trip's ticks alone: what was bought before stays ticked.
        func idsToToggle(tickedThisTrip: Set<UUID>) -> [UUID] {
            let undone = idsToToggle.filter { tickedThisTrip.contains($0) }
            return isChecked && !undone.isEmpty ? undone : idsToToggle
        }
    }

    let rows: [Row]
    let toGet: [Row]
    let inBasket: [Row]
    /// Basket rows holding a one-off, which Done moves At home (staples stay on the list for next time).
    private let goingAway: Int
    /// The basket rows' items — what Done puts away (this store's ticks only). A partly ticked row isn't in the basket,
    /// so its ticked half stays on the list until the row is done.
    let basketIDs: Set<UUID>

    /// `store` nil = every item; otherwise items set to another store stay off the trip, as on To buy. Aisles follow
    /// the order learned at this store (`aisleOrder`).
    init(items: [ShoppingListModel], store: String?, aisleOrder: AisleOrder = AisleOrder()) {
        // Aisle order by category, then name — not grouped()'s unticked-first, which moved a row as it was ticked.
        let visible = ShoppingListGrouping.grouped(items.filter { $0.isAvailable(at: store) }, aisleOrder: aisleOrder, store: store)
            .flatMap { $0.value.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending } }
        var keys: [String] = []
        var byKey: [String: [ShoppingListModel]] = [:]
        for item in visible {
            let key = Self.rowKey(item)
            if byKey[key] == nil { keys.append(key) }
            byKey[key, default: []].append(item)
        }
        // Within a row, list order: grouped() puts unticked first, which would flip the row's id and amount on a tick.
        let position = Dictionary(items.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        rows = keys.compactMap { key -> Row? in
            let group = (byKey[key] ?? []).sorted { (position[$0.id] ?? 0) < (position[$1.id] ?? 0) }
            guard let first = group.first else { return nil }
            return Row(first: first, rest: Array(group.dropFirst()))
        }
        toGet = rows.filter { !$0.isChecked }
        inBasket = rows.filter { $0.isChecked }
        basketIDs = Set(inBasket.flatMap { $0.items.map(\.id) })
        goingAway = inBasket.filter { $0.items.contains { !$0.isRecurring } }.count
    }

    var total: Int { rows.count }
    var isDone: Bool { toGet.isEmpty && !inBasket.isEmpty }
    var progressText: String { "\(inBasket.count) of \(total) in the basket" }
    var doneTitle: String { goingAway == 0 ? "Done" : "Done · put \(goingAway) away" }

    /// The To buy row's amount: "200 g", not "200" — a bare number read as 200 items; "16 cloves", not "16 clove".
    /// Empty for a lone 1 with no unit, which adds nothing to the name.
    static func amount(_ item: ShoppingListModel) -> String {
        item.quantity == 1 && item.unit.isBlank ? "" : amount(quantity: item.quantity, unit: item.unit)
    }

    /// Trims the unit once here, so a blank or padded one (" ", " g ") never leaks spacing into any amount.
    private static func amount(quantity: Int, unit: String) -> String {
        let unit = unit.trimmed
        return unit.isEmpty ? "\(quantity)" : "\(quantity) \(UnitConversion.unitText(unit, quantity: quantity))"
    }

    /// Name and aisle: the same food filed in two aisles stays two rows, each where the cook walks past it.
    private static func rowKey(_ item: ShoppingListModel) -> String {
        item.category + "\u{1F}" + item.name.nameKey
    }
}
