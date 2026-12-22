import Foundation

/// One line of At home: a food the cook has, how much, and when it was put away.
struct KitchenItem: Identifiable, Codable, Equatable, Hashable {
    let id: UUID
    var name: String
    var category: String
    var quantity: Double
    var unit: String
    var dateAdded: Date

    /// The most the At home stepper counts to; `updateQuantity(for:delta:)` stops here and the row's + greys out.
    static let maxQuantity: Double = 99

    /// `quantity` within what a line holds; part amounts (2.5) stay. Both inits go through it, so a damaged backup or
    /// iCloud row can't reach the row's `Int(_:)`, which traps past its range.
    static func clampedQuantity(_ quantity: Double) -> Double {
        // Also false for a not-a-number amount.
        guard quantity > 0 else { return 1 }
        return min(quantity, maxQuantity)
    }

    enum CodingKeys: String, CodingKey {
        case id, name, category, quantity, unit, dateAdded
    }

    /// Same name is one item when iCloud brings copies from two devices, so both adding "Eggs" leaves one line.
    /// Narrower than `addItem`, which also refuses the same food under its UK/US name.
    var sameItemKey: String { name.nameKey }

    init(id: UUID = UUID(), name: String, category: String, quantity: Double = 1, unit: String = "item", dateAdded: Date = Date()) {
        self.id = id
        self.name = name
        self.category = category
        self.quantity = Self.clampedQuantity(quantity)
        self.unit = unit
        self.dateAdded = dateAdded
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        category = try container.decode(String.self, forKey: .category)
        quantity = Self.clampedQuantity(
            decoder.isReadingBackup
                ? container.backupAmount(forKey: .quantity)
                : try container.decodeIfPresent(Double.self, forKey: .quantity) ?? 1
        )
        unit = try container.decodeIfPresent(String.self, forKey: .unit) ?? "item"
        // Fixed, not Date(): a blob from a build that didn't save it must decode the same every launch, or the kept
        // copy would never match the Core Data rows and they'd be rewritten on each launch.
        dateAdded = try container.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date(timeIntervalSinceReferenceDate: 0)
    }
}

extension KitchenItem {
    /// At home's sections: categories A to Z, names A to Z inside each.
    static func grouped(_ items: [KitchenItem]) -> [(category: String, items: [KitchenItem])] {
        Dictionary(grouping: items, by: \.category)
            .sorted { $0.key < $1.key }
            .map { category, items in
                (category, items.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
            }
    }

    /// `items` with any whose stored category isn't a current name filed under the right one.
    static func refiled(_ items: [KitchenItem]) -> [KitchenItem] {
        items.map { item in
            var updated = item
            updated.category = CategoryClassifier.normalizedCategory(item.category, for: item.name)
            return updated
        }
    }

    /// Where `name` is At home, by `IngredientNormalizer.strictFoodKey` as `hasItem` and `addItem` match: a ✓ on
    /// "Courgette" with "Zucchini" At home is the Zucchini line. A line named exactly so goes first, so with an older
    /// "Zucchini" + "Courgette" pair it's the line that was tapped.
    static func index(of name: String, in items: [KitchenItem]) -> Int? {
        let key = IngredientNormalizer.strictFoodKey(name)
        return items.firstIndex { $0.name.nameKey == name.nameKey }
            ?? items.firstIndex { IngredientNormalizer.strictFoodKey($0.name) == key }
    }

    /// `items` once the bought `names` are put away: the same food already there counts as put away `now`, a new one
    /// is added. `names` in the result are the lines touched, whose older set use-by no longer applies.
    static func puttingAway(
        _ names: [String], into items: [KitchenItem], now: Date
    ) -> (items: [KitchenItem], names: [String]) {
        var updated = items
        var putAwayNames: [String] = []
        for name in names {
            let trimmed = name.trimmed
            guard !trimmed.isEmpty else { continue }
            let key = IngredientNormalizer.strictFoodKey(trimmed)
            if let index = updated.firstIndex(where: { IngredientNormalizer.strictFoodKey($0.name) == key }) {
                updated[index].dateAdded = now
                // The line's own name: a "Courgette" bought tops up "Zucchini", whose old date must go too.
                putAwayNames.append(updated[index].name)
            } else {
                putAwayNames.append(trimmed)
                updated.append(KitchenItem(
                    name: trimmed, category: CategoryClassifier.normalizedCategory(nil, for: trimmed), dateAdded: now
                ))
            }
        }
        return (updated, putAwayNames)
    }
}
