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

// MARK: - What `ShoppingListManager` saves to and calls on

/// Keeps its values in memory.
final class LocalStore: @unchecked Sendable {
    static let shared = LocalStore()
    private let lock = NSLock()
    private var values: [String: Data] = [:]

    func data(forKey key: String) -> Data? { lock.withLock { values[key] } }
    func set(_ value: Data?, forKey key: String) { lock.withLock { values[key] = value } }
    func setEncodable<T: Encodable>(_ value: T, forKey key: String) { set(try? JSONEncoder().encode(value), forKey: key) }
    func decodable<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
        data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }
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

/// Reads and writes the store alone: no kept copy, no iCloud.
@MainActor
final class MirroredSnapshot<Value> {
    struct SyncRules {
        struct SameThing {
            let key: (Value) -> AnyHashable
            let rank: (Value) -> String
            let fold: (_ kept: Value, _ others: [Value]) -> Value
        }

        static func iCloudRules<ID: Hashable>(
            storage: LocalStore, store: any ShoppingListStoring, id: (Value) -> ID, sameThing: SameThing? = nil
        ) -> SyncRules { SyncRules() }
    }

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
    static func merged(existing: [ShoppingListModel], incoming: [ShoppingListModel]) -> [ShoppingListModel] {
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

@MainActor
protocol KitchenInventoryManaging: AnyObject {
    func putAway(_ names: [String])
}

@MainActor
final class HapticManager {
    static let shared = HapticManager()
    func light() {}
    func medium() {}
    func rigid() {}
    func success() {}
    func error() {}
    func selection() {}
    func celebrate() {}
    func delete() {}
}
