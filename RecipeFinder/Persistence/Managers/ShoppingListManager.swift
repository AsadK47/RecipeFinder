import SwiftUI

private let logger = AppLogger.logger(category: "ShoppingList")

/// Behavioural seam so views depend on this protocol, not the `ShoppingListManager` singleton, and tests can inject a fake.
@MainActor
protocol ShoppingListManaging: AnyObject, Observable {
    var items: [ShoppingListModel] { get }
    /// The user's own stores, in the order they added them.
    var stores: [String] { get }
    /// The aisle order learned from shop-mode ticks, per store.
    var aisleOrder: AisleOrder { get }
    /// Learns from one shop-mode trip's ticks, in the order they happened.
    func learnAisleOrder(from ticks: [ShopTick], store: String?)
    func addItem(name: String, quantity: Int, unit: String, category: String?)
    func updateCategory(at index: Int, category: String)
    @discardableResult func addStore(_ name: String) -> Bool
    @discardableResult func renameStore(_ store: String, to newName: String) -> StoreRenameResult
    func deleteStore(_ store: String)
    func setStore(_ store: String, assigned: Bool, forItemIDs ids: Set<UUID>)
    func updateQuantity(at index: Int, quantity: Int)
    func toggleItem(at index: Int)
    func toggleRecurring(at index: Int)
    func deleteItem(at index: Int)
    func clearCheckedItems()
    /// Clears these ticked items only (one-offs leave, staples untick) — a shop at one store leaves other stores' ticks.
    func clearChecked(ids: Set<UUID>)
    func clearAllItems()
}

extension ShoppingListManaging {
    /// Mirrors `addItem`'s default args (a protocol requirement can't carry them) so call sites keep writing `addItem(name:)`.
    func addItem(name: String) { addItem(name: name, quantity: 1, unit: "", category: nil) }

    /// Bought = at home: these ticked one-offs move At home and leave the list; staples stay, unticked, for next time —
    /// so the plan's card doesn't ask for them again. Unticked ids are ignored.
    func putAway(_ ids: Set<UUID>, into kitchen: any KitchenInventoryManaging) {
        let bought = items.filter { ids.contains($0.id) && $0.isChecked }
        kitchen.putAway(ShoppingListManager.boughtToPutAway(bought))
        clearChecked(ids: Set(bought.map(\.id)))
    }
}

private struct ShoppingListManagingKey: EnvironmentKey {
    // SwiftUI reads environment defaults on the main actor, so assuming main-actor isolation is safe.
    static var defaultValue: any ShoppingListManaging {
        MainActor.assumeIsolated { ShoppingListManager.shared }
    }
}

extension EnvironmentValues {
    /// Injected shopping list; defaults to the shared singleton, override with `.environment(\.shopping, fake)` in tests/previews.
    var shopping: any ShoppingListManaging {
        get { self[ShoppingListManagingKey.self] }
        set { self[ShoppingListManagingKey.self] = newValue }
    }
}

@MainActor
@Observable
final class ShoppingListManager: ShoppingListManaging {
    static let shared = ShoppingListManager()

    static let itemsBlobKey = Constants.UserDefaultsKeys.shoppingListItems
    static let storesBlobKey = Constants.UserDefaultsKeys.groceryStores

    /// Items and grocery stores live in Core Data rows; the old `LocalStore` blobs are kept current for one release.
    @ObservationIgnored private let itemsMirror: MirroredSnapshot<ShoppingListModel>
    @ObservationIgnored private let storesMirror: MirroredSnapshot<String>
    @ObservationIgnored private let storage: LocalStore
    @ObservationIgnored private let badgeManager: BadgeManager

    private(set) var items: [ShoppingListModel] = []
    private(set) var stores: [String] = []
    private(set) var aisleOrder = AisleOrder()

    private convenience init() {
        self.init(storage: .shared, shoppingListStore: CoreDataShoppingListStore(persistence: .shared), badgeManager: .shared)
    }

