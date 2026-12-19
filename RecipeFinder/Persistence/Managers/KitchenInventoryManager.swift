import SwiftUI

private let logger = AppLogger.logger(category: "KitchenInventory")

/// Behavioural seam so views depend on this protocol, not the `KitchenInventoryManager` singleton, and tests can inject a fake.
@MainActor
protocol KitchenInventoryManaging: AnyObject, Observable {
    var items: [KitchenItem] { get }
    var inventoryItems: [KitchenInventoryModel] { get }
    func groupedItems() -> [(category: String, items: [KitchenItem])]
    func toggleItem(_ name: String, category: String?)
    /// Bought groceries go At home: adds each name not already there, in one save; one already there counts as
    /// bought today (so "Still got the coriander?" doesn't ask about what was just bought).
    func putAway(_ names: [String])
    /// The cook said it's still there: it counts as put away today.
    func stillHave(_ item: KitchenItem)
    func removeItem(_ item: KitchenItem)
    func removeInventoryItem(_ item: KitchenInventoryModel)
    /// The cook's use-by for an At home item; nil = "No date".
    func setUseBy(_ date: Date?, for item: KitchenItem)
    func setUseBy(_ date: Date?, forTracked item: KitchenInventoryModel)
    func answer(_ answer: UseByDate.PastAnswer, for row: UseByRow)
    func clearAll()
    func expiredItems() -> [KitchenInventoryModel]
    func expiringSoonItems() -> [KitchenInventoryModel]
    func lowStockItems() -> [KitchenInventoryModel]
}

private struct KitchenInventoryManagingKey: EnvironmentKey {
    // SwiftUI reads environment defaults on the main actor, so assuming main-actor isolation is safe.
    static var defaultValue: any KitchenInventoryManaging {
        MainActor.assumeIsolated { KitchenInventoryManager.shared }
    }
}

extension EnvironmentValues {
    /// Injected kitchen inventory; defaults to the shared singleton, override with `.environment(\.kitchen, fake)` in tests/previews.
    var kitchen: any KitchenInventoryManaging {
        get { self[KitchenInventoryManagingKey.self] }
        set { self[KitchenInventoryManagingKey.self] = newValue }
    }
}

@MainActor
@Observable
final class KitchenInventoryManager: KitchenInventoryManaging {
	static let shared = KitchenInventoryManager()
    
	static let itemsBlobKey = Constants.UserDefaultsKeys.kitchenItems
	static let inventoryBlobKey = "kitchenInventoryItems"
	private let migrationKey = "kitchenItemsMigrationCompleted_v1"
	private let sampleDatesRepairKey = "kitchenSampleUseByDatesCleared_v1"
    @ObservationIgnored private let storage: LocalStore
    /// Items and inventory live in Core Data rows; the old `LocalStore` blobs are kept current for one release.
    @ObservationIgnored private let itemsMirror: MirroredSnapshot<KitchenItem>
    @ObservationIgnored private let inventoryMirror: MirroredSnapshot<KitchenInventoryModel>

    private(set) var items: [KitchenItem] = []
    private(set) var inventoryItems: [KitchenInventoryModel] = []
    // O(1) same-food lookups (`IngredientNormalizer.strictFoodKey`), kept in sync with items on every save/load. Observed (not @ObservationIgnored): views call
    // hasItem() in body, and an ignored set meant a removal never redrew the row that showed the item as stocked.
    private var itemNameSet: Set<String> = []
    private var inventoryNameSet: Set<String> = []
    // Pre-grouped and sorted once per save/load; reading it in body is O(1).
    private(set) var groupedItemsCache: [(category: String, items: [KitchenItem])] = []

	private convenience init() {
        self.init(storage: .shared, kitchenStore: CoreDataKitchenStore(persistence: .shared))
		migrateOldDataIfNeeded()
		repairSampleUseByDatesIfNeeded()
	}

