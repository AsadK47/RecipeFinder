import SwiftUI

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
    /// Brings iOS's pending use-by reminders in line with the dates here; run each time the app comes to the front.
    func catchUpReminders() async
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
