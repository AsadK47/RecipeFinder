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

    /// Reads as the synthesized decoder would, except that a backup's odd amounts don't fail the whole restore.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        category = try c.decode(IngredientCategory.self, forKey: .category)
        quantity = Self.finiteQuantity(
            try decoder.isReadingBackup ? c.backupAmount(forKey: .quantity) : c.decode(Double.self, forKey: .quantity)
        )
        unit = try c.decode(String.self, forKey: .unit)
        storageLocation = try c.decode(StorageLocation.self, forKey: .storageLocation)
        purchaseDate = try c.decode(Date.self, forKey: .purchaseDate)
        expiryDate = try c.decodeIfPresent(Date.self, forKey: .expiryDate)
        notes = try c.decodeIfPresent(String.self, forKey: .notes)
        isLowStock = try c.decode(Bool.self, forKey: .isLowStock)
        minimumQuantity = Self.finiteMinimum(
            try decoder.isReadingBackup
                ? c.optionalBackupAmount(forKey: .minimumQuantity)
                : c.decodeIfPresent(Double.self, forKey: .minimumQuantity)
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
