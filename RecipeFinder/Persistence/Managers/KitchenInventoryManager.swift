import SwiftUI

private let logger = AppLogger.logger(category: "KitchenInventory")

@MainActor
@Observable
final class KitchenInventoryManager: KitchenInventoryManaging {
	static let shared = launched(storage: .shared, kitchenStore: CoreDataKitchenStore(persistence: .shared))
    
	static let itemsBlobKey = Constants.UserDefaultsKeys.kitchenItems
	static let inventoryBlobKey = "kitchenInventoryItems"
	private let migrationKey = "kitchenItemsMigrationCompleted_v1"
	private let sampleDatesRepairKey = "kitchenSampleUseByDatesCleared_v1"
    @ObservationIgnored private let storage: LocalStore
    @ObservationIgnored private let injectedNotifications: NotificationManager?
    /// `.shared` is read on first use, not in `init`: building it makes it the center's delegate, and a tap that
    /// launched the app must not be delivered before ContentView listens.
    private var notifications: NotificationManager { injectedNotifications ?? .shared }
    /// Items and inventory live in Core Data rows; the old `LocalStore` blobs are kept current for one release.
    @ObservationIgnored private let itemsMirror: MirroredSnapshot<KitchenItem>
    @ObservationIgnored private let inventoryMirror: MirroredSnapshot<KitchenInventoryModel>

    private(set) var items: [KitchenItem] = []
    private(set) var inventoryItems: [KitchenInventoryModel] = []
    // O(1) same-food lookups (`IngredientNormalizer.strictFoodKey`), kept in sync with items on every save/load. Observed (not @ObservationIgnored): views call
    // hasItem() in body, and an ignored set meant a removal never redrew the row that showed the item as stocked.
    private var itemNameSet: Set<String> = []
    // Pre-grouped and sorted once per save/load; reading it in body is O(1).
    private(set) var groupedItemsCache: [(category: String, items: [KitchenItem])] = []

    /// The manager as the app opens it: the stored kitchen, then the one-time launch passes.
    static func launched(
        storage: LocalStore, kitchenStore: any KitchenStoring, notifications: NotificationManager? = nil
    ) -> KitchenInventoryManager {
        let manager = KitchenInventoryManager(storage: storage, kitchenStore: kitchenStore, notifications: notifications)
        manager.migrateOldDataIfNeeded()
        manager.repairSampleUseByDatesIfNeeded()
        return manager
    }

    /// `notifications`: tests pass one on a fake center; nil is the app's own.
    init(storage: LocalStore, kitchenStore: any KitchenStoring, notifications: NotificationManager? = nil) {
        self.storage = storage
        self.injectedNotifications = notifications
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
        let before = remindedRows
        loadItems()
        loadInventoryItems()
        reconcileReminders(from: before)
    }

    /// The rows whose use-by counts, so the ones a reminder may be set for. Two devices can leave two rows with one id, and
    /// a reminder's identifier is the row's id, so the first one sets it (as in `SyncMerge`).
    private var remindedRows: [KitchenInventoryModel] {
        var seen = Set<UUID>()
        return UseByDate.withoutReplacedDates(inventoryItems, items: items).filter { seen.insert($0.id).inserted }
    }

