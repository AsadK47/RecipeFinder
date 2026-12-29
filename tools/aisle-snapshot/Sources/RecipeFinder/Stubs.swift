import Foundation

// The copied files name these types; the real ones need SwiftUI, UIKit or Core Data. What a line is called,
// how it adds up and where it files is all the app's own code; saving, iCloud and restoring a backup are checked in CI.

struct RecipeModel: Identifiable {
    let id: UUID
    let name: String
    let baseServings: Int
    let currentServings: Int
    let ingredients: [Ingredient]
    let lastCookedAt: Date?

    var scaleFactor: Double { baseServings > 0 ? Double(currentServings) / Double(baseServings) : 1 }
}

// MARK: - What `ShoppingListManager` and `KitchenInventoryManager` save to and call on

/// Keeps its values in memory.
final class LocalStore: @unchecked Sendable {
    static let shared = LocalStore()
    private let lock = NSLock()
    private var values: [String: Data] = [:]

    func data(forKey key: String) -> Data? { lock.withLock { values[key] } }
    func set(_ value: Data?, forKey key: String) { lock.withLock { values[key] = value } }
    func bool(forKey key: String) -> Bool { decodable(Bool.self, forKey: key) ?? false }
    func set(_ value: Bool, forKey key: String) { setEncodable(value, forKey: key) }
    func setEncodable<T: Encodable>(_ value: T, forKey key: String) { set(try? JSONEncoder().encode(value), forKey: key) }
    func decodable<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
}

@MainActor
protocol KitchenStoring: AnyObject {
    func fetchItems() throws -> [KitchenItem]
    func replaceItems(with items: [KitchenItem]) throws
    func fetchInventory() throws -> [KitchenInventoryModel]
    func replaceInventory(with items: [KitchenInventoryModel]) throws
}

@MainActor
protocol ShoppingListStoring: AnyObject {
    func fetchItems() throws -> [ShoppingListModel]
    func replaceItems(with items: [ShoppingListModel]) throws
    func fetchStores() throws -> [String]
    func replaceStores(with stores: [String]) throws
}

final class PersistenceController: Sendable {
    static let shared = PersistenceController()
}

final class CoreDataShoppingListStore: ShoppingListStoring {
    init(persistence: PersistenceController) {}
    func fetchItems() -> [ShoppingListModel] { [] }
    func replaceItems(with items: [ShoppingListModel]) {}
    func fetchStores() -> [String] { [] }
    func replaceStores(with stores: [String]) {}
}

final class CoreDataKitchenStore: KitchenStoring {
    init(persistence: PersistenceController) {}
    func fetchItems() -> [KitchenItem] { [] }
    func replaceItems(with items: [KitchenItem]) {}
    func fetchInventory() -> [KitchenInventoryModel] { [] }
    func replaceInventory(with items: [KitchenInventoryModel]) {}
}

/// Reads and writes the store alone: no kept copy, no iCloud.
@MainActor
final class MirroredSnapshot<Value: Codable & Equatable> {
    struct SyncRules {
        struct SameThing {
            let key: (Value) -> AnyHashable
            let rank: (Value) -> String
            let fold: (_ kept: Value, _ others: [Value]) -> Value
        }

        static func iCloudRules<ID: Hashable>(
            storage: LocalStore, store: AnyObject, id: (Value) -> ID, sameThing: SameThing? = nil
        ) -> SyncRules { SyncRules() }
    }

    let isUnreadable = false
    private let fetch: () throws -> [Value]
    private let replace: ([Value]) throws -> Void

    init(
        blobKey: String, storage: LocalStore,
        fetch: @escaping () throws -> [Value], replace: @escaping ([Value]) throws -> Void, sync: SyncRules
    ) {
        self.fetch = fetch
        self.replace = replace
    }

    func load() -> [Value] { (try? fetch()) ?? [] }
    func save(_ values: [Value]) { try? replace(values) }
    func removeAll() { try? replace([]) }
}

/// The rule of the real `BackupMerge.merged`, which shares its file with recipes and badges. A change there shows in CI alone.
enum BackupMerge {
    static func merged<T: Identifiable>(existing: [T], incoming: [T]) -> [T] {
        var seen = Set(existing.map(\.id))
        return existing + incoming.filter { seen.insert($0.id).inserted }
    }
}

@MainActor
final class BadgeManager {
    enum Badge { case shoppingExpert }
    static let shared = BadgeManager()
    func unlockBadge(_ badge: Badge) {}
}

/// The window of the real `UseSoon`, which shares its file with recipe matching. No suite here reads either value.
enum UseSoon {
    static let windowDays = 3
    static func whenLabel(daysLeft: Int, day: Date, calendar: Calendar) -> String { "" }
}

struct PendingNotification {}

/// Sets no reminder, and says they aren't allowed.
@MainActor
final class NotificationManager {
    enum Authorization { case notDetermined, denied, authorized }
    static let shared = NotificationManager()
    func authorizationStatus() async -> Authorization { .denied }
    func pendingNotifications() async -> [PendingNotification] { [] }
    func scheduleExpiryNotification(for item: KitchenInventoryModel) {}
    func scheduleExpiryNotifications(for items: [KitchenInventoryModel]) {}
    func syncExpiryNotification(for item: KitchenInventoryModel) {}
    func matchExpiryNotifications(to items: [KitchenInventoryModel], leftAlone: Set<UUID>, pending: [PendingNotification]) {}
    func cancelExpiryNotification(for itemId: UUID) {}
}

@MainActor
final class HapticManager {
    static let shared = HapticManager()
    func light() {}
    func medium() {}
    func rigid() {}
    func success() {}
    func warning() {}
    func error() {}
    func selection() {}
    func celebrate() {}
    func delete() {}
}

/// The marks `IngredientLineParser` takes off the front of a line.
enum RecipeParser {
    static let listMarkerCharacters = "•-*▪▫◦‣·∙●○▶►➤➥➢▢□☐◻◽◾◼"
}
