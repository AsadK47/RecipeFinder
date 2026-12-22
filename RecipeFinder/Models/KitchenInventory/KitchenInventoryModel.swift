import Foundation

struct KitchenInventoryModel: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var category: IngredientCategory
    var quantity: Double
    var unit: String
    var storageLocation: StorageLocation
    var purchaseDate: Date
    var expiryDate: Date?
    var notes: String?
    var isLowStock: Bool
    var minimumQuantity: Double?

    enum CodingKeys: String, CodingKey {
        case id, name, category, quantity, unit, storageLocation, purchaseDate, expiryDate, notes, isLowStock, minimumQuantity
    }

    /// `quantity` as long as it's a real number, else 1. Both inits go through it: `JSONEncoder` throws on infinity and
    /// not-a-number, so one damaged iCloud row would stop every backup. No upper limit, as a row can hold 500 g.
    private static func finiteQuantity(_ quantity: Double) -> Double {
        quantity.isFinite ? quantity : 1
    }

    /// 0 when the restock level isn't a real number, for the same reason. Not nil: `UseByDate.isDateOnly` reads nil as a
    /// row that may be deleted with its date.
    private static func finiteMinimum(_ minimum: Double?) -> Double? {
        minimum.map { $0.isFinite ? $0 : 0 }
    }

    init(
        id: UUID = UUID(),
        name: String,
        category: IngredientCategory,
        quantity: Double,
        unit: String,
        storageLocation: StorageLocation = .pantry,
        purchaseDate: Date = Date(),
        expiryDate: Date? = nil,
        notes: String? = nil,
        isLowStock: Bool = false,
        minimumQuantity: Double? = nil
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.quantity = Self.finiteQuantity(quantity)
        self.unit = unit
        self.storageLocation = storageLocation
        self.purchaseDate = purchaseDate
        self.expiryDate = expiryDate
        self.notes = notes
        self.isLowStock = isLowStock
        self.minimumQuantity = Self.finiteMinimum(minimumQuantity)
    }

    /// Reads as the synthesized decoder would, except that a backup's odd fields don't fail the whole restore.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard !decoder.isReadingBackup else {
            try self.init(backup: c)
            return
        }
        try self.init(
            id: c.decode(UUID.self, forKey: .id),
            name: c.decode(String.self, forKey: .name),
            category: c.decode(IngredientCategory.self, forKey: .category),
            quantity: c.decode(Double.self, forKey: .quantity),
            unit: c.decode(String.self, forKey: .unit),
            storageLocation: c.decode(StorageLocation.self, forKey: .storageLocation),
            purchaseDate: c.decode(Date.self, forKey: .purchaseDate),
            expiryDate: c.decodeIfPresent(Date.self, forKey: .expiryDate),
            notes: c.decodeIfPresent(String.self, forKey: .notes),
            isLowStock: c.decode(Bool.self, forKey: .isLowStock),
            minimumQuantity: c.decodeIfPresent(Double.self, forKey: .minimumQuantity)
        )
    }

    /// A backup's row: only an unreadable id or name refuses it. The defaults are those of a stored row
    /// (`CoreDataKitchenStore`), apart from the bought date.
    private init(backup c: KeyedDecodingContainer<CodingKeys>) throws {
        let useBy = c.backupValue(Date.self, forKey: .expiryDate)
        // A lost use-by isn't the cook's "No date": with an unknown bought date the row leaves the At home item its
        // estimate (`UseByDate.setRow`).
        let lostUseBy = useBy == nil && c.hasValue(forKey: .expiryDate)
        // A lost bought date reads as a day past the use-by (saved as the start of its day), late enough for the row to
        // stay that item's set date even when both were set today.
        let bought = lostUseBy
            ? nil : c.backupValue(Date.self, forKey: .purchaseDate) ?? useBy?.addingTimeInterval(24 * 60 * 60)
        try self.init(
            id: c.decode(UUID.self, forKey: .id),
            name: c.decode(String.self, forKey: .name),
            category: c.backupValue(IngredientCategory.self, forKey: .category) ?? .other,
            quantity: c.backupAmount(forKey: .quantity),
            unit: c.backupValue(String.self, forKey: .unit) ?? "",
            storageLocation: c.backupValue(StorageLocation.self, forKey: .storageLocation) ?? .pantry,
            purchaseDate: bought ?? UseByDate.undated,
            expiryDate: useBy,
            notes: c.backupValue(String.self, forKey: .notes),
            isLowStock: c.backupValue(Bool.self, forKey: .isLowStock) ?? false,
            minimumQuantity: c.optionalBackupAmount(forKey: .minimumQuantity)
        )
    }

    var daysUntilExpiry: Int? {
        guard let expiryDate = expiryDate else { return nil }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let expiryDay = calendar.startOfDay(for: expiryDate)
        let components = calendar.dateComponents([.day], from: today, to: expiryDay)
        return components.day
    }
    
    var isExpiringSoon: Bool {
        guard let days = daysUntilExpiry else { return false }
        return days >= 0 && days <= 3
    }
    
    var isExpired: Bool {
        guard let days = daysUntilExpiry else { return false }
        return days < 0
    }
    
    var expiryStatusText: String {
        guard let days = daysUntilExpiry else { return "No expiry date" }
        
        if days < 0 {
            return "Expired \(abs(days)) day\(abs(days) == 1 ? "" : "s") ago"
        } else if days == 0 {
            return "Expires today"
        } else if days == 1 {
            return "Expires tomorrow"
        } else if days <= 3 {
            return "Expires in \(days) days"
        } else {
            return "Expires in \(days) days"
        }
    }
    
    var needsRestock: Bool {
        guard let min = minimumQuantity else { return isLowStock }
        return quantity <= min
    }
}

enum IngredientCategory: String, Codable, CaseIterable {
    case produce = "Produce"
    case dairy = "Dairy & Eggs"
    case meat = "Meat & Seafood"
    case grains = "Grains & Pasta"
    case spices = "Spices & Herbs"
    case condiments = "Condiments & Sauces"
    case beverages = "Beverages"
    case snacks = "Snacks"
    case frozen = "Frozen Foods"
    case canned = "Canned Goods"
    case baking = "Baking Supplies"
    case other = "Other"

    /// Fall back to `.other` on an unknown/renamed raw value so one drifted item can't fail the whole inventory decode.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = IngredientCategory(rawValue: raw) ?? .other
    }
}

enum StorageLocation: String, Codable, CaseIterable {
    case pantry = "Pantry"
    case fridge = "Refrigerator"
    case freezer = "Freezer"
    case cabinet = "Cabinet"
    case counter = "Counter"

    /// Fall back to `.pantry` on an unknown/renamed raw value so one drifted item can't fail the whole inventory decode.
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = StorageLocation(rawValue: raw) ?? .pantry
    }
}
