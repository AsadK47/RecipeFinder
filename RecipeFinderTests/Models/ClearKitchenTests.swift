import Foundation
import Testing
@testable import RecipeFinder

/// Groceries › At home › ⋯ › Clear kitchen, when a set use-by has no food beside it: one phone clears the kitchen while
/// another, offline, sets a date, so the date syncs in after its food has gone and stays in "Use soon".
@Suite("Clear kitchen")
@MainActor
struct ClearKitchenTests {
    private static func inDays(_ days: Int) -> Date { Date(timeIntervalSinceNow: Double(days) * 86_400) }

    private static func date(_ name: String, inDays days: Int?, notes: String? = nil) -> KitchenInventoryModel {
        KitchenInventoryModel(name: name, category: .other, quantity: 1, unit: "", expiryDate: days.map(inDays), notes: notes)
    }

    private func makeKitchen(
        _ items: [KitchenItem] = [], inventory: [KitchenInventoryModel], center: FakeNotificationCenter = .init()
    ) throws -> (KitchenInventoryManager, InMemoryKitchenStore) {
        let store = InMemoryKitchenStore(items, inventory: inventory)
        return (TestManagers.kitchen(storage: try TestFixtures.storage(), kitchenStore: store, center: center), store)
    }

    @Test("Takes a date whose food has already gone, with its reminder")
    func takesADateWithNoFood() throws {
        let cream = Self.date("Cream", inDays: 1)
        let center = FakeNotificationCenter()
        let (kitchen, store) = try makeKitchen(
            [KitchenItem(name: "Milk", category: "Dairy & Eggs")], inventory: [cream], center: center
        )

        kitchen.clearAll()

        #expect(kitchen.items.isEmpty)
        #expect(kitchen.inventoryItems.isEmpty)
        #expect(store.inventory.isEmpty)
        #expect(center.removed.contains(NotificationManager.expiryIdentifier(for: cream.id)))
    }

    @Test("Takes dates when no food is left at all")
    func takesDatesWithNoFoodLeft() throws {
        let (kitchen, _) = try makeKitchen(inventory: [Self.date("Cream", inDays: 1), Self.date("Ham", inDays: -2)])

        kitchen.clearAll()

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Keeps a row the cook tracks with a note, and its reminder")
    func keepsATrackedRow() throws {
        let tracked = Self.date("Milk", inDays: 1, notes: "Oat for Sam")
        let center = FakeNotificationCenter()
        let (kitchen, _) = try makeKitchen(
            [KitchenItem(name: "Milk", category: "Dairy & Eggs")],
            inventory: [tracked, Self.date("Cream", inDays: 1)], center: center
        )

        kitchen.clearAll()

        #expect(kitchen.inventoryItems.map(\.id) == [tracked.id])
        #expect(!center.removed.contains(NotificationManager.expiryIdentifier(for: tracked.id)))
    }

    @Test("Is offered for a date in Use soon with no food left", arguments: [1, 0, -2])
    func offeredForADateWithNoFood(days: Int) {
        #expect(UseByDate.offersClear(items: [], inventory: [Self.date("Cream", inDays: days)], now: Date()))
    }

    @Test("Is offered while there's any food")
    func offeredForFood() {
        let milk = KitchenItem(name: "Milk", category: "Dairy & Eggs")
        #expect(UseByDate.offersClear(items: [milk], inventory: [], now: Date()))
    }

    @Test("Isn't offered when it would take nothing off the screen")
    func notOfferedForNothing() {
        #expect(!UseByDate.offersClear(items: [], inventory: [], now: Date()))
        // Not on screen: too far off for Use soon, and no date at all.
        let unseen = [Self.date("Cream", inDays: 40), Self.date("Ham", inDays: nil)]
        #expect(!UseByDate.offersClear(items: [], inventory: unseen, now: Date()))
        // On screen, but it stays: the cook tracks it with a note.
        let tracked = Self.date("Milk", inDays: 1, notes: "Oat for Sam")
        #expect(!UseByDate.offersClear(items: [], inventory: [tracked], now: Date()))
    }
}