    init(storage: LocalStore, shoppingListStore: any ShoppingListStoring, badgeManager: BadgeManager = .shared) {
        self.storage = storage
        self.badgeManager = badgeManager
        self.itemsMirror = MirroredSnapshot(
            blobKey: Self.itemsBlobKey, storage: storage,
            fetch: { try shoppingListStore.fetchItems() },
            replace: { try shoppingListStore.replaceItems(with: $0) },
            sync: .iCloudRules(
                storage: storage,
                store: shoppingListStore,
                id: { $0.id },
                sameThing: .init(key: { AnyHashable($0.sameItemKey) }, rank: { $0.id.uuidString }, fold: { $0.folding($1) })
            )
        )
        self.storesMirror = MirroredSnapshot(
            blobKey: Self.storesBlobKey, storage: storage,
            fetch: { try shoppingListStore.fetchStores() },
            replace: { try shoppingListStore.replaceStores(with: $0) },
            sync: .iCloudRules(storage: storage, store: shoppingListStore, id: { $0 })
        )
        aisleOrder = AisleOrder.load(from: storage)
        loadItems()
    }

    func reload() {
        loadItems()
    }

    /// Erase & Reset: removes every item and grocery store. If the store can't delete now, the next launch finishes it.
    func removeAllShoppingData() {
        itemsMirror.removeAll()
        storesMirror.removeAll()
        storage.set(nil as Data?, forKey: AisleOrder.storageKey)
        aisleOrder = AisleOrder()
        loadItems()
    }

    private func loadItems() {
        var loaded = itemsMirror.load()
        // One-time migration: items saved under catalog/legacy category names were split into parallel groups.
        var changed = false
        for index in loaded.indices {
            let normalized = CategoryClassifier.normalizedCategory(loaded[index].category, for: loaded[index].name)
            if normalized != loaded[index].category { loaded[index].category = normalized; changed = true }
        }
        items = loaded
        if changed { itemsMirror.save(loaded) }
        loadStores()
    }

    /// First run after stores became user-defined: seed the list from tags items already carry, so nothing disappears.
    private func loadStores() {
        // Checked before loading: an empty list the user saved is kept; a missing or unreadable one is seeded.
        let neverSaved = storage.decodable([String].self, forKey: Self.storesBlobKey) == nil
        let saved = storesMirror.load()
        guard saved.isEmpty, neverSaved else {
            stores = saved
            updateAisleOrder { $0.keepShops(saved) }
            return
        }
        var seeded: [String] = []
        for store in items.flatMap(\.stores) where !seeded.contains(store) {
            seeded.append(store)
        }
        saveStores(seeded)
    }

    private func saveStores(_ newStores: [String]) {
        stores = newStores
        storesMirror.save(newStores)
    }
    
    func getItems() -> [ShoppingListModel] {
        return items
    }
    
    private func saveItems(_ newItems: [ShoppingListModel]) {
        items = newItems
        itemsMirror.save(newItems)
    }
    
    /// Non-destructive restore: unions incoming items by id, without the name-merge or re-classify that `addItem` applies.
    func merge(_ incoming: [ShoppingListModel]) {
        saveItems(BackupMerge.merged(existing: items, incoming: incoming))
        // Restored tags must exist as stores, or their filter chips would be missing.
        var merged = stores
        for store in items.flatMap(\.stores) where !merged.contains(store) {
            merged.append(store)
        }
        if merged != stores { saveStores(merged) }
    }

    /// Adds a recipe's ingredients, merging duplicates by name; fractional quantities round to nearest whole (min 1).
    func addIngredients(from recipe: RecipeModel) {
        for ingredient in recipe.ingredients {
            let qty = max(1, Int(round(ingredient.baseQuantity)))
            addItem(name: ingredient.name, quantity: qty, unit: ingredient.unit, category: nil)
        }
    }

    /// Adds ingredients from every recipe, merging duplicates by name across all so shared ingredients accumulate quantity.
    func addIngredients(from recipes: [RecipeModel]) {
        for recipe in recipes {
            addIngredients(from: recipe)
        }
    }