    /// After a reload (iCloud brought another device's edits), a date that no longer counts loses its reminder here, and
    /// a new or changed one gets its own.
    private func reconcileReminders(from before: [KitchenInventoryModel]) {
        let after = remindedRows
        let stillCounting = Set(after.map(\.id))
        for row in before where row.expiryDate != nil && !stillCounting.contains(row.id) {
            notifications.cancelExpiryNotification(for: row.id)
        }
        let previous = Dictionary(before.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for row in after {
            let old = previous[row.id]
            // The name is in the reminder's text; nothing else a row holds is.
            let isRenamed = row.expiryDate != nil && row.name != old?.name
            guard row.expiryDate != old?.expiryDate || isRenamed else { continue }
            notifications.syncExpiryNotification(for: row)
        }
    }

    /// `reload` compares the rows before and after, so it can't see a reminder that was missed: an edit synced as the app
    /// closed, or a date that came before notifications were allowed. This asks iOS what it holds instead.
    func catchUpReminders() async {
        switch await notifications.authorizationStatus() {
        case .denied, .notDetermined: return
        default: break
        }
        let pending = await notifications.pendingNotifications()
        // Read after the waits, so an edit made meanwhile counts. A list that couldn't be read is no empty kitchen.
        guard !itemsMirror.isUnreadable, !inventoryMirror.isUnreadable else { return }
        let reminded = remindedRows
        // At home still shows a replaced date as its own row, where the cook can set one that rings.
        let shownBeside = Set(inventoryItems.filter { $0.expiryDate != nil }.map(\.id)).subtracting(reminded.map(\.id))
        notifications.matchExpiryNotifications(to: reminded, leftAlone: shownBeside, pending: pending)
    }

    /// Erase & Reset: removes every kitchen and inventory item. If the store can't delete now, the next launch
    /// finishes it.
    func removeAllKitchenData() {
        // Cancelled first: an expiry reminder outliving its item would fire for something no longer in the kitchen.
        for item in inventoryItems { notifications.cancelExpiryNotification(for: item.id) }
        itemsMirror.removeAll()
        inventoryMirror.removeAll()
        reload()
    }

    private func loadItems() {
        let stored = itemsMirror.load()
        // One-time migration: items saved under catalog/legacy category names were split into parallel groups.
        let loaded = KitchenItem.refiled(stored)
        items = loaded
        itemNameSet = Set(loaded.map { IngredientNormalizer.strictFoodKey($0.name) })
        groupedItemsCache = KitchenItem.grouped(items)
        if loaded.map(\.category) != stored.map(\.category) { itemsMirror.save(loaded) }
    }
    
    private func loadInventoryItems() {
        inventoryItems = inventoryMirror.load()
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
		notifications.scheduleExpiryNotification(for: item)
		logger.debug("✅ Added inventory item: '\(item.name)'")
	}
	
	func removeInventoryItem(_ item: KitchenInventoryModel) {
		var updatedItems = inventoryItems
		updatedItems.removeAll { $0.id == item.id }
		HapticManager.shared.light()
		saveInventoryItems(updatedItems)
		notifications.cancelExpiryNotification(for: item.id)
	}
	
	/// The cook's own use-by for an At home item (nil = "No date"), kept as an inventory row of the same name so it
	/// syncs, backs up and gets the evening-before reminder. Replaces any earlier row for that name and its reminder.
	func setUseBy(_ date: Date?, for item: KitchenItem) {
		let result = UseByDate.setting(date, for: item, in: inventoryItems, now: Date())
		HapticManager.shared.light()
		saveInventoryItems(result.inventory)
		for old in result.replaced { notifications.cancelExpiryNotification(for: old.id) }
		notifications.scheduleExpiryNotification(for: result.row)
	}

	/// A new date (or none) for a tracked inventory item.
	func setUseBy(_ date: Date?, forTracked item: KitchenInventoryModel) {
		guard let index = inventoryItems.firstIndex(where: { $0.id == item.id }) else { return }
		var updated = inventoryItems
		updated[index].expiryDate = date
		HapticManager.shared.light()
		saveInventoryItems(updated)
		notifications.cancelExpiryNotification(for: item.id)
		notifications.scheduleExpiryNotification(for: updated[index])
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
				notifications.cancelExpiryNotification(for: item.id)
			}
			logger.info("Cleared sample use-by dates")
		}
		storage.set(true, forKey: sampleDatesRepairKey)
	}

	/// A date set for an earlier purchase of these names no longer applies: bought again, or gone from At home. Rows
	/// the cook tracks with more than a date stay (`UseByDate.isDateOnly`).
	private func dropUseBy(named names: [String]) {
		let result = UseByDate.dropping(names, from: inventoryItems)
		guard !result.dropped.isEmpty else { return }
		saveInventoryItems(result.inventory)
		for item in result.dropped { notifications.cancelExpiryNotification(for: item.id) }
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
		// Rows the backup shares with this device are scheduled too, from the date kept here: restoring again gives back a
		// reminder that was lost, and the same identifier never rings twice.
		let restored = Set(incomingInventory.map(\.id))
		notifications.scheduleExpiryNotifications(for: remindedRows.filter { restored.contains($0.id) })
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
    
	func removeItem(_ item: KitchenItem) {
		var updatedItems = items
		updatedItems.removeAll { $0.id == item.id }
		HapticManager.shared.light()
		saveItems(updatedItems)
		dropUseBy(named: [item.name])
	}
    
	func putAway(_ names: [String]) {
		let result = KitchenItem.puttingAway(names, into: items, now: Date())
		guard result.items != items else { return }
		saveItems(result.items)
		dropUseBy(named: result.names)
	}

	func stillHave(_ item: KitchenItem) {
		guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
		var updated = items
		updated[index].dateAdded = Date()
		saveItems(updated)
		// Counts as put away today, so an older set date (and its reminder) no longer applies.
		dropUseBy(named: [item.name])
	}

	/// Takes the food out if it's At home under this or its UK/US name (`KitchenItem.index(of:in:)`), with its set
	/// date; adds it if not.
	func toggleItem(_ name: String, category: String? = nil) {
		if let index = KitchenItem.index(of: name, in: items) {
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
		let newQuantity = max(1, min(KitchenItem.maxQuantity, items[index].quantity + delta))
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

    private func saveItems(_ newItems: [KitchenItem]) {
        items = newItems
        itemNameSet = Set(newItems.map { IngredientNormalizer.strictFoodKey($0.name) })
        groupedItemsCache = KitchenItem.grouped(items)
        itemsMirror.save(newItems)
    }

	private func saveInventoryItems(_ newInventoryItems: [KitchenInventoryModel]) {
        inventoryItems = newInventoryItems
        inventoryMirror.save(newInventoryItems)
	}
}