    init(storage: LocalStore, kitchenStore: any KitchenStoring) {
        self.storage = storage
        self.itemsMirror = MirroredSnapshot(
            blobKey: Self.itemsBlobKey, storage: storage,
            fetch: { try kitchenStore.fetchItems() },
            replace: { try kitchenStore.replaceItems(with: $0) },
            // The kept copy's quantity and unit stay: units may differ between copies, so neither max nor sum is safe.
            sync: .iCloudRules(
                storage: storage,
                store: kitchenStore,
                id: { $0.id },
                sameThing: .init(key: { AnyHashable($0.sameItemKey) }, rank: { $0.id.uuidString }, fold: { kept, _ in kept })
            )
        )
        self.inventoryMirror = MirroredSnapshot(
            blobKey: Self.inventoryBlobKey, storage: storage,
            fetch: { try kitchenStore.fetchInventory() },
            replace: { try kitchenStore.replaceInventory(with: $0) },
            sync: .iCloudRules(storage: storage, store: kitchenStore, id: { $0.id })
        )
        loadItems()
        loadInventoryItems()
    }
    
    func reload() {
        loadItems()
        loadInventoryItems()
    }

    /// Erase & Reset: removes every kitchen and inventory item. If the store can't delete now, the next launch
    /// finishes it.
    func removeAllKitchenData() {
        // Cancelled first: an expiry reminder outliving its item would fire for something no longer in the kitchen.
        for item in inventoryItems { NotificationManager.shared.cancelExpiryNotification(for: item.id) }
        itemsMirror.removeAll()
        inventoryMirror.removeAll()
        reload()
    }

    private func loadItems() {
        var loaded = itemsMirror.load()
        // One-time migration: items saved under catalog/legacy category names were split into parallel groups.
        let changed = migrateCategories(&loaded)
        items = loaded
        itemNameSet = Set(loaded.map { IngredientNormalizer.strictFoodKey($0.name) })
        groupedItemsCache = computeGroupedItems()
        if changed { itemsMirror.save(loaded) }
    }
    
    /// Re-files items whose stored category isn't a current name; returns whether anything changed.
    private func migrateCategories(_ items: inout [KitchenItem]) -> Bool {
        var changed = false
        for index in items.indices {
            let normalized = CategoryClassifier.normalizedCategory(items[index].category, for: items[index].name)
            if normalized != items[index].category { items[index].category = normalized; changed = true }
        }
        return changed
    }

    private func loadInventoryItems() {
        let loaded = inventoryMirror.load()
        inventoryItems = loaded
        inventoryNameSet = Set(loaded.map { $0.name.nameKey })
    }
	
	func getItems() -> [KitchenItem] {
		return items
	}
	
	func getInventoryItems() -> [KitchenInventoryModel] {
		return inventoryItems
	}
	
	func addInventoryItem(_ item: KitchenInventoryModel) {
		guard !inventoryItems.contains(where: { $0.name.nameKey == item.name.nameKey }) else {
			HapticManager.shared.warning()
			logger.debug("⚠️ Duplicate item '\(item.name)' not added")
			return
		}
		
		if item.isExpired {
			logger.debug("⚠️ Cannot add item '\(item.name)' with past expiry date")
			HapticManager.shared.error()
			return
		}
		
		guard item.quantity > 0 else {
			logger.debug("⚠️ Cannot add item '\(item.name)' with zero or negative quantity")
			HapticManager.shared.error()
			return
		}
		
		var updatedItems = inventoryItems
		updatedItems.append(item)
		HapticManager.shared.medium()
		saveInventoryItems(updatedItems)
		NotificationManager.shared.scheduleExpiryNotification(for: item)
		logger.debug("✅ Added inventory item: '\(item.name)'")
	}
	
	func updateInventoryItem(_ item: KitchenInventoryModel) {
		if item.isExpired {
			logger.debug("⚠️ Cannot update item '\(item.name)' with past expiry date")
			HapticManager.shared.error()
			return
		}
		
		guard item.quantity > 0 else {
			logger.debug("⚠️ Cannot update item '\(item.name)' with zero or negative quantity")
			HapticManager.shared.error()
			return
		}
		
		var updatedItems = inventoryItems
		if let index = updatedItems.firstIndex(where: { $0.id == item.id }) {
			updatedItems[index] = item
			HapticManager.shared.light()
			saveInventoryItems(updatedItems)
			NotificationManager.shared.cancelExpiryNotification(for: item.id)
			NotificationManager.shared.scheduleExpiryNotification(for: item)
			logger.debug("✅ Updated inventory item: '\(item.name)'")
		}
	}
	
