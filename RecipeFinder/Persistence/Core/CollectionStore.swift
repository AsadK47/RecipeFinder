import CoreData
import Foundation

private let collectionStoreLogger = AppLogger.logger(category: "CollectionStore")

/// Where collections live once moved out of the `LocalStore` blob: Core Data in the app, a fake in tests.
@MainActor
protocol CollectionStoring: StoreFileIdentifying {
    /// Every stored collection, in list order.
    func fetchCollections() throws -> [RecipeCollection]
    /// Collections whose recipe list the store holds but can't read; `fetchCollections` returns them without recipes.
    var unreadableListIDs: Set<UUID> { get }
    /// Makes the store hold exactly these collections, in this order. An unreadable list stays as it is until there
    /// are recipes to put in its place.
    func replaceCollections(with collections: [RecipeCollection]) throws
    /// Writes the recipe lists of `collections` over the unreadable ones and touches nothing else, so it's safe with a
    /// list that lacks some of the store's collections.
    func repairUnreadableLists(from collections: [RecipeCollection]) throws
}

enum CollectionStoreError: LocalizedError {
    case storeUnavailable

    var errorDescription: String? {
        switch self {
        case .storeUnavailable: "The recipe database isn't open."
        }
    }
}

/// `CollectionEntity` rows (RecipeModel 16), one per collection, `sortOrder` = list position. Rows are updated in place
/// by id (not deleted and re-inserted) so sync later sees edits, not churn. KVC on plain `NSManagedObject`, like
/// `CoreDataCookDateStore`.
@MainActor
final class CoreDataCollectionStore: CollectionStoring {
    static let entityName = "CollectionEntity"

    private let persistence: PersistenceController
    private(set) var unreadableListIDs: Set<UUID> = []

    var storeFileID: String? { persistence.storeFileID }

    init(persistence: PersistenceController) {
        self.persistence = persistence
    }

    private func readyContext() throws -> NSManagedObjectContext {
        guard persistence.ensureStoreIsReady() else { throw CollectionStoreError.storeUnavailable }
        return persistence.container.viewContext
    }

    private func fetchRows(in context: NSManagedObjectContext) throws -> [NSManagedObject] {
        let request = NSFetchRequest<NSManagedObject>(entityName: Self.entityName)
        request.sortDescriptors = [
            NSSortDescriptor(key: "sortOrder", ascending: true),
            NSSortDescriptor(key: "createdAt", ascending: true),
        ]
        return try context.fetch(request)
    }

    func fetchCollections() throws -> [RecipeCollection] {
        unreadableListIDs = []
        let context = try readyContext()
        let decoder = JSONDecoder()
        let rows = try fetchRows(in: context)
        let readable = Self.readableLists(in: rows, decoder: decoder)
        return rows.compactMap { row in
            guard let id = row.value(forKey: "id") as? UUID else { return nil }
            let recipeIDs = Self.recipeIDs(in: row, decoder: decoder) ?? readable[id]
            if recipeIDs == nil { unreadableListIDs.insert(id) }
            return RecipeCollection(
                id: id,
                name: row.value(forKey: "name") as? String ?? "",
                colorName: (row.value(forKey: "colorName") as? String).flatMap(CollectionColor.init(rawValue:)) ?? .blue,
                recipeIDs: recipeIDs ?? [],
                createdAt: row.value(forKey: "createdAt") as? Date ?? .distantPast
            )
        }
    }

    /// Nil when the list is damaged or missing (an empty collection is saved as an empty list), so one bad row keeps
    /// its name rather than failing every collection.
    private static func recipeIDs(in row: NSManagedObject, decoder: JSONDecoder) -> [UUID]? {
        guard let data = row.value(forKey: "recipeIDs") as? Data else { return nil }
        do {
            return try decoder.decode([UUID].self, from: data)
        } catch {
            collectionStoreLogger.error("❌ Unreadable recipe list in a collection row: \(error.localizedDescription)")
            return nil
        }
    }

