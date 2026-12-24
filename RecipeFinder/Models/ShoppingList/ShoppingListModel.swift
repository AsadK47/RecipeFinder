import Foundation

private let shoppingListModelLogger = AppLogger.logger(category: "ShoppingListModel")

struct ShoppingListModel: Identifiable, Codable, Hashable {
    // Synthesized (all-field) Equatable/Hashable on purpose: id-only equality made SwiftUI treat a checked or re-quantified
    // item as unchanged, so its row never redrew. Look items up by `id` explicitly instead.
    var id: UUID = UUID()
    var name: String
    var quantity: Int
    var unit: String
    var isChecked: Bool = false
    var isCompleted: Bool = false
    var category: String
    var dateAdded: Date
    /// Stores this item is bought at; empty means "anywhere", so it shows under every store filter.
    var stores: [String] = []
    var isRecurring: Bool = false

    /// The most one shopping line holds: `ShoppingListManager` refuses or caps above it, the amount sheet stops at it
    /// and the plan's card asks for no more. Grams and millilitres go higher: 999 g is one big chicken, not a typo.
    static func maxQuantity(unit: String) -> Int {
        ["g", "ml"].contains(RecipeShoppingList.canonicalUnitKey(unit)) ? 99_999 : 999
    }

    /// `quantity` within what a line holds. Both inits keep to it, a backup's amount through
    /// `wholeQuantity`, so a damaged backup or iCloud row can't overflow the sums that add lines up.
    static func clampedQuantity(_ quantity: Int, unit: String) -> Int {
        min(max(quantity, 1), maxQuantity(unit: unit))
    }

    /// A recipe's or backup's amount as a whole number a line holds. Clamped before the conversion: `Int(_:)` traps on a
    /// `Double` past its range.
    static func wholeQuantity(_ amount: Double, unit: String) -> Int {
        guard !amount.isNaN else { return 1 }
        return Int(min(max(amount.rounded(), 1), Double(maxQuantity(unit: unit))))
    }

    init(id: UUID = UUID(), name: String, isChecked: Bool = false, quantity: Int = 1, unit: String = "", category: String = "Other", dateAdded: Date = Date(), stores: [String] = [], isRecurring: Bool = false) {
        self.id = id
        self.name = name
        self.isChecked = isChecked
        self.isCompleted = isChecked
        self.quantity = Self.clampedQuantity(quantity, unit: unit)
        self.unit = unit
        self.category = category
        self.dateAdded = dateAdded
        self.stores = stores
        self.isRecurring = isRecurring
    }

    /// Keys only older builds wrote; read once to migrate, never encoded.
    private enum LegacyKeys: String, CodingKey {
        case preferredStore
    }

    // Custom decoder so JSON predating isRecurring/isCompleted/stores decodes with safe defaults instead of throwing .keyNotFound.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id             = try c.decode(UUID.self,   forKey: .id)
        name           = try c.decode(String.self, forKey: .name)
        unit           = try c.decode(String.self, forKey: .unit)
        quantity       = try decoder.isReadingBackup
            ? Self.wholeQuantity(c.backupAmount(forKey: .quantity), unit: unit)
            : Self.clampedQuantity(c.decode(Int.self, forKey: .quantity), unit: unit)
        isChecked      = try c.decode(Bool.self,   forKey: .isChecked)
        // Added after v1: absent reads as the default; present-but-malformed also reads as the default so the line
        // still loads, and is logged.
        func tolerant<T: Decodable>(_ type: T.Type, _ key: CodingKeys) -> T? {
            do {
                return try c.decodeIfPresent(type, forKey: key)
            } catch {
                shoppingListModelLogger.error("⚠️ Shopping field '\(key.stringValue, privacy: .public)' unreadable, using its default: \(error.localizedDescription)")
                return nil
            }
        }
        isCompleted    = tolerant(Bool.self, .isCompleted) ?? isChecked
        category       = try c.decode(String.self, forKey: .category)
        dateAdded      = try c.decode(Date.self,   forKey: .dateAdded)
        if let decodedStores = tolerant([String].self, .stores) {
            stores = decodedStores
        } else if let legacy = try? decoder.container(keyedBy: LegacyKeys.self).decodeIfPresent(String.self, forKey: .preferredStore) {
            // Older builds tagged at most one store per item. Migration-only key: unreadable means no legacy store.
            stores = [legacy]
        } else {
            stores = []
        }
        isRecurring    = tolerant(Bool.self, .isRecurring) ?? false
    }
}