    func addItem(name: String, quantity: Int = 1, unit: String = "", category: String? = nil) {
        var items = getItems()
        let trimmedName = name.trimmed
        let trimmedUnit = unit.trimmed
        guard !trimmedName.isEmpty else {
            logger.error("❌ ShoppingListManager: Empty item name")
            return
        }
        
        guard quantity > 0 else {
            logger.error("❌ ShoppingListManager: Invalid quantity for '\(trimmedName)'")
            HapticManager.shared.error()
            return
        }
        
        guard quantity <= ShoppingListModel.maxQuantity else {
            logger.error("❌ ShoppingListManager: Quantity too large for '\(trimmedName)'")
            HapticManager.shared.error()
            return
        }
        
        // Merge only when food AND unit match — summing across units ("200 g" + "2 cups") would be meaningless, so differing units stay as separate lines.
        // Same key as Groceries' ✓ (`strictFoodKey`), so "Courgette" tops up a listed "Zucchini" the ✓ calls added.
        let foodKey = IngredientNormalizer.strictFoodKey(trimmedName)
        if let existingIndex = items.firstIndex(where: {
            IngredientNormalizer.strictFoodKey($0.name) == foodKey
                && UnitConversion.canonicalUnit($0.unit) == UnitConversion.canonicalUnit(trimmedUnit)
        }) {
            logger.debug("✅ ShoppingListManager: Updating existing item '\(trimmedName)'")
            if items[existingIndex].isChecked {
                // A ticked line is already bought: what's added now is to buy, so it starts a fresh unticked amount.
                items[existingIndex].isChecked = false
                items[existingIndex].isCompleted = false
                items[existingIndex].quantity = quantity
            } else {
                items[existingIndex].quantity = min(items[existingIndex].quantity + quantity, ShoppingListModel.maxQuantity)
            }
            saveItems(items)
            HapticManager.shared.light()
            return
        }
        
        let detectedCategory = CategoryClassifier.normalizedCategory(category, for: trimmedName)
        let newItem = ShoppingListModel(name: trimmedName, quantity: quantity, unit: trimmedUnit, category: detectedCategory)
        items.append(newItem)
        logger.debug("✅ ShoppingListManager: Added '\(trimmedName)' in category '\(detectedCategory)'. Total items: \(items.count)")
        saveItems(items)
        HapticManager.shared.medium()
        badgeManager.unlockBadge(.shoppingExpert)
    }
    
    func updateCategory(at index: Int, category: String) {
        var items = getItems()
        guard index < items.count else { return }
        items[index].category = category
        saveItems(items)
    }
    
    /// Adds a store; false (nothing saved) when the name is blank or already used.
    @discardableResult
    func addStore(_ name: String) -> Bool {
        guard let valid = GroceryStoreNames.validated(name, existing: stores) else { return false }
        saveStores(stores + [valid])
        return true
    }

    /// Renames a store and every item tagged with it; anything but `.renamed` saved nothing.
    @discardableResult
    func renameStore(_ store: String, to newName: String) -> StoreRenameResult {
        guard let index = stores.firstIndex(of: store) else { return .storeGone }
        guard let valid = GroceryStoreNames.validated(newName, existing: stores.filter { $0 != store }) else {
            return newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .blankName : .nameTaken
        }
        var renamed = stores
        renamed[index] = valid
        saveStores(renamed)
        updateAisleOrder { $0.renameShop(store, to: valid) }
        saveItems(items.map { item in
            var updated = item
            updated.stores = item.stores.map { $0 == store ? valid : $0 }
            return updated
        })
        return .renamed
    }

    /// Removes a store; its items stay on the list, untagged from it. The list is written (and synced) only when an item
    /// carried the store.
    func deleteStore(_ store: String) {
        saveStores(stores.filter { $0 != store })
        updateAisleOrder { $0.forgetShop(store) }
        guard items.contains(where: { $0.stores.contains(store) }) else { return }
        saveItems(items.map { item in
            var updated = item
            updated.stores.removeAll { $0 == store }
            return updated
        })
    }

