import Foundation
import Testing
@testable import RecipeFinder

@MainActor
@Suite("Grocery stores")
struct GroceryStoresTests {

    private func makeStorage() throws -> LocalStore {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        return LocalStore(userDefaults: defaults)
    }

    // MARK: - Filtering

    @Test("Untagged items show under every store")
    func untaggedItemShowsEverywhere() {
        let item = ShoppingListModel(name: "Milk")
        #expect(item.isAvailable(at: "Lidl"))
        #expect(item.isAvailable(at: nil))
    }

    @Test("Tagged items show only under their stores or All")
    func taggedItemShowsOnlyAtItsStores() {
        let item = ShoppingListModel(name: "Halloumi", stores: ["Lidl", "Tesco"])
        #expect(item.isAvailable(at: "Lidl"))
        #expect(item.isAvailable(at: "Tesco"))
        #expect(!item.isAvailable(at: "Aldi"))
        #expect(item.isAvailable(at: nil))
    }

    @Test("A picked store leads with its own items, then items bought anywhere; other stores' items stay off")
    func splitLeadsWithTheStoresItems() {
        let milk = ShoppingListModel(name: "Milk")
        let halloumi = ShoppingListModel(name: "Halloumi", stores: ["Lidl"])
        let tea = ShoppingListModel(name: "Tea", stores: ["Tesco"])
        let split = ShoppingListGrouping.split([milk, halloumi, tea], at: "Lidl")
        #expect(split.atStore.map { $0.name } == ["Halloumi"])
        #expect(split.anywhere.map { $0.name } == ["Milk"])
    }

    @Test("All keeps every item in one list")
    func splitWithNoStoreKeepsEverything() {
        let items = [ShoppingListModel(name: "Milk"), ShoppingListModel(name: "Tea", stores: ["Tesco"])]
        let split = ShoppingListGrouping.split(items, at: nil)
        #expect(split.atStore.map { $0.name } == ["Milk", "Tea"])
        #expect(split.anywhere.isEmpty)
    }

    @Test("A store with nothing set to it has an empty lead, so To buy offers Choose items")
    func splitForAnUnusedStoreHasNoLead() {
        let split = ShoppingListGrouping.split([ShoppingListModel(name: "Milk")], at: "Aldi")
        #expect(split.atStore.isEmpty)
        #expect(split.anywhere.map { $0.name } == ["Milk"])
    }

    @Test("A picked store with items of its own and others shows At <store> then Anywhere")
    func tiersLeadWithTheStore() {
        let items = [ShoppingListModel(name: "Milk"), ShoppingListModel(name: "Halloumi", stores: ["Lidl"]),
                     ShoppingListModel(name: "Tea", stores: ["Tesco"])]
        let tiers = ShoppingListGrouping.tiers(items, at: "Lidl")
        #expect(tiers.map { $0.title } == ["At Lidl", "Anywhere"])
        #expect(tiers.map { $0.items.map { $0.name } } == [["Halloumi"], ["Milk"]])
    }

    @Test("All, or a store with nothing of its own, is one untitled list")
    func tiersStayFlatWithoutAStoreSplit() {
        let items = [ShoppingListModel(name: "Milk"), ShoppingListModel(name: "Tea", stores: ["Tesco"])]
        #expect(ShoppingListGrouping.tiers(items, at: nil).map { $0.title } == [nil])
        #expect(ShoppingListGrouping.tiers(items, at: "Aldi").map { $0.items.map { $0.name } } == [["Milk"]])
    }

    @Test("Choose items is offered while a picked store has nothing set to it")
    func offersChooseItemsUntilAnItemIsSet() {
        let milk = ShoppingListModel(name: "Milk")
        #expect(ShoppingListGrouping.offersChooseItems([milk], at: "Lidl"))
        #expect(!ShoppingListGrouping.offersChooseItems([milk], at: nil))
        #expect(!ShoppingListGrouping.offersChooseItems([ShoppingListModel(name: "Feta", stores: ["Lidl"])], at: "Lidl"))
    }

    @Test("The split shows exactly what the store filter, progress bar and shop mode count", arguments: ["Lidl", "Aldi"])
    func splitMatchesAvailability(store: String) {
        let items = [ShoppingListModel(name: "Milk"), ShoppingListModel(name: "Halloumi", stores: ["Lidl"]),
                     ShoppingListModel(name: "Tea", stores: ["Tesco"])]
        let split = ShoppingListGrouping.split(items, at: store)
        let shown = Set((split.atStore + split.anywhere).map { $0.id })
        #expect(shown == Set(items.filter { $0.isAvailable(at: store) }.map { $0.id }))
    }

    // MARK: - Names

    @Test("Store names are trimmed; blanks and case-insensitive duplicates are rejected",
          arguments: [("  Lidl ", "Lidl"), ("   ", nil), ("tesco", nil), ("Aldi", "Aldi")] as [(String, String?)])
    func validatesNames(raw: String, expected: String?) {
        #expect(GroceryStoreNames.validated(raw, existing: ["Tesco"]) == expected)
    }

    // MARK: - Migration

    @Test("A single legacy store tag decodes into the stores list")
    func legacyPreferredStoreMigrates() throws {
        let json = """
        [{"id":"\(UUID().uuidString)","name":"Butter","quantity":1,"unit":"","isChecked":false,
          "category":"Dairy & Eggs","dateAdded":0,"preferredStore":"Waitrose"}]
        """
        let items = try JSONDecoder().decode([ShoppingListModel].self, from: Data(json.utf8))
        #expect(items.first?.stores == ["Waitrose"])
    }

