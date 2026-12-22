import Testing
import Foundation
@testable import RecipeFinder

/// Groceries' list rules, through the manager: adding a food, clearing what's ticked, and which store an item is bought at.
@MainActor
@Suite struct ShoppingListEditsTests {
    private func makeList(_ items: [ShoppingListModel], stores: [String] = []) throws -> ShoppingListManager {
        let storage = try TestFixtures.storage()
        return ShoppingListManager(
            storage: storage, shoppingListStore: InMemoryShoppingListStore(items, stores: stores),
            badgeManager: BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore())
        )
    }

    @Test func addingAFoodListedInTheSameUnitTopsUpThatLineAndKeepsItsNameAndAisle() throws {
        let list = try makeList([
            ShoppingListModel(name: "Zucchini", quantity: 2, unit: "lb", category: "Vegetables"),
            ShoppingListModel(name: "Rice", category: "Other"),
        ])
        list.addItem(name: " Courgette ", quantity: 3, unit: "lbs", category: "Snacks")
        #expect(list.items.map(\.name) == ["Zucchini", "Rice"])
        #expect(list.items.map(\.quantity) == [5, 1])
        #expect(list.items.first?.category == CategoryClassifier.normalizedCategory("Vegetables", for: "Zucchini"))
    }

    @Test func addingAFoodListedInAnotherUnitStartsItsOwnLineAtTheEnd() throws {
        let list = try makeList([ShoppingListModel(name: "Flour", quantity: 200, unit: "g"), ShoppingListModel(name: "Rice")])
        list.addItem(name: "Flour", quantity: 2, unit: " cups ")
        #expect(list.items.map(\.name) == ["Flour", "Rice", "Flour"])
        #expect(list.items.map(\.quantity) == [200, 1, 2])
        #expect(list.items.last?.unit == "cups")
    }

    @Test func addingATickedFoodStartsAFreshAmountToBuy() throws {
        let list = try makeList([ShoppingListModel(name: "Onion", isChecked: true, quantity: 4, stores: ["Lidl"], isRecurring: true)])
        list.addItem(name: "Onion", quantity: 2)
        let onion = try #require(list.items.first)
        #expect(list.items.count == 1)
        #expect(onion.quantity == 2)
        #expect(!onion.isChecked)
        #expect(!onion.isCompleted)
        #expect(onion.stores == ["Lidl"])
        #expect(onion.isRecurring)
    }

    @Test("Grams and millilitres add up past 999, whatever the spelling, so the cook buys the full amount",
          arguments: ["g", "grams", "g.", "ml", "Millilitres"])
    func weightsAndVolumesAddUpPast999(unit: String) throws {
        let list = try makeList([ShoppingListModel(name: "Chicken", quantity: 600, unit: unit)])
        list.addItem(name: "Chicken", quantity: 600, unit: unit)
        #expect(list.items.map(\.quantity) == [1200])
    }

    @Test("A single amount over 999 g joins the list, from a recipe in g or in kg", arguments: [(1500.0, "g"), (1.5, "kg")])
    func aBigRecipeAmountJoinsTheList(quantity: Double, unit: String) throws {
        let list = try makeList([])
        let potatoes = Ingredient(baseQuantity: quantity, unit: unit, name: "Potatoes")
        let line = try #require(RecipeShoppingList.item(from: potatoes))
        list.addItem(name: line.name, quantity: line.quantity, unit: line.unit)
        #expect(list.items.map(\.quantity) == [1500])
        #expect(list.items.map(\.unit) == ["g"])
    }

    @Test("The amount sheet can change a line past 999 g, and stops at 99,999")
    func changingAWeightPast999() throws {
        let list = try makeList([ShoppingListModel(name: "Chicken", quantity: 999, unit: "g")])
        list.updateQuantity(at: 0, quantity: 1000)
        #expect(list.items.first?.quantity == 1000)
        list.updateQuantity(at: 0, quantity: 99_999)
        list.updateQuantity(at: 0, quantity: 100_000)
        #expect(list.items.first?.quantity == 99_999)
        list.addItem(name: "Chicken", quantity: 5, unit: "g")
        #expect(list.items.first?.quantity == 99_999)
    }

    @Test("Counts and big units still stop at 999", arguments: ["", "tins", "kg", "cups"])
    func countsStillStopAt999(unit: String) throws {
        let list = try makeList([ShoppingListModel(name: "Tomatoes", quantity: 998, unit: unit)])
        list.addItem(name: "Tomatoes", quantity: 5, unit: unit)
        #expect(list.items.map(\.quantity) == [999])
        list.updateQuantity(at: 0, quantity: 1000)
        #expect(list.items.map(\.quantity) == [999])
    }

    @Test func clearingNamedItemsRemovesTickedOneOffsUnticksStaplesAndLeavesTheRest() throws {
        let onion = ShoppingListModel(name: "Onion", isChecked: true)
        let milk = ShoppingListModel(name: "Milk", isChecked: true, isRecurring: true)
        let rice = ShoppingListModel(name: "Rice")
        let bread = ShoppingListModel(name: "Bread", isChecked: true)
        let list = try makeList([onion, milk, rice, bread])
        list.clearChecked(ids: [onion.id, milk.id, rice.id])
        #expect(list.items.map(\.name) == ["Milk", "Rice", "Bread"])
        #expect(list.items.map(\.isChecked) == [false, false, true])
    }

    @Test func clearingAllKeepsStaplesUntickedInOrder() throws {
        let list = try makeList([
            ShoppingListModel(name: "Milk", isChecked: true, isRecurring: true),
            ShoppingListModel(name: "Onion"),
            ShoppingListModel(name: "Eggs", quantity: 6, isRecurring: true),
        ])
        list.clearAllItems()
        #expect(list.items.map(\.name) == ["Milk", "Eggs"])
        #expect(list.items.map(\.isChecked) == [false, false])
        #expect(list.items.map(\.quantity) == [1, 6])
    }

    @Test func settingAStoreAgainMovesItLastWithoutDoublingIt() throws {
        let tea = ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"])
        let list = try makeList([tea], stores: ["Lidl", "Tesco"])
        list.setStore("Lidl", assigned: true, forItemIDs: [tea.id])
        #expect(list.items.map(\.stores) == [["Tesco", "Lidl"]])
    }

    @Test func renamingAStoreKeepsEachItemsOtherStoresInPlace() throws {
        let list = try makeList(
            [ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Feta", stores: ["Tesco"])],
            stores: ["Lidl", "Tesco"]
        )
        list.renameStore("Lidl", to: "Lidl Plus")
        #expect(list.items.map(\.stores) == [["Lidl Plus", "Tesco"], ["Tesco"]])
    }

    @Test func deletingAStoreKeepsEachItemsOtherStores() throws {
        let list = try makeList(
            [ShoppingListModel(name: "Tea", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Feta", stores: ["Tesco"])],
            stores: ["Lidl", "Tesco"]
        )
        list.deleteStore("Lidl")
        #expect(list.items.map(\.stores) == [["Tesco"], ["Tesco"]])
    }

    @Test func restoredItemsAddTheirStoresAfterTheOnesAlreadyThere() throws {
        let list = try makeList([ShoppingListModel(name: "Tea", stores: ["Tesco"])], stores: ["Aldi", "Tesco"])
        list.merge([ShoppingListModel(name: "Feta", stores: ["Lidl", "Tesco"]), ShoppingListModel(name: "Soap", stores: ["Boots", "Lidl"])])
        #expect(list.stores == ["Aldi", "Tesco", "Lidl", "Boots"])
    }
}