	func removeInventoryItem(_ item: KitchenInventoryModel) {
		var updatedItems = inventoryItems
		updatedItems.removeAll { $0.id == item.id }
		HapticManager.shared.light()
		saveInventoryItems(updatedItems)
		NotificationManager.shared.cancelExpiryNotification(for: item.id)
	}
	
	/// The cook's own use-by for an At home item (nil = "No date"), kept as an inventory row of the same name so it
	/// syncs, backs up and gets the evening-before reminder. Replaces any earlier row for that name and its reminder.
	func setUseBy(_ date: Date?, for item: KitchenItem) {
		let row = KitchenInventoryModel(
			name: item.name, category: .other, quantity: max(item.quantity, 1), unit: item.unit,
			// Never before the put-away date, or the row would read as an earlier purchase's (UseByDate.setRow).
			purchaseDate: max(Date(), item.dateAdded), expiryDate: date
		)
		let isReplaced = { (old: KitchenInventoryModel) in
			old.name.nameKey == item.name.nameKey && UseByDate.isDateOnly(old)
		}
		var updated = inventoryItems
		let replaced = updated.filter(isReplaced)
		updated.removeAll(where: isReplaced)
		updated.append(row)
		HapticManager.shared.light()
		saveInventoryItems(updated)
		for old in replaced { NotificationManager.shared.cancelExpiryNotification(for: old.id) }
		NotificationManager.shared.scheduleExpiryNotification(for: row)
	}

	/// A new date (or none) for a tracked inventory item.
	func setUseBy(_ date: Date?, forTracked item: KitchenInventoryModel) {
		guard let index = inventoryItems.firstIndex(where: { $0.id == item.id }) else { return }
		var updated = inventoryItems
		updated[index].expiryDate = date
		HapticManager.shared.light()
		saveInventoryItems(updated)
		NotificationManager.shared.cancelExpiryNotification(for: item.id)
		NotificationManager.shared.scheduleExpiryNotification(for: updated[index])
	}

	/// "Past its use-by — still good?": Still good gives it two more days, Used it and Bin it take it away.
	func answer(_ answer: UseByDate.PastAnswer, for row: UseByRow) {
		let newDate = answer.newDate(now: Date())
		switch row.subject {
		case .atHome(let item):
			if let newDate { setUseBy(newDate, for: item) } else { removeItem(item) }
		case .tracked(let item):
			if let newDate { setUseBy(newDate, forTracked: item) } else { removeInventoryItem(item) }
		}
	}

	/// One-time launch repair: an early build seeded four items with made-up dates that then read "Expired" forever.
	/// Every other date — restored, synced or set by the cook — is kept.
	func repairSampleUseByDatesIfNeeded() {
		guard !storage.bool(forKey: sampleDatesRepairKey) else { return }
		if let cleared = UseByDate.clearingSampleDates(inventoryItems) {
			let dated = Set(inventoryItems.filter { $0.expiryDate != nil }.map(\.id))
			saveInventoryItems(cleared)
			for item in cleared where item.expiryDate == nil && dated.contains(item.id) {
				NotificationManager.shared.cancelExpiryNotification(for: item.id)
			}
			logger.info("Cleared sample use-by dates")
		}
		storage.set(true, forKey: sampleDatesRepairKey)
	}

	/// A date set for an earlier purchase of these names no longer applies: bought again, or gone from At home. Rows
	/// the cook tracks with more than a date stay (`UseByDate.isDateOnly`).
	private func dropUseBy(named names: [String]) {
		let keys = Set(names.map(\.nameKey))
		let isDropped = { (row: KitchenInventoryModel) in keys.contains(row.name.nameKey) && UseByDate.isDateOnly(row) }
		let dropped = inventoryItems.filter(isDropped)
		guard !dropped.isEmpty else { return }
		saveInventoryItems(inventoryItems.filter { !isDropped($0) })
		for item in dropped { NotificationManager.shared.cancelExpiryNotification(for: item.id) }
	}

	func hasInventoryItem(_ name: String) -> Bool {
		inventoryNameSet.contains(name.nameKey)
	}
	
	func expiredItems() -> [KitchenInventoryModel] {
		inventoryItems.filter { $0.isExpired }
	}
	
