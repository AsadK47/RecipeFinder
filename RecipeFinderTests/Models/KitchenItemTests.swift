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

    // MARK: - Amounts from a damaged backup or iCloud row (the row turns a whole amount into an `Int`)

    @Test("An amount past what a line holds is kept in range", arguments: [
        (1e20, 99), (.infinity, 99), (100, 99), (-1e20, 1), (-.infinity, 1), (0, 1), (.nan, 1),
    ] as [(Double, Double)])
    func damagedAmountsAreKeptInRange(_ amount: Double, _ expected: Double) {
        #expect(KitchenItem(name: "Eggs", category: "Dairy & Eggs", quantity: amount).quantity == expected)
    }

    @Test("A backup's damaged amount is kept in range", arguments: [("1e20", 99), ("-1e20", 1), ("0", 1)] as [(String, Double)])
    func damagedBackupAmountsAreKeptInRange(_ amount: String, _ expected: Double) throws {
        let json = """
        {"id":"44444444-4444-4444-8444-444444444444","name":"Eggs","category":"Dairy & Eggs","quantity":\(amount)}
        """
        #expect(try JSONDecoder().decode(KitchenItem.self, from: Data(json.utf8)).quantity == expected)
    }

    @Test("A backup's odd amount still gives a line", arguments: [
        (#""2""#, 2), (#"" 2.5 ""#, 2.5), (#""a few""#, 1), ("true", 1), ("[]", 1), ("null", 1),
    ] as [(String, Double)])
    func oddBackupAmountsStillDecode(_ amount: String, _ expected: Double) throws {
        let json = """
        {"id":"44444444-4444-4444-8444-444444444444","name":"Eggs","category":"Dairy & Eggs","quantity":\(amount)}
        """
        #expect(try BackupCodec.makeDecoder().decode(KitchenItem.self, from: Data(json.utf8)).quantity == expected)
    }

    /// A default would overwrite the good Core Data row; failing keeps the damaged copy aside and the row wins.
    @Test func aSavedListWithAnUnreadableAmountIsRefused() {
        let json = """
        {"id":"44444444-4444-4444-8444-444444444444","name":"Eggs","category":"Dairy & Eggs","quantity":"a few"}
        """
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(KitchenItem.self, from: Data(json.utf8)) }
    }

    @Test func aDamagedStoredRowIsKeptInRange() throws {
        let store = CoreDataKitchenStore(persistence: PersistenceController(inMemory: true))
        var eggs = KitchenItem(name: "Eggs", category: "Dairy & Eggs", dateAdded: lastWeek)
        eggs.quantity = 1e20
        try store.replaceItems(with: [eggs])
        #expect(try store.fetchItems().map(\.quantity) == [99])
    }

    @Test("Part amounts stay as they are", arguments: [0.5, 1, 2.5, 99])
    func partAmountsAreKept(_ amount: Double) {
        #expect(KitchenItem(name: "Olive oil", category: "Other", quantity: amount).quantity == amount)
    }
}