extension ShoppingListModel {
    /// Same name and unit is one item, so two devices adding "Eggs" fold to one line. Deliberately `nameKey`, not
    /// `addItem`'s `strictFoodKey`: the fold keeps the larger quantity, so a food key would silently collapse a saved
    /// "Zucchini" + "Courgette" pair into one line on the next sync.
    var sameItemKey: String {
        "\(name.nameKey)|\(UnitConversion.canonicalUnit(unit))"
    }

    /// What iCloud sync folds by: `sameItemKey`, but a top-up stays apart from what was bought before it (folded into
    /// one, the plan would ask for the bought part again), while the same top-up made on two devices is one line.
    /// Never depends on the tick, which can arrive late: a key that changed could delete a row another device keeps.
    var syncFoldKey: String {
        topUpNumber == 0 ? sameItemKey : "\(sameItemKey)|\(topUpNumber)"
    }

    /// 0 for an ordinary line, 1 for the first top-up of a food (its lines all bought, or all hidden by the store the
    /// list was showing), 2 for the next… Kept in the id
    /// (UUID version 8 is free for an app's own use; `UUID()` makes version 4), so it needs no new stored field.
    var topUpNumber: Int {
        id.uuid.6 >> 4 == 8 ? Int(id.uuid.15) : 0
    }

    /// A new id that says which top-up its line is (`topUpNumber`).
    static func topUpID(_ number: Int) -> UUID {
        var bytes = UUID().uuid
        bytes.6 = (bytes.6 & 0x0F) | 0x80
        bytes.15 = UInt8(clamping: number)
        return UUID(uuid: bytes)
    }

    /// This item with what copies of it from other devices add. Order-free, so every device folds the same:
    /// the largest quantity (never a sum — a device that has seen fewer copies would count differently), still to
    /// buy unless every copy was ticked, every store, recurring if any copy was.
    func folding(_ others: [ShoppingListModel]) -> ShoppingListModel {
        var folded = self
        for other in others {
            folded.quantity = max(folded.quantity, other.quantity)
            folded.isChecked = folded.isChecked && other.isChecked
            folded.isCompleted = folded.isCompleted && other.isCompleted
            folded.isRecurring = folded.isRecurring || other.isRecurring
            folded.stores += other.stores.filter { !folded.stores.contains($0) }
        }
        return folded
    }

    /// Whether the item belongs on the list while shopping at `store`; `nil` means every store ("All").
    /// Untagged items can be bought anywhere, so they show under every store.
    func isAvailable(at store: String?) -> Bool {
        guard let store else { return true }
        return stores.isEmpty || stores.contains(store)
    }
}

/// Rules for the user's own list of grocery stores.
enum GroceryStoreNames {
    /// The trimmed name to save, or nil when it's blank or already in `existing` (ignoring case).
    static func validated(_ raw: String, existing: [String]) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let taken = existing.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
        return taken ? nil : name
    }
}

/// What happened when the cook renamed a store, so the Stores sheet can say why a rename didn't save.
enum StoreRenameResult: Equatable, Sendable {
    case renamed
    case blankName
    case nameTaken
    /// The store left the list (deleted or renamed on another device via iCloud) while the rename alert was open.
    case storeGone

    /// The alert text for a rename that didn't save; nil when it did.
    func failureMessage(store: String, newName: String) -> String? {
        switch self {
        case .renamed: nil
        case .blankName: "A store needs a name."
        case .nameTaken: "You already have a store called \(newName.trimmingCharacters(in: .whitespacesAndNewlines))."
        case .storeGone: "\(store) was changed on another device. Your Stores shows the latest list."
        }
    }
}