	func expiringSoonItems() -> [KitchenInventoryModel] {
		inventoryItems.filter { $0.isExpiringSoon }
	}
	
	func lowStockItems() -> [KitchenInventoryModel] {
		inventoryItems.filter { $0.needsRestock }
	}
	
	func itemsByCategory() -> [(category: IngredientCategory, items: [KitchenInventoryModel])] {
		let categories = IngredientCategory.allCases
		return categories.compactMap { category in
			let categoryItems = inventoryItems.filter { $0.category == category }
			return categoryItems.isEmpty ? nil : (category, categoryItems)
		}
	}
	
	func itemsByStorageLocation() -> [(location: StorageLocation, items: [KitchenInventoryModel])] {
		let locations = StorageLocation.allCases
		return locations.compactMap { location in
			let locationItems = inventoryItems.filter { $0.storageLocation == location }
			return locationItems.isEmpty ? nil : (location, locationItems)
		}
	}
	
	private func migrateOldDataIfNeeded() {
		guard !storage.bool(forKey: migrationKey) else { return }
		
		let validFoods = Set(FoodsList.getAllFoods().map(\.nameKey))
		
		let oldCount = items.count
		let filteredItems = items.filter { item in
			validFoods.contains(item.name.nameKey)
		}
		
		let removedCount = oldCount - filteredItems.count
		if removedCount > 0 {
			logger.debug("🔄 Kitchen Migration: Removed \(removedCount) non-food items")
			saveItems(filteredItems)
		}
		
		storage.set(true, forKey: migrationKey)
	}
    
	/// Non-destructive restore: unions both `items` and `inventory` lists by id, without the name-dedupe or expiry/quantity validation that add methods apply.
	func merge(items incomingItems: [KitchenItem], inventory incomingInventory: [KitchenInventoryModel]) {
		saveItems(BackupMerge.merged(existing: items, incoming: incomingItems))
		saveInventoryItems(BackupMerge.merged(existing: inventoryItems, incoming: incomingInventory))
	}

	func addItem(name: String, category: String? = nil, quantity: Double = 1, unit: String = "item") {
		let trimmedName = name.trimmed
		guard !trimmedName.isEmpty else { return }
		guard quantity > 0 else { return }
		
		let detectedCategory = CategoryClassifier.normalizedCategory(category, for: trimmedName)
		let newItem = KitchenItem(
			name: trimmedName,
			category: detectedCategory,
			quantity: quantity,
			unit: unit
		)
        
		guard !hasItem(trimmedName) else {
			HapticManager.shared.warning()
			return
		}
        
		var updatedItems = items
		updatedItems.append(newItem)
		HapticManager.shared.medium()
		saveItems(updatedItems)
		dropUseBy(named: [trimmedName])
	}
    
	func removeItem(at index: Int) {
		guard index < items.count else { return }
		var updatedItems = items
		updatedItems.remove(at: index)
		HapticManager.shared.light()
		saveItems(updatedItems)
	}
    
	func removeItem(_ item: KitchenItem) {
		var updatedItems = items
		updatedItems.removeAll { $0.id == item.id }
		HapticManager.shared.light()
		saveItems(updatedItems)
		dropUseBy(named: [item.name])
	}
    
