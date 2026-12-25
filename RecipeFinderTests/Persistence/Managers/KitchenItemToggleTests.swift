import Testing
import Foundation
import os
@testable import RecipeFinder

// KitchenInventoryManager.toggleItem / hasItem — the pantry-toggle path behind RecipeDetailView's house icon; confirms toggleItem never crashes on its own.
// (The view-layer bounds guard lives in a SwiftUI closure — UI-layout exemption per coverage policy.)
@MainActor
@Suite struct KitchenItemToggleTests {

    private func makeSUT() -> KitchenInventoryManager {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let storage = LocalStore(userDefaults: defaults)
        return KitchenInventoryManager(storage: storage, kitchenStore: InMemoryKitchenStore())
    }

    // MARK: - toggleItem: add path

    @Test func toggleItem_addsItem_whenAbsent() {
        let sut = makeSUT()
        sut.toggleItem("Chicken")
        #expect(sut.hasItem("Chicken"))
    }

    @Test func toggleItem_addsItem_caseInsensitiveLookup() {
        let sut = makeSUT()
        sut.toggleItem("chicken")
        #expect(sut.hasItem("CHICKEN"))
        #expect(sut.hasItem("Chicken"))
    }

    // MARK: - toggleItem: remove path

    @Test func hasItem_isObserved_soARowRedrawsWhenTheItemIsRemoved() {
        let sut = makeSUT()
        sut.toggleItem("Banana")
        let changed = OSAllocatedUnfairLock(initialState: false)
        withObservationTracking { _ = sut.hasItem("Banana") } onChange: { changed.withLock { $0 = true } }
        sut.toggleItem("Banana")
        #expect(changed.withLock { $0 })
    }

    @Test func toggleItem_removesItem_whenNameHasStraySpaces() {
        let sut = makeSUT()
        sut.toggleItem("Eggs")
        sut.toggleItem(" Eggs ")
        #expect(!sut.hasItem("Eggs"))
        #expect(sut.items.isEmpty)
    }

    @Test func hasItem_ignoresStraySpaces() {
        let sut = makeSUT()
        sut.toggleItem("Eggs")
        #expect(sut.hasItem("  eggs"))
    }

    @Test func toggleItem_removesItem_whenPresent() {
        let sut = makeSUT()
        sut.toggleItem("Garlic")
        sut.toggleItem("Garlic")
        #expect(!sut.hasItem("Garlic"))
        #expect(sut.items.isEmpty)
    }

    @Test func toggleItem_removesItem_caseInsensitiveMatch() {
        let sut = makeSUT()
        sut.toggleItem("Garlic")
        sut.toggleItem("garlic")
        #expect(!sut.hasItem("Garlic"))
    }

    @Test func toggleItem_cycleAddRemoveAdd_leavesItemPresent() {
        let sut = makeSUT()
        sut.toggleItem("Onion")
        sut.toggleItem("Onion")
        sut.toggleItem("Onion")
        #expect(sut.hasItem("Onion"))
        #expect(sut.items.count == 1)
    }

    // MARK: - toggleItem: guard paths (empty / whitespace)

    @Test func toggleItem_emptyName_isNoop() {
        let sut = makeSUT()
        sut.toggleItem("")
        #expect(sut.items.isEmpty)
    }

    @Test func toggleItem_whitespaceOnly_isNoop() {
        let sut = makeSUT()
        sut.toggleItem("   ")
        #expect(sut.items.isEmpty)
    }

    // MARK: - hasItem

    @Test func hasItem_returnsFalse_whenManagerIsEmpty() {
        let sut = makeSUT()
        #expect(!sut.hasItem("Salmon"))
    }

    @Test func hasItem_returnsTrue_afterToggleIn() {
        let sut = makeSUT()
        sut.toggleItem("Salmon")
        #expect(sut.hasItem("Salmon"))
    }

    @Test func hasItem_returnsFalse_afterToggleOut() {
        let sut = makeSUT()
        sut.toggleItem("Salmon")
        sut.toggleItem("Salmon")
        #expect(!sut.hasItem("Salmon"))
    }