    func learnAisleOrder(from ticks: [ShopTick], store: String?) {
        updateAisleOrder { $0.learn(from: ticks, at: store) }
    }

    /// Saves the learned aisle order only when the change did something.
    private func updateAisleOrder(_ change: (inout AisleOrder) -> Void) {
        var updated = aisleOrder
        change(&updated)
        guard updated != aisleOrder else { return }
        aisleOrder = updated
        updated.save(to: storage)
    }

    /// Tags (or untags) every item in `ids` with `store` in one save.
    func setStore(_ store: String, assigned: Bool, forItemIDs ids: Set<UUID>) {
        saveItems(items.map { item in
            guard ids.contains(item.id) else { return item }
            var updated = item
            updated.stores.removeAll { $0 == store }
            if assigned { updated.stores.append(store) }
            return updated
        })
        HapticManager.shared.selection()
    }
    
    func updateName(at index: Int, name: String) {
        var items = getItems()
        guard index < items.count else { return }
        let trimmedName = name.trimmed
        guard !trimmedName.isEmpty else { return }
        
        items[index].name = trimmedName
        saveItems(items)
    }
    
    func toggleItem(at index: Int) {
        var items = getItems()
        guard index < items.count else { return }
        items[index].isChecked.toggle()
        
        if items[index].isChecked {
            HapticManager.shared.success()
        } else {
            HapticManager.shared.light()
        }
        
        saveItems(items)
    }
    
    func updateQuantity(at index: Int, quantity: Int) {
        var items = getItems()
        guard index < items.count else { return }
        guard quantity > 0, quantity <= ShoppingListModel.maxQuantity else { 
            HapticManager.shared.error()
            return 
        }
        items[index].quantity = quantity
        HapticManager.shared.light()
        saveItems(items)
    }
    
    func deleteItem(at index: Int) {
        var items = getItems()
        guard index < items.count else { return }
        items.remove(at: index)
        HapticManager.shared.delete()
        saveItems(items)
    }
    
    /// What *Put away* moves At home: ticked one-off items (staples stay on the list for next time).
    nonisolated static func boughtToPutAway(_ items: [ShoppingListModel]) -> [String] {
        items.filter { $0.isChecked && !$0.isRecurring }.map(\.name)
    }

    func clearCheckedItems() {
        clearChecked(ids: Set(getItems().filter(\.isChecked).map(\.id)))
    }

    func clearChecked(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        let items = getItems().compactMap { item -> ShoppingListModel? in
            guard item.isChecked, ids.contains(item.id) else { return item }
            // Staples are unchecked and kept; one-time items are removed.
            if item.isRecurring { var u = item; u.isChecked = false; return u }
            return nil
        }
        HapticManager.shared.celebrate()
        saveItems(items)
    }

    func clearAllItems() {
        // Staples survive a full clear, reset to unchecked.
        let items = getItems().compactMap { item -> ShoppingListModel? in
            guard item.isRecurring else { return nil }
            var u = item; u.isChecked = false; return u
        }
        HapticManager.shared.rigid()
        saveItems(items)
    }

    func toggleRecurring(at index: Int) {
        var items = getItems()
        guard index < items.count else { return }
        items[index].isRecurring.toggle()
        HapticManager.shared.selection()
        saveItems(items)
    }
    
    func groupedItems() -> [(category: String, items: [ShoppingListModel])] {
        let items = getItems()
        return Dictionary(grouping: items, by: { $0.category })
            .map { (category: $0.key, items: $0.value) }
            .sorted { $0.category < $1.category }
    }
    
    func uncheckedCount() -> Int {
        getItems().filter { !$0.isChecked }.count
    }
    
    func checkedCount() -> Int {
        getItems().filter { $0.isChecked }.count
    }
}
