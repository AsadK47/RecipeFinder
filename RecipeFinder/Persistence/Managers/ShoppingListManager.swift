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
    /// False when the list is unchanged: its line already holds the most it can, or the name or amount is unusable.
    @discardableResult func addItem(name: String, quantity: Int, unit: String, category: String?) -> Bool
    /// One more of a food, added while the list shows `store` (nil: all): a line on screen takes it, else it gets
    /// a new one there; a hidden line stays as it is.
    /// False as `addItem`.
    @discardableResult func addItem(name: String, at store: String?) -> Bool
    /// `addItem`, but a food that's all ticked keeps its line and gets another one to buy: `quantity` is on top of what's
    /// bought. `store` is the one the list shows (nil: all), as for `addItem(name:at:)`. False as `addItem`.
    @discardableResult func topUp(name: String, quantity: Int, unit: String, at store: String?) -> Bool
    func updateCategory(at index: Int, category: String)
    @discardableResult func addStore(_ name: String) -> Bool
    @discardableResult func renameStore(_ store: String, to newName: String) -> StoreRenameResult
    func deleteStore(_ store: String)
    func setStore(_ store: String, assigned: Bool, forItemIDs ids: Set<UUID>)
    func updateQuantity(at index: Int, quantity: Int)
    func toggleItem(at index: Int)
    func toggleRecurring(at index: Int)
    func deleteItem(at index: Int)
    /// Clears these ticked items only (one-offs leave, staples untick) — a shop at one store leaves other stores' ticks.
    func clearChecked(ids: Set<UUID>)
    func clearAllItems()
}

extension ShoppingListManaging {
    /// Mirrors `addItem`'s default args (a protocol requirement can't carry them) so call sites keep writing `addItem(name:)`.
    @discardableResult func addItem(name: String) -> Bool {
        addItem(name: name, quantity: 1, unit: "", category: nil)
    }

    /// Bought = at home: these ticked one-offs move At home and leave the list; staples stay, unticked, for next time —
    /// so the plan's card doesn't ask for them again. Unticked ids are ignored.
    func putAway(_ ids: Set<UUID>, into kitchen: any KitchenInventoryManaging) {
        let bought = items.filter { ids.contains($0.id) && $0.isChecked }
        kitchen.putAway(ShoppingListModel.boughtToPutAway(bought))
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
                sameThing: .init(key: { AnyHashable($0.syncFoldKey) }, rank: { $0.id.uuidString }, fold: { $0.folding($1) })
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
            let normalized = CategoryClassifier.normalizedCategory(
                loaded[index].category, for: loaded[index].name, unit: loaded[index].unit)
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
        saveStores(ShoppingListModel.stores([], addingThoseOn: items))
    }

    private func saveStores(_ newStores: [String]) {
        stores = newStores
        storesMirror.save(newStores)
    }

    private func saveItems(_ newItems: [ShoppingListModel]) {
        items = newItems
        itemsMirror.save(newItems)
    }
    
    /// Non-destructive restore: unions incoming items by id, without the name-merge or re-classify that `addItem` applies.
    func merge(_ incoming: [ShoppingListModel]) {
        saveItems(BackupMerge.merged(existing: items, incoming: incoming))
        // Restored tags must exist as stores, or their filter chips would be missing.
        let merged = ShoppingListModel.stores(stores, addingThoseOn: items)
        if merged != stores { saveStores(merged) }
    }

    /// Adds a recipe's ingredients, merging duplicates by name, in the amounts the recipe page adds at its saved servings.
    /// Names stay as written but for a closing note ("Salt, to taste"), a pack ("bag of", `SoldInPacks`), a tin ("tin of", `SoldInTins.readingTin`), the size of a piece (`PieceSize`), a dried food (`SoldDried.nameOfOnlyFood`), a bunch of a fresh herb (`FreshHerb.name`), a jam the cook makes (`JarredPreserve.madeName`), fresh pasta (`NoLongerDry.freshPastaName`) and a size
    /// that doesn't matter (`withoutSize`), so one food is one line: the page's shorter buy names can drop a food ("Salt, garlic powder").
    /// A line that names several things to buy lists each, as on the page (`RecipeShoppingList.linesApart`).
    @discardableResult
    func addIngredients(from recipe: RecipeModel) -> RecipeShoppingList.AddResult {
        RecipeShoppingList.add([Self.groceryLines(of: recipe)], to: self).first ?? RecipeShoppingList.AddResult()
    }