    @Test("Existing tags seed the store list on first load")
    func storeListSeededFromExistingTags() throws {
        let storage = try makeStorage()
        let tagged = [
            ShoppingListModel(name: "Milk", stores: ["Tesco"]),
            ShoppingListModel(name: "Bread", stores: ["Lidl", "Tesco"])
        ]
        storage.setEncodable(tagged, forKey: Constants.UserDefaultsKeys.shoppingListItems)

        let sut = ShoppingListManager(storage: storage, shoppingListStore: InMemoryShoppingListStore())
        #expect(sut.stores == ["Tesco", "Lidl"])
    }

    // MARK: - Managing stores

    @Test("Added stores persist across relaunch")
    func addedStoresPersist() throws {
        let storage = try makeStorage()
        let shoppingListStore = InMemoryShoppingListStore()
        let sut = ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore)
        #expect(sut.addStore("Lidl"))
        #expect(!sut.addStore("lidl"))

        #expect(ShoppingListManager(storage: storage, shoppingListStore: shoppingListStore).stores == ["Lidl"])
    }

    @Test("Renaming a store retags its items")
    func renameRetagsItems() throws {
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: InMemoryShoppingListStore())
        sut.addStore("Sainsburys")
        sut.addItem(name: "Eggs")
        let id = try #require(sut.items.first?.id)
        sut.setStore("Sainsburys", assigned: true, forItemIDs: [id])

        #expect(sut.renameStore("Sainsburys", to: "Sainsbury's") == .renamed)
        #expect(sut.stores == ["Sainsbury's"])
        #expect(sut.items.first?.stores == ["Sainsbury's"])
    }

    /// Owner #45 follow-up: the Stores sheet said "You already have a store called X" when the store had gone.
    @Test("Renaming a store another device deleted says it's gone and saves nothing")
    func renameGoneStoreSaysGone() throws {
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: InMemoryShoppingListStore())
        sut.addStore("Lidl")

        #expect(sut.renameStore("Aldi", to: "Aldi Express") == .storeGone)
        #expect(sut.stores == ["Lidl"])
    }

    @Test("Renaming to a blank or taken name says why and saves nothing")
    func renameBlankOrTakenSaysWhy() throws {
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: InMemoryShoppingListStore())
        sut.addStore("Lidl")
        sut.addStore("Tesco")

        #expect(sut.renameStore("Lidl", to: "   ") == .blankName)
        #expect(sut.renameStore("Lidl", to: "tesco") == .nameTaken)
        #expect(sut.stores == ["Lidl", "Tesco"])
    }

    @Test("Each rename failure has its own message", arguments: [
        (StoreRenameResult.blankName, "A store needs a name."),
        (.nameTaken, "You already have a store called Tesco."),
        (.storeGone, "Lidl isn't in your stores any more — it may have been deleted on another device."),
    ])
    func renameFailureMessages(result: StoreRenameResult, expected: String) {
        #expect(result.failureMessage(store: "Lidl", newName: " Tesco ") == expected)
    }

    @Test("A successful rename has no message")
    func renamedHasNoMessage() {
        #expect(StoreRenameResult.renamed.failureMessage(store: "Lidl", newName: "Lidl Plus") == nil)
    }

    @Test("Deleting a store untags its items but keeps them")
    func deleteUntagsItems() throws {
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: InMemoryShoppingListStore())
        sut.addStore("Aldi")
        sut.addItem(name: "Rice")
        let id = try #require(sut.items.first?.id)
        sut.setStore("Aldi", assigned: true, forItemIDs: [id])

        sut.deleteStore("Aldi")
        #expect(sut.stores.isEmpty)
        #expect(sut.items.count == 1)
        #expect(sut.items.first?.stores.isEmpty == true)
    }

    /// A store no item carries changes the stores only, so the list itself isn't rewritten (or synced).
    @Test("Deleting a store no item carries writes the stores only")
    func deleteUntaggedStoreWritesStoresOnly() throws {
        let backing = InMemoryShoppingListStore()
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: backing)
        sut.addStore("Aldi")
        sut.addItem(name: "Rice")
        let writesBefore = backing.writeCount

        sut.deleteStore("Aldi")
        #expect(backing.writeCount - writesBefore == 1)
        #expect(sut.stores.isEmpty)
        #expect(sut.items.map(\.name) == ["Rice"])
    }

    @Test("Assigning tags only the chosen items, and unassigning removes the tag")
    func bulkAssignAndUnassign() throws {
        let sut = ShoppingListManager(storage: try makeStorage(), shoppingListStore: InMemoryShoppingListStore())
        sut.addStore("Lidl")
        sut.addItem(name: "Apples")
        sut.addItem(name: "Pasta")
        sut.addItem(name: "Soap")
        let ids = Set(sut.items.prefix(2).map(\.id))

        sut.setStore("Lidl", assigned: true, forItemIDs: ids)
        #expect(sut.items.filter { $0.stores == ["Lidl"] }.count == 2)
        #expect(sut.items.last?.stores.isEmpty == true)

        sut.setStore("Lidl", assigned: false, forItemIDs: ids)
        #expect(sut.items.allSatisfy { $0.stores.isEmpty })
    }
}