    /// iCloud sync can leave two rows of one collection: the first readable list, even an empty one, is the collection's.
    private static func readableLists(in rows: [NSManagedObject], decoder: JSONDecoder) -> [UUID: [UUID]] {
        var lists: [UUID: [UUID]] = [:]
        for row in rows {
            guard let id = row.value(forKey: "id") as? UUID, lists[id] == nil else { continue }
            lists[id] = recipeIDs(in: row, decoder: decoder)
        }
        return lists
    }

    func replaceCollections(with collections: [RecipeCollection]) throws {
        let context = try readyContext()
        guard let entity = NSEntityDescription.entity(forEntityName: Self.entityName, in: context) else {
            throw CollectionStoreError.storeUnavailable
        }
        do {
            let stillUnreadable = try apply(collections, entity: entity, in: context)
            if context.hasChanges { try context.save() }
            unreadableListIDs = stillUnreadable
        } catch {
            // Rolled back so half-applied rows don't ride along with the next unrelated save.
            context.rollback()
            throw error
        }
    }

    func repairUnreadableLists(from collections: [RecipeCollection]) throws {
        let context = try readyContext()
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        do {
            for row in try fetchRows(in: context) where Self.recipeIDs(in: row, decoder: decoder) == nil {
                guard let id = row.value(forKey: "id") as? UUID,
                      let match = collections.first(where: { $0.id == id }), !match.recipeIDs.isEmpty else { continue }
                row.setValue(try encoder.encode(match.recipeIDs), forKey: "recipeIDs")
            }
            if context.hasChanges { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
        unreadableListIDs.subtract(collections.filter { !$0.recipeIDs.isEmpty }.map(\.id))
    }

    /// Returns the collections whose unreadable list was left as it is.
    private func apply(
        _ collections: [RecipeCollection], entity: NSEntityDescription, in context: NSManagedObjectContext
    ) throws -> Set<UUID> {
        var rowsByID: [UUID: NSManagedObject] = [:]
        let rows = try fetchRows(in: context)
        let readable = Self.readableLists(in: rows, decoder: JSONDecoder())
        for row in rows {
            // Rows without an id, or a second row with the same id, can't be matched to a collection.
            if let id = row.value(forKey: "id") as? UUID, rowsByID[id] == nil {
                rowsByID[id] = row
            } else {
                context.delete(row)
            }
        }
        let encoder = JSONEncoder()
        var stillUnreadable = Set<UUID>()
        for (index, collection) in collections.enumerated() {
            let storedRow = rowsByID.removeValue(forKey: collection.id)
            let row = storedRow ?? NSManagedObject(entity: entity, insertInto: context)
            row.setIfChanged(collection.id as NSUUID, forKey: "id")
            row.setIfChanged(collection.name as NSString, forKey: "name")
            row.setIfChanged(collection.colorName.rawValue as NSString, forKey: "colorName")
            if storedRow != nil, collection.recipeIDs.isEmpty, readable[collection.id] == nil {
                // Written as empty, the loss would look like the cook's own edit, here and on their other devices.
                stillUnreadable.insert(collection.id)
            } else {
                row.setIfChanged(try encoder.encode(collection.recipeIDs) as NSData, forKey: "recipeIDs")
            }
            row.setIfChanged(collection.createdAt as NSDate, forKey: "createdAt")
            row.setIfChanged(NSNumber(value: Int32(clamping: index)), forKey: "sortOrder")
        }
        for leftover in rowsByID.values { context.delete(leftover) }
        return stillUnreadable
    }
}

extension NSManagedObject {
    /// Unchanged rows stay unchanged, so a save (and later sync) only sees the rows that were edited. Nil clears.
    func setIfChanged(_ value: NSObject?, forKey key: String) {
        guard (self.value(forKey: key) as? NSObject) != value else { return }
        setValue(value, forKey: key)
    }
}
