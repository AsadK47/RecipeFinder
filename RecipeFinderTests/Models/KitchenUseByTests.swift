import Testing
import Foundation
@testable import RecipeFinder

// Design pass (5) Expiry: the cook's own use-by lives as an inventory row named like the At home item, so it syncs,
// backs up and drives reminders. Any reminder goes to a fake notification center (`TestManagers.kitchen`).
@Suite("Kitchen use-by")
@MainActor
struct KitchenUseByTests {

    private func makeKitchen(
        _ items: [KitchenItem] = [], inventory: [KitchenInventoryModel] = []
    ) throws -> (KitchenInventoryManager, LocalStore, InMemoryKitchenStore) {
        let storage = LocalStore(userDefaults: try #require(UserDefaults(suiteName: UUID().uuidString)))
        let store = InMemoryKitchenStore(items, inventory: inventory)
        return (TestManagers.kitchen(storage: storage, kitchenStore: store), storage, store)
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

    @Test("A new date counts even when a tracked row of that name stays")
    func setDateBeatsATrackedRow() throws {
        var milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 2, unit: "pint", expiryDate: today)
        milk.minimumQuantity = 0
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: lastWeek)],
                                              inventory: [milk])
        let item = try #require(kitchen.items.first)

        kitchen.setUseBy(nil, for: item)

        #expect(UseByDate.useBy(for: item, inventory: kitchen.inventoryItems) == nil)
    }

    /// The tracked row (a restock level, a note) stays, without the date the new one replaces: otherwise that one still
    /// rings and asks "still good?". The new date is its own row, so it goes when the food does.
    @Test("A new date takes over from a tracked row's, and goes with the food")
    func newDateTakesOverFromATrackedRow() throws {
        var milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 2, unit: "pint",
                                         expiryDate: Date(timeIntervalSinceNow: 5 * 86_400), notes: "Oat for Sam")
        milk.minimumQuantity = 0
        let center = FakeNotificationCenter()
        let kitchen = TestManagers.kitchen(
            storage: try TestFixtures.storage(),
            kitchenStore: InMemoryKitchenStore(
                [KitchenItem(name: "Milk", category: "Dairy & Eggs", dateAdded: lastWeek)], inventory: [milk]
            ), center: center
        )
        let item = try #require(kitchen.items.first)
        let later = Date(timeIntervalSinceNow: 9 * 86_400)

        kitchen.setUseBy(later, for: item)

        var undated = milk
        undated.expiryDate = nil
        let new = try #require(kitchen.inventoryItems.last)
        #expect(kitchen.inventoryItems == [undated, new])
        #expect(new.expiryDate == later)
        #expect(center.removed.contains(NotificationManager.expiryIdentifier(for: milk.id)))
        #expect(center.added.map { $0.identifier } == [NotificationManager.expiryIdentifier(for: new.id)])

        kitchen.removeItem(item)

        #expect(kitchen.inventoryItems == [undated])
        #expect(center.removed.contains(NotificationManager.expiryIdentifier(for: new.id)))
    }

    @Test("Removing an At home item drops its date too")
    func removeDropsDate() throws {
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Chicken", category: "Meat")])
        let item = try #require(kitchen.items.first)
        kitchen.setUseBy(nil, for: item)

        kitchen.removeItem(item)

        #expect(kitchen.inventoryItems.isEmpty)
    }

    @Test("A set date keeps the item's name, amount and unit, and never counts less than one",
          arguments: [(3.0, 3.0), (0.25, 1.0)])
    func setDateCarriesTheItem(quantity: Double, kept: Double) throws {
        let ahead = Date(timeIntervalSinceNow: 3_600)
        let (kitchen, _, _) = try makeKitchen([
            KitchenItem(name: "Milk", category: "Dairy & Eggs", quantity: quantity, unit: "pint", dateAdded: ahead),
        ])
        kitchen.setUseBy(today, for: try #require(kitchen.items.first))

        let row = try #require(kitchen.inventoryItems.first)
        #expect(row.name == "Milk")
        #expect(row.quantity == kept)
        #expect(row.unit == "pint")
        #expect(row.category == .other)
        #expect(row.purchaseDate == ahead)
        #expect(row.expiryDate == today)
    }

    @Test("Setting a date replaces only that food's date-only row, and goes last")
    func settingADateLeavesOtherRowsAlone() throws {
        let old = KitchenInventoryModel(name: "milk", category: .other, quantity: 1, unit: "", expiryDate: today)
        let tracked = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 2, unit: "pint", notes: "Oat for Sam")
        let cream = KitchenInventoryModel(name: "Cream", category: .other, quantity: 1, unit: "", expiryDate: today)
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Milk", category: "Dairy & Eggs")],
                                              inventory: [old, tracked, cream])
        kitchen.setUseBy(nil, for: try #require(kitchen.items.first))

        #expect(kitchen.inventoryItems.count == 3)
        #expect(kitchen.inventoryItems.prefix(2).map(\.id) == [tracked.id, cream.id])
        #expect(kitchen.inventoryItems.last?.name == "Milk")
        #expect(kitchen.inventoryItems.last?.expiryDate == nil)
    }

    @Test("Removing one food keeps another's date")
    func removingOneFoodKeepsAnothersDate() throws {
        let cream = KitchenInventoryModel(name: "Cream", category: .other, quantity: 1, unit: "", expiryDate: today)
        let milk = KitchenInventoryModel(name: " MILK ", category: .other, quantity: 1, unit: "", expiryDate: today)
        let (kitchen, _, _) = try makeKitchen([KitchenItem(name: "Milk", category: "Dairy & Eggs")], inventory: [cream, milk])

        kitchen.removeItem(try #require(kitchen.items.first))

        #expect(kitchen.inventoryItems.map(\.id) == [cream.id])
    }

    @Test("Opening the app runs the sample-date repair")
    func launchRunsTheRepair() throws {
        let milk = KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "gallon", storageLocation: .fridge,
                                         expiryDate: lastWeek)
        let kitchen = KitchenInventoryManager.launched(
            storage: try TestFixtures.storage(), kitchenStore: InMemoryKitchenStore(inventory: [milk]),
            notifications: NotificationManager(center: FakeNotificationCenter().client)
        )
        #expect(kitchen.inventoryItems.map(\.id) == [milk.id])
        #expect(kitchen.inventoryItems.map(\.expiryDate) == [nil])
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