    private static func groceryLines(of recipe: RecipeModel) -> [RecipeShoppingList.Line] {
        recipe.ingredients.filter { !$0.name.trimmed.isEmpty }.flatMap { saved -> [RecipeShoppingList.Line] in
            let ingredient = RecipeShoppingList.readingAsBought(saved)
            if let apart = RecipeShoppingList.linesApart(from: ingredient, scaleFactor: recipe.scaleFactor) { return apart }
            let amount = RecipeShoppingList.amount(of: ingredient, scaleFactor: recipe.scaleFactor)
            let plainName = IngredientNormalizer.normalize(ingredient.mainIngredientName)
            let name = SoldDried.nameOfOnlyFood(in: ingredient)
                ?? FreshHerb.name(of: ingredient)
                ?? JarredPreserve.madeName(of: ingredient, plainName: plainName)
                ?? NoLongerDry.freshPastaName(of: ingredient, plainName: plainName)
                ?? IngredientNormalizer.withoutSize(IngredientNameFormatter.withoutUseNotes(ingredient.name), count: ingredient.baseQuantity)
            return [.init(name: name, quantity: amount.quantity,
                          unit: amount.unit, isCupboardMeasure: amount.isCupboardMeasure,
                          namesItsKind: SpoonfulCover.namesItsKind(ingredient.name, unit: ingredient.unit, listedAs: name))]
        }
    }

    /// Adds ingredients from every recipe, merging duplicates by name across all so shared ingredients accumulate quantity.
    /// One result per recipe, in order.
    @discardableResult
    func addIngredients(from recipes: [RecipeModel]) -> [RecipeShoppingList.AddResult] {
        RecipeShoppingList.add(recipes.map { Self.groceryLines(of: $0) }, to: self)
    }

    @discardableResult
    func addItem(name: String, quantity: Int = 1, unit: String = "", category: String? = nil) -> Bool {
        add(name: name, quantity: quantity, unit: unit, category: category, keepingBought: false)
    }

    @discardableResult
    func addItem(name: String, at store: String?) -> Bool {
        add(name: name, quantity: 1, unit: "", category: nil, keepingBought: false, at: store)
    }

    @discardableResult
    func topUp(name: String, quantity: Int, unit: String, at store: String?) -> Bool {
        add(name: name, quantity: quantity, unit: unit, category: nil, keepingBought: true, at: store)
    }

    private func add(
        name: String, quantity: Int, unit: String, category: String?, keepingBought: Bool, at store: String? = nil
    ) -> Bool {
        let trimmedName = name.trimmed
        guard !trimmedName.isEmpty else {
            logger.error("❌ ShoppingListManager: Empty item name")
            return false
        }
        
        guard quantity > 0 else {
            logger.error("❌ ShoppingListManager: Invalid quantity for '\(trimmedName)'")
            HapticManager.shared.error()
            return false
        }
        
        guard quantity <= ShoppingListModel.maxQuantity(unit: unit) else {
            logger.error("❌ ShoppingListManager: Quantity too large for '\(trimmedName)'")
            HapticManager.shared.error()
            return false
        }
        
        let added = ShoppingListModel.adding(
            name: trimmedName, quantity: quantity, unit: unit.trimmed, category: category, keepingBought: keepingBought,
            at: store, to: items
        )
        guard added.items != items else {
            logger.info("ShoppingListManager: '\(trimmedName)' already holds the most a line can")
            return false
        }
        saveItems(added.items)
        guard added.isNew else {
            logger.debug("✅ ShoppingListManager: Updated existing item '\(trimmedName)'")
            HapticManager.shared.light()
            return true
        }
        logger.debug("✅ ShoppingListManager: Added '\(trimmedName)'. Total items: \(added.items.count)")
        HapticManager.shared.medium()
        badgeManager.unlockBadge(.shoppingExpert)
        return true
    }
    
    func updateCategory(at index: Int, category: String) {
        var items = self.items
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
        saveItems(ShoppingListModel.renamingStore(store, to: valid, in: items))
        return .renamed
    }

    /// Removes a store; its items stay on the list, untagged from it. The list is written (and synced) only when an item
    /// carried the store.
    func deleteStore(_ store: String) {
        saveStores(stores.filter { $0 != store })
        updateAisleOrder { $0.forgetShop(store) }
        guard items.contains(where: { $0.stores.contains(store) }) else { return }
        saveItems(ShoppingListModel.settingStore(store, assigned: false, on: Set(items.map(\.id)), in: items))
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
        saveItems(ShoppingListModel.settingStore(store, assigned: assigned, on: ids, in: items))
        HapticManager.shared.selection()
    }
    
    func toggleItem(at index: Int) {
        var items = self.items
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
        var items = self.items
        guard index < items.count else { return }
        guard quantity > 0, quantity <= ShoppingListModel.maxQuantity(unit: items[index].unit) else { 
            HapticManager.shared.error()
            return 
        }
        items[index].quantity = quantity
        HapticManager.shared.light()
        saveItems(items)
    }
    
    func deleteItem(at index: Int) {
        var items = self.items
        guard index < items.count else { return }
        items.remove(at: index)
        HapticManager.shared.delete()
        saveItems(items)
    }
    
    func clearChecked(ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        HapticManager.shared.celebrate()
        saveItems(ShoppingListModel.clearingTicked(ids, from: items))
    }

    func clearAllItems() {
        HapticManager.shared.rigid()
        // Staples survive a full clear, reset to unchecked.
        saveItems(ShoppingListModel.clearingAll(items))
    }

    func toggleRecurring(at index: Int) {
        var items = self.items
        guard index < items.count else { return }
        items[index].isRecurring.toggle()
        HapticManager.shared.selection()
        saveItems(items)
    }
}