    @Test func hasItem_doesNotMatchUnrelatedItems() {
        let sut = makeSUT()
        sut.toggleItem("Beef")
        #expect(!sut.hasItem("Pork"))
    }

    // MARK: - same food, UK/US names (IngredientNormalizer.strictFoodKey)

    @Test("A UK name finds the catalogue name already At home", arguments: ["Courgette", "courgettes", "Zucchinis"])
    func hasItem_findsSameFoodByUKOrUSName(_ name: String) {
        let sut = makeSUT()
        sut.addItem(name: "Zucchini")
        #expect(sut.hasItem(name))
    }

    @Test func addItem_doesNotAddASecondLineForTheSameFood() {
        let sut = makeSUT()
        sut.addItem(name: "Zucchini")
        sut.addItem(name: "Courgette")
        #expect(sut.items.map(\.name) == ["Zucchini"])
    }

    @Test func toggleItem_removesTheSameFoodUnderItsOtherName() {
        let sut = makeSUT()
        sut.addItem(name: "Aubergine")
        sut.toggleItem("Eggplant")
        #expect(sut.items.isEmpty)
        #expect(!sut.hasItem("Aubergine"))
    }

    @Test("Different foods stay apart", arguments: [
        ("Dark soy sauce", "Light soy sauce"),
        ("Caster sugar", "White Sugar"),
        ("Salt", "Sea salt and vinegar crisps"),
        ("Flour", "00 flour"),
    ])
    func addItem_keepsDifferentFoodsApart(_ first: String, _ second: String) {
        let sut = makeSUT()
        sut.addItem(name: first)
        sut.addItem(name: second)
        #expect(sut.items.count == 2)
    }

    @Test func toggleItem_takesOutTheLineNamedExactly_whenBothNamesAreAtHome() {
        let sut = makeSUT()
        sut.merge(items: [KitchenItem(name: "Zucchini", category: "Vegetables"),
                          KitchenItem(name: "Courgette", category: "Vegetables")], inventory: [])
        sut.toggleItem("Courgette")
        #expect(sut.items.map(\.name) == ["Zucchini"])
    }

    @Test func putAway_refreshesTheSameFoodUnderItsOtherName() throws {
        let sut = makeSUT()
        let lastWeek = Date(timeIntervalSinceNow: -7 * 86_400)
        sut.merge(items: [KitchenItem(name: "Zucchini", category: "Vegetables", dateAdded: lastWeek)], inventory: [])
        sut.putAway(["Courgette"])
        let item = try #require(sut.items.first)
        #expect(sut.items.count == 1)
        #expect(item.dateAdded > lastWeek)
    }

    /// With both names At home from before they were one food, the line bought is the one refreshed.
    @Test(arguments: [("Zucchini", "Courgette"), ("Bay Leaf", "Bay Leaves")])
    func putAway_refreshesTheLineNamedExactlySo(other: String, bought: String) throws {
        let lastWeek = Date(timeIntervalSince1970: 1_700_000_000)
        let now = lastWeek.addingTimeInterval(7 * 86_400)
        let items = [other, bought].map { KitchenItem(name: $0, category: "Produce", dateAdded: lastWeek) }
        let result = KitchenItem.puttingAway([bought], into: items, now: now)
        #expect(result.names == [bought])
        #expect(result.items.map(\.dateAdded) == [lastWeek, now])
    }

    // MARK: - At home stepper bounds (one cap: `KitchenItem.maxQuantity`, also greys the row's +)

    @Test func stepperStopsAtTheKitchenCap() throws {
        let sut = makeSUT()
        sut.addItem(name: "Eggs")
        let eggs = try #require(sut.items.first)
        sut.updateQuantity(for: eggs, delta: 500)
        #expect(sut.items.first?.quantity == KitchenItem.maxQuantity)
        #expect(KitchenItem.maxQuantity == 99)
    }

    @Test func stepperNeverGoesBelowOne() throws {
        let sut = makeSUT()
        sut.addItem(name: "Eggs", quantity: 3)
        let eggs = try #require(sut.items.first)
        sut.updateQuantity(for: eggs, delta: -10)
        #expect(sut.items.first?.quantity == 1)
    }
}
