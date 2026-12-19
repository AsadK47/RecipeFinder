import Testing
import Foundation
@testable import RecipeFinder

// Design pass (5) Expiry: the cook's own use-by lives as an inventory row named like the At home item, so it syncs,
// backs up and drives reminders. Dates here are today or none, so no reminder is ever scheduled (the evening before
// has passed).
@Suite("Kitchen use-by")
@MainActor
struct KitchenUseByTests {

    private func makeKitchen(
        _ items: [KitchenItem] = [], inventory: [KitchenInventoryModel] = []
    ) throws -> (KitchenInventoryManager, LocalStore, InMemoryKitchenStore) {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let store = InMemoryKitchenStore(items, inventory: inventory)
        return (KitchenInventoryManager(storage: storage, kitchenStore: store), storage, store)
    }

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var lastWeek: Date { Date(timeIntervalSinceNow: -7 * 86_400) }

    @Test("Setting a date keeps it as the item's use-by, not an estimate")
    func setDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)

        kitchen.setUseBy(today, for: item)

        #expect(UseByDate.useBy(for: item, inventory: kitchen.inventoryItems) == UseBy(day: today, isEstimate: false))
        #expect(kitchen.inventoryItems.count == 1)
    }

    @Test("A set date counts for an item put away later on another device's clock")
    func setDateBeatsAFutureDateAdded() throws {
        let ahead = Date(timeIntervalSinceNow: 3_600)
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat", dateAdded: ahead)])
        let item = try #require(kitchen.items.first)

        kitchen.setUseBy(nil, for: item)

        #expect(UseByDate.useBy(for: item, inventory: kitchen.inventoryItems) == nil)
    }

    @Test("Setting again replaces the earlier date rather than adding a second")
    func setReplaces() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)

        kitchen.setUseBy(today, for: item)
        kitchen.setUseBy(nil, for: item)

        #expect(kitchen.inventoryItems.count == 1)
        #expect(UseByDate.useBy(for: item, inventory: kitchen.inventoryItems) == nil)
    }

    @Test("No date on a tracked item clears its date")
    func trackedNoDate() throws {
        let cream = KitchenInventoryModel(name: "Cream", category: .dairy, quantity: 1, unit: "", expiryDate: today)
        let (kitchen, _, _) = try makeKitchen(inventory: [cream])

        kitchen.setUseBy(nil, forTracked: cream)

        #expect(kitchen.inventoryItems.map(\.id) == [cream.id])
        #expect(kitchen.inventoryItems.first?.expiryDate == nil)
    }

    @Test("Used it takes the At home item and its date away")
    func usedItRemoves() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat", dateAdded: lastWeek)])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(today, for: item)
        let row = try #require(UseByDate.rows(items: kitchen.items, inventory: kitchen.inventoryItems, now: Date()).first)

        kitchen.answer(.usedIt, for: row)

        #expect(kitchen.items.isEmpty)
        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Bin it takes a tracked item away")
    func binItRemovesTracked() throws {
        let cream = KitchenInventoryModel(name: "Cream", category: .dairy, quantity: 1, unit: "", expiryDate: today)
        let (kitchen, _, _) = try makeKitchen(inventory: [cream])
        let row = try #require(UseByDate.rows(items: [], inventory: kitchen.inventoryItems, now: Date()).first)

        kitchen.answer(.binIt, for: row)

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Buying it again drops the old date, so the new purchase is estimated afresh")
    func putAwayDropsOldDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat", dateAdded: lastWeek)])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(nil, for: item)

        kitchen.putAway(["chicken"])

        #expect(kitchen.inventoryItems.isEmpty)
        let bought = try #require(kitchen.items.first)
        #expect(UseByDate.useBy(for: bought, inventory: kitchen.inventoryItems)?.isEstimate == true)
    }

    @Test("Still have it drops an older set date, so the estimate starts again")
    func stillHaveDropsDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat", dateAdded: lastWeek)])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(today, for: item)

        kitchen.stillHave(item)

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Adding an item again drops a date left from an earlier one")
    func addItemDropsOldDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(nil, for: item)
        kitchen.toggleItem("Chicken", category: nil)
        #expect(kitchen.inventoryItems.isEmpty)

        kitchen.merge(items: [], inventory: [KitchenInventoryModel(name: "chicken", category: .other, quantity: 1, unit: "")])
        kitchen.addItem(name: "Chicken")

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Taking a food out under its other name drops its set date")
    func toggleOtherNameDropsDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Zucchini", category: "Vegetables")])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(today, for: item)

        kitchen.toggleItem("Courgette", category: nil)

        #expect(kitchen.items.isEmpty)
        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Putting a food away under its other name drops its set date")
    func putAwayOtherNameDropsDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Zucchini", category: "Vegetables", dateAdded: lastWeek)])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(today, for: item)

        kitchen.putAway(["Courgette"])

        #expect(kitchen.items.map(\.name) == ["Zucchini"])
        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("Clear all drops the set dates of what was At home")
    func clearAllDropsDates() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(nil, for: item)

        kitchen.clearAll()

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("A row the cook tracks with more than a date survives removing and re-dating the At home item")
    func trackedRowSurvives() throws {
        var milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 2, unit: "pint", expiryDate: today)
        milk.minimumQuantity = 1
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Milk", category: "Dairy & Eggs")], inventory: [milk])
        let item = try #require(kitchen.items.first)

        kitchen.setUseBy(nil, for: item)
        kitchen.removeItem(item)

        #expect(kitchen.inventoryItems.map(\.id) == [milk.id])
    }

    @Test("Removing an At home item drops its date too")
    func removeDropsDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(nil, for: item)

        kitchen.removeItem(item)

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("The sample-date repair clears seeded dates once and keeps everything else")
    func repairRunsOnce() throws {
        let old = Date(timeIntervalSinceNow: -60 * 86_400)
        let milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "gallon", storageLocation: .fridge,
                                         expiryDate: old)
        let lemons = KitchenInventoryModel(name: "Lemons", category: .produce, quantity: 1, unit: "", expiryDate: old)
        let (kitchen, _, _) = try makeKitchen(inventory: [milk, lemons])

        kitchen.repairSampleUseByDatesIfNeeded()
        #expect(kitchen.inventoryItems.map(\.expiryDate) == [nil, old])

        // A sample row restored later is left alone: the repair is one-time, and its date now asks "still good?".
        let restored = KitchenInventoryModel(name: "Rice", category: .grains, quantity: 1, unit: "lbs", expiryDate: old)
        kitchen.merge(items: [], inventory: [restored])
        kitchen.repairSampleUseByDatesIfNeeded()
        let kept = kitchen.inventoryItems.first { $0.id == restored.id }
        #expect(kept?.expiryDate == old)
    }
}
