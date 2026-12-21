import Testing
import Foundation
@testable import RecipeFinder

/// At home's two list rules, through the manager: how lines group by category, and what putting shopping away does.
@MainActor
@Suite struct KitchenItemTests {
    private let lastWeek = Date(timeIntervalSinceReferenceDate: 815_000_000)

    private func makeKitchen(_ items: [KitchenItem]) throws -> (KitchenInventoryManager, InMemoryKitchenStore) {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let store = InMemoryKitchenStore()
        let kitchen = KitchenInventoryManager(storage: LocalStore(userDefaults: defaults), kitchenStore: store)
        kitchen.merge(items: items, inventory: [])
        return (kitchen, store)
    }

    @Test func groupsRunAToZWithNamesAToZInsideWhateverTheirCase() throws {
        let (kitchen, _) = try makeKitchen([
            KitchenItem(name: "tomato", category: "Vegetables"),
            KitchenItem(name: "Eggs", category: "Dairy & Eggs"),
            KitchenItem(name: "Zucchini", category: "Vegetables"),
            KitchenItem(name: "Aubergine", category: "Vegetables"),
        ])
        let groups = kitchen.groupedItems()
        #expect(groups.map(\.category) == ["Dairy & Eggs", "Vegetables"])
        #expect(groups.map { $0.items.map(\.name) } == [["Eggs"], ["Aubergine", "tomato", "Zucchini"]])
    }

    @Test func aCategoryGoesWithItsLastItem() throws {
        let eggs = KitchenItem(name: "Eggs", category: "Dairy & Eggs")
        let (kitchen, _) = try makeKitchen([eggs, KitchenItem(name: "Leek", category: "Vegetables")])
        kitchen.removeItem(eggs)
        #expect(kitchen.groupedItems().map(\.category) == ["Vegetables"])
    }

    @Test func puttingAwayAddsNewNamesOnceAndRefreshesTheLineAlreadyThere() throws {
        let (kitchen, _) = try makeKitchen([
            KitchenItem(name: "Zucchini", category: "Vegetables", quantity: 3, dateAdded: lastWeek),
            KitchenItem(name: "Leek", category: "Vegetables", dateAdded: lastWeek),
        ])
        kitchen.putAway([" Milk ", "", "Courgette", "milk"])

        #expect(kitchen.items.map(\.name) == ["Zucchini", "Leek", "Milk"])
        #expect(kitchen.items.map(\.quantity) == [3, 1, 1])
        #expect(kitchen.items.map { $0.dateAdded > lastWeek } == [true, false, true])
        #expect(kitchen.items.last?.category == CategoryClassifier.normalizedCategory(nil, for: "Milk"))
    }

    @Test func puttingAwayBlankNamesSavesNothing() throws {
        let (kitchen, store) = try makeKitchen([KitchenItem(name: "Leek", category: "Vegetables", dateAdded: lastWeek)])
        let writes = store.writeCount
        kitchen.putAway(["", "  "])
        #expect(kitchen.items.map(\.dateAdded) == [lastWeek])
        #expect(store.writeCount == writes)
    }

    @Test func puttingAwayNamesEveryLineItTouched() {
        let now = lastWeek.addingTimeInterval(7 * 86_400)
        let zucchini = KitchenItem(name: "Zucchini", category: "Vegetables", dateAdded: lastWeek)
        let result = KitchenItem.puttingAway(["Milk", "Courgette", " "], into: [zucchini], now: now)
        #expect(result.names == ["Milk", "Zucchini"])
        #expect(result.items.map(\.dateAdded) == [now, now])
    }
}