	func putAway(_ names: [String]) {
		let now = Date()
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
				updated.append(KitchenItem(name: trimmed, category: CategoryClassifier.normalizedCategory(nil, for: trimmed),
				                           dateAdded: now))
			}
		}
		guard updated != items else { return }
		saveItems(updated)
		dropUseBy(named: putAwayNames)
	}

	func stillHave(_ item: KitchenItem) {
		guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
		var updated = items
		updated[index].dateAdded = Date()
		saveItems(updated)
		// Counts as put away today, so an older set date (and its reminder) no longer applies.
		dropUseBy(named: [item.name])
	}

	/// Matches by `IngredientNormalizer.strictFoodKey`, as `hasItem` and `addItem` do: a ✓ on "Courgette" with
	/// "Zucchini" At home means a tap takes the Zucchini line out, with its set date. A line named exactly so goes
	/// first, so an older "Zucchini" + "Courgette" pair loses the line that was tapped.
	func toggleItem(_ name: String, category: String? = nil) {
		let key = IngredientNormalizer.strictFoodKey(name)
		if let index = items.firstIndex(where: { $0.name.nameKey == name.nameKey })
			?? items.firstIndex(where: { IngredientNormalizer.strictFoodKey($0.name) == key }) {
			let removed = items[index]
			var updatedItems = items
			updatedItems.remove(at: index)
			HapticManager.shared.light()
			saveItems(updatedItems)
			dropUseBy(named: [removed.name])
		} else {
			addItem(name: name, category: category)
		}
	}

	func updateQuantity(for item: KitchenItem, delta: Double) {
		guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
		let newQuantity = max(1, min(99, items[index].quantity + delta))
		guard newQuantity != items[index].quantity else { return }

		var updatedItems = items
		updatedItems[index].quantity = newQuantity
		HapticManager.shared.light()
		saveItems(updatedItems)
	}

	func updateCategory(for item: KitchenItem, category: String) {
		guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
		guard !category.isEmpty, items[index].category != category else { return }

		var updatedItems = items
		updatedItems[index].category = category
		HapticManager.shared.light()
		saveItems(updatedItems)
	}
    
	/// Same food by `IngredientNormalizer.strictFoodKey`: a UK/US name ("Courgette" / "Zucchini") counts as At home,
	/// different foods that share a word ("Dark" / "Light soy sauce") don't.
	func hasItem(_ name: String) -> Bool {
		itemNameSet.contains(IngredientNormalizer.strictFoodKey(name))
	}
    
	func clearAll() {
		HapticManager.shared.rigid()
		let names = items.map(\.name)
		saveItems([])
		dropUseBy(named: names)
	}
    
    // Returns the pre-computed cache — O(1); computing inline in body was O(K log K) per re-render.
	func groupedItems() -> [(category: String, items: [KitchenItem])] {
        groupedItemsCache
	}

    private func computeGroupedItems() -> [(category: String, items: [KitchenItem])] {
		let grouped = Dictionary(grouping: items) { $0.category }
		return grouped.keys.sorted().compactMap { category in
			guard let categoryItems = grouped[category], !categoryItems.isEmpty else { return nil }
			return (category, categoryItems.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending })
		}
	}
    
    private func saveItems(_ newItems: [KitchenItem]) {
        items = newItems
        itemNameSet = Set(newItems.map { IngredientNormalizer.strictFoodKey($0.name) })
        groupedItemsCache = computeGroupedItems()
        itemsMirror.save(newItems)
    }

	private func saveInventoryItems(_ newInventoryItems: [KitchenInventoryModel]) {
        inventoryItems = newInventoryItems
        inventoryNameSet = Set(newInventoryItems.map { $0.name.nameKey })
        inventoryMirror.save(newInventoryItems)
	}
}

struct KitchenItem: Identifiable, Codable, Equatable, Hashable {
	let id: UUID
	var name: String
	var category: String
	var quantity: Double
	var unit: String
	var dateAdded: Date

	enum CodingKeys: String, CodingKey {
		case id, name, category, quantity, unit, dateAdded
	}

	/// Same name is one item — the rule `addItem` refuses duplicates by, so two devices adding "Eggs" agree with it.
	var sameItemKey: String { name.nameKey }

	init(id: UUID = UUID(), name: String, category: String, quantity: Double = 1, unit: String = "item", dateAdded: Date = Date()) {
		self.id = id
		self.name = name
		self.category = category
		self.quantity = quantity
		self.unit = unit
		self.dateAdded = dateAdded
	}

	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		id = try container.decode(UUID.self, forKey: .id)
		name = try container.decode(String.self, forKey: .name)
		category = try container.decode(String.self, forKey: .category)
		quantity = try container.decodeIfPresent(Double.self, forKey: .quantity) ?? 1
		unit = try container.decodeIfPresent(String.self, forKey: .unit) ?? "item"
		// Fixed, not Date(): a blob from a build that didn't save it must decode the same every launch, or the kept
		// copy would never match the Core Data rows and they'd be rewritten on each launch.
		dateAdded = try container.decodeIfPresent(Date.self, forKey: .dateAdded) ?? Date(timeIntervalSinceReferenceDate: 0)
	}
}
