import Testing
import Foundation
@testable import RecipeFinder

@Suite("WeekGroceryPlan")
struct WeekGroceryPlanTests {

    private func item(_ name: String) -> WeekShoppingSummary.Item {
        WeekShoppingSummary.Item(name: name, quantity: 1, unit: "")
    }

    private func summary(_ names: [String], meals: Int = 2, missing: [String] = []) -> WeekShoppingSummary {
        WeekShoppingSummary(items: names.map(item), mealsCovered: meals, missingRecipeNames: missing)
    }

    @Test("Items already at home are skipped and counted")
    func skipsKitchenItems() {
        let plan = WeekGroceryPlan(summary: summary(["Onion", "Rice", "Chicken"]), kitchenNames: ["rice"])

        #expect(plan.candidates.map(\.name) == ["Onion", "Chicken"])
        #expect(plan.skippedInKitchen == 1)
        #expect(plan.mealsCovered == 2)
    }

    @Test("Kitchen names match after normalising, not exact text")
    func matchesNormalisedNames() {
        let plan = WeekGroceryPlan(summary: summary(["Rice", "Onion"]), kitchenNames: ["  RICE "])

        #expect(plan.candidates.map(\.name) == ["Onion"])
        #expect(plan.skippedInKitchen == 1)
    }

    @Test("Soy sauce at home leaves dark soy sauce to buy, and covers light", arguments: [
        ("Soy Sauce", ["Dark Soy Sauce"]), ("Dark soy sauce", ["Soy Sauce"]), ("Light soy sauce", ["Dark Soy Sauce"]),
    ])
    func soySaucesAtHome(kitchen: String, toBuy: [String]) {
        let plan = WeekGroceryPlan(summary: summary(["Soy Sauce", "Dark Soy Sauce"]), kitchenNames: [kitchen])

        #expect(plan.candidates.map(\.name) == toBuy)
    }

    /// Bought for the plan and put away, a bunch is At home as "Coriander", and the plan must not ask for it again.
    @Test func aBunchPutAwayCoversTheLeavesItWasBoughtFor() throws {
        let leaves = Ingredient(baseQuantity: 1, unit: "handful", name: "coriander leaves")
        let line = try #require(RecipeShoppingList.item(from: leaves))
        let summary = WeekShoppingSummary(items: [line], mealsCovered: 1, missingRecipeNames: [])
        let toBuy = WeekGroceryPlan(summary: summary, kitchenNames: []).candidates.map(\.name)
        #expect(toBuy == ["Coriander"])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: toBuy).candidates.isEmpty)
    }

    @Test("Frozen and dried food put away covers the recipe it was bought for, and the fresh food doesn't", arguments: [
        ("chopped frozen spinach", "Frozen Spinach", "Spinach"), ("frozen sweetcorn", "Frozen Corn", "Corn"),
        ("chopped dried apricots", "Dried Apricots", "Apricots"),
    ])
    func frozenAndDriedFoodAtHome(written: String, bought: String, fresh: String) throws {
        let line = try #require(RecipeShoppingList.item(from: Ingredient(baseQuantity: 200, unit: "g", name: written)))
        let summary = WeekShoppingSummary(items: [line], mealsCovered: 1, missingRecipeNames: [])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [bought]).candidates.isEmpty)
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [fresh]).candidates.count == 1)
    }

    @Test("Add button counts items, singular and plural")
    func addButtonCopy() {
        let one = WeekGroceryPlan(summary: summary(["Onion"], meals: 1), kitchenNames: [])
        #expect(one.addButtonTitle == "Add 1 item")

        let many = WeekGroceryPlan(summary: summary(["Onion", "Rice", "Egg"], meals: 3), kitchenNames: ["egg"])
        #expect(many.addButtonTitle == "Add 2 items")
    }

    // MARK: - What's already on the list (Groceries writes itself, slice 1)

    private func line(_ name: String, _ quantity: Int, _ unit: String = "") -> WeekShoppingSummary.Item {
        WeekShoppingSummary.Item(name: name, quantity: quantity, unit: unit)
    }

    private func listItem(_ name: String, _ quantity: Int, _ unit: String = "", checked: Bool = false) -> ShoppingListModel {
        ShoppingListModel(name: name, isChecked: checked, quantity: quantity, unit: unit)
    }

    private typealias Amounts = [(Int, String)]

    // Typed and apart from `@Test`: a table of tuples inline can time out the type checker (AGENT_LESSONS 83).
    private static let kilosAndGrams: [(needed: Amounts, listed: Amounts, asked: Amounts)] = [
        ([(2, "kg"), (500, "g")], [], [(2500, "g")]),
        ([(500, "g"), (2, "kg")], [], [(2500, "g")]),
        ([(2, "kg"), (500, "g")], [(2500, "g")], []),
        ([(2, "kg")], [(500, "g")], [(1500, "g")]),
        ([(3, "kg")], [(1, "kg")], [(2, "kg")]),
        ([(3, "kg")], [(1000, "g")], [(2, "kg")]),
        ([(2500, "g")], [(2, "kg")], [(500, "g")]),
        ([(2, "lb"), (8, "oz")], [(1, "lb")], [(24, "oz")]),
        ([(1, "l")], [(1, "kg")], [(1, "l")]),
        // More than a line of ounces or grams holds: whole pounds or kilos, rounded up, so nothing falls short.
        ([(70, "lb")], [(8, "oz")], [(70, "lb")]),
        ([(500, "g"), (120, "kg")], [], [(121, "kg")]),
        ([(100, "kg"), (500, "g")], [(100, "kg")], [(1, "kg")]),
    ]

    @Test("Kilos and grams count together, from the recipes and on the list", arguments: kilosAndGrams)
    func thePlanAsksOnceForKilosAndGrams(needed: [(Int, String)], listed: [(Int, String)], asked: [(Int, String)]) {
        let summary = WeekShoppingSummary(
            items: needed.map { line("Beef", $0.0, $0.1) }, mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(
            summary: summary, kitchenNames: [], listItems: listed.map { listItem("Beef", $0.0, $0.1) })

        #expect(plan.candidates == asked.map { line("Beef", $0.0, $0.1) })
    }

    @MainActor
    @Test("Once the plan is added it asks for nothing more", arguments: [
        [Self.listed(2, "kg")], [Self.listed(500, "g")], [Self.listed(2, "kg", bought: true)],
        [Self.listed(300, "g", bought: true), Self.listed(1, "kg")], [],
    ])
    func addingThePlanLeavesNothingToAsk(list: [ShoppingListModel]) throws {
        let storage = try TestFixtures.storage()
        let shopping = ShoppingListManager(
            storage: storage, shoppingListStore: InMemoryShoppingListStore(list, stores: []),
            badgeManager: BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore()))
        let summary = WeekShoppingSummary(
            items: [line("Beef", 3, "kg"), line("Beef", 250, "g")], mealsCovered: 2, missingRecipeNames: [])

        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: nil))
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).candidates.isEmpty)
        let grams = shopping.items.reduce(0) { $0 + $1.quantity * ($1.unit == "kg" ? 1000 : 1) }
        #expect(grams == 3250)
    }

    private static func listed(_ quantity: Int, _ unit: String, bought: Bool = false) -> ShoppingListModel {
        ShoppingListModel(name: "Beef", isChecked: bought, quantity: quantity, unit: unit)
    }

    @Test("A line the list already covers in full isn't added again")
    func skipsWhatsOnTheList() {
        let summary = WeekShoppingSummary(items: [line("onion", 2), line("rice", 1)], mealsCovered: 2, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Onion", 2)])

        #expect(plan.candidates == [line("rice", 1)])
        #expect(plan.skippedOnList == 1)
    }

    @Test("A line the list covers in part adds only what's missing")
    func topsUpWhatsShort() {
        let summary = WeekShoppingSummary(items: [line("chicken", 500, "g")], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Chicken", 200, "g")])

        #expect(plan.candidates == [line("chicken", 300, "g")])
        #expect(plan.skippedOnList == 0)
    }

    @Test("Ticked items count as bought, so they aren't asked for again")
    func tickedItemsCount() {
        let summary = WeekShoppingSummary(items: [line("onion", 1)], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("onion", 1, checked: true)])

        #expect(plan.candidates.isEmpty)
    }

    @Test("The same name in another unit is a different line, as on the list")
    func otherUnitIsAnotherLine() {
        let summary = WeekShoppingSummary(items: [line("milk", 500, "ml")], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Milk", 2, "cups")])

        #expect(plan.candidates == [line("milk", 500, "ml")])
    }

    @Test("Several list lines with the same name and unit add up")
    func listLinesAddUp() {
        let summary = WeekShoppingSummary(items: [line("egg", 6)], mealsCovered: 2, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Egg", 2), listItem("egg", 3)])

        #expect(plan.candidates == [line("egg", 1)])
    }

    @Test("Card detail counts items, meals and what's at home")
    func cardDetail() {
        let one = WeekGroceryPlan(summary: summary(["Onion"], meals: 1), kitchenNames: [])
        #expect(one.cardDetail == "1 item for 1 planned meal")

        let many = WeekGroceryPlan(summary: summary(["Onion", "Rice", "Egg"], meals: 3), kitchenNames: ["egg"])
        #expect(many.cardDetail == "2 items for 3 planned meals · 1 at home")
    }

    @Test("Unit spellings of one thing are one line, so the list's amount is counted once")
    func unitSynonymsAreOneLine() {
        let summary = WeekShoppingSummary(items: [line("flour", 200, "g"), line("flour", 100, "grams")],
                                          mealsCovered: 2, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Flour", 200, "g")])

        #expect(plan.candidates == [line("flour", 100, "g")])
    }

    @Test("A week needing more than a line can hold asks for the most a line holds, once",
          arguments: [("chicken", 150_000, "g", 99_999), ("egg", 1500, "", 999)])
    func bigWeeksCapAtWhatALineHolds(name: String, needed: Int, unit: String, held: Int) {
        let summary = WeekShoppingSummary(items: [line(name, needed, unit)], mealsCovered: 3, missingRecipeNames: [])

        let empty = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [])
        #expect(empty.candidates == [line(name, held, unit)])

        let full = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem(name, held, unit)])
        #expect(full.candidates.isEmpty)
    }

    @Test("600 g on the list and 1,200 g planned asks for the other 600 g, then the card goes")
    func weightsPast999AreAskedForInFull() {
        let summary = WeekShoppingSummary(items: [line("chicken", 1200, "g")], mealsCovered: 2, missingRecipeNames: [])

        let partly = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("chicken", 600, "g")])
        #expect(partly.candidates == [line("chicken", 600, "g")])

        let covered = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("chicken", 1200, "g")])
        #expect(covered.candidates.isEmpty)
    }

    @Test("After Not now, the card comes back only when the plan needs something new")
    func notNowHoldsUntilThePlanNeedsMore() {
        let twoThings = WeekShoppingSummary(items: [line("onion", 1), line("rice", 1)], mealsCovered: 2, missingRecipeNames: [])
        let dismissed = WeekGroceryPlan(summary: twoThings, kitchenNames: [], listItems: [])
        #expect(dismissed.needsMore(than: nil))
        #expect(!dismissed.needsMore(than: dismissed))

        // Fewer of the same things (e.g. rice added by hand) → still hidden.
        let fewer = WeekGroceryPlan(summary: twoThings, kitchenNames: [], listItems: [listItem("rice", 1)])
        #expect(!fewer.needsMore(than: dismissed))

        // A newly planned dinner needs something else → the card is back.
        let more = WeekShoppingSummary(items: [line("onion", 1), line("rice", 1), line("lime", 1)], mealsCovered: 3, missingRecipeNames: [])
        #expect(WeekGroceryPlan(summary: more, kitchenNames: [], listItems: []).needsMore(than: dismissed))
        #expect(!WeekGroceryPlan.empty.needsMore(than: nil))
    }

    /// Lines already on the list, how much the week needs, and what should be left to buy.
    private static let partlyBought: [(bought: [ShoppingListModel], needs: Int, unit: String, toBuy: Int)] = [
        ([ShoppingListModel(name: "Courgette", isChecked: true, quantity: 1)], 3, "", 2),
        ([ShoppingListModel(name: "Courgette", isChecked: true, quantity: 2)], 5, "", 3),
        ([ShoppingListModel(name: "Zucchini", isChecked: true, quantity: 2)], 5, "", 3),
        ([ShoppingListModel(name: "Courgette", isChecked: true, quantity: 2, isRecurring: true)], 5, "", 3),
        ([ShoppingListModel(name: "Courgette", isChecked: true, quantity: 500, unit: "grams")], 1200, "g", 700),
        ([ShoppingListModel(name: "Zucchini", isChecked: true, quantity: 1),
          ShoppingListModel(name: "Courgette", isChecked: true, quantity: 1)], 5, "", 3),
    ]

    @MainActor @Test("A top-up of a bought food goes on its own line to buy, and the plan then asks for nothing more",
                     arguments: partlyBought.indices)
    func topUpOfATickedLineIsToBuy(row: Int) {
        let (bought, needs, unit, toBuy) = Self.partlyBought[row]
        let shopping = makeShopping(bought)
        let summary = WeekShoppingSummary(items: [line("courgette", needs, unit)], mealsCovered: 1, missingRecipeNames: [])

        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: nil))

        #expect(shopping.items.prefix(bought.count).map(\.id) == bought.map(\.id))
        #expect(shopping.items.prefix(bought.count).map(\.quantity) == bought.map(\.quantity))
        #expect(shopping.items.prefix(bought.count).allSatisfy { $0.isChecked })
        #expect(shopping.items.dropFirst(bought.count).map(\.quantity) == [toBuy])
        #expect(shopping.items.last?.isChecked == false)
        #expect(shopping.items.last?.isRecurring == false)
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).candidates.isEmpty)
    }

    @MainActor @Test("The line to buy keeps the bought one's stores and aisle, so a store filter still shows it")
    func topUpOfATickedLineKeepsItsStoresAndAisle() {
        let bought = ShoppingListModel(name: "Onion", isChecked: true, quantity: 2, category: "Snacks", stores: ["Lidl"])
        let shopping = makeShopping([bought])
        let summary = WeekShoppingSummary(items: [line("onion", 5)], mealsCovered: 1, missingRecipeNames: [])

        WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: nil)

        #expect(shopping.items.map(\.stores) == [["Lidl"], ["Lidl"]])
        #expect(shopping.items.last?.category == shopping.items.first?.category)
    }

    /// Onion lines on the list while the plan needs 5 and the list shows `showing`.
    struct StoreCase: CustomTestStringConvertible {
        let listed: [(quantity: Int, isTicked: Bool, stores: [String])], showing: String?
        let quantities: [Int], stores: [[String]]
        var testDescription: String { "\(listed), showing \(showing ?? "all")" }
    }

    @MainActor @Test("Adding the plan while the list shows one store puts what's missing on a line there", arguments: [
        // The only line is hidden, to buy or bought: it stays as it is.
        StoreCase(listed: [(2, false, ["Tesco"])], showing: "Lidl", quantities: [2, 3], stores: [["Tesco"], []]),
        StoreCase(listed: [(2, true, ["Tesco"])], showing: "Lidl", quantities: [2, 3], stores: [["Tesco"], []]),
        // Bought here and to buy at a hidden store: what's bought stays ticked.
        StoreCase(listed: [(1, true, ["Lidl"]), (1, false, ["Tesco"])], showing: "Lidl",
                  quantities: [1, 1, 3], stores: [["Lidl"], ["Tesco"], ["Lidl"]]),
        // Two to buy: the one on screen takes it, though the hidden one comes first.
        StoreCase(listed: [(1, false, ["Tesco"]), (1, false, ["Lidl"])], showing: "Lidl",
                  quantities: [1, 4], stores: [["Tesco"], ["Lidl"]]),
        // On screen already, or every store showing: that line takes it.
        StoreCase(listed: [(2, false, ["Lidl"])], showing: "Lidl", quantities: [5], stores: [["Lidl"]]),
        StoreCase(listed: [(2, false, [])], showing: "Lidl", quantities: [5], stores: [[]]),
        StoreCase(listed: [(2, false, ["Tesco"])], showing: nil, quantities: [5], stores: [["Tesco"]])
    ])
    func addingThePlanAtAStoreShowsWhatsMissingThere(_ store: StoreCase) {
        let shopping = makeShopping(store.listed.map {
            ShoppingListModel(name: "Onion", isChecked: $0.isTicked, quantity: $0.quantity, stores: $0.stores)
        })
        let summary = WeekShoppingSummary(items: [line("onion", 5)], mealsCovered: 1, missingRecipeNames: [])

        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: store.showing))

        #expect(shopping.items.map(\.quantity) == store.quantities)
        #expect(shopping.items.map(\.stores) == store.stores)
        #expect(shopping.items.prefix(store.listed.count).map(\.isChecked) == store.listed.map(\.isTicked))
        #expect(shopping.items.last?.isChecked == false)
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).candidates.isEmpty)
    }

    @Test("Put away moves ticked one-off items, not staples or what's still to buy")
    func putAwayPicksTickedOneOffs() {
        let items = [
            listItem("Onion", 1, checked: true),
            listItem("Rice", 1),
            ShoppingListModel(name: "Milk", isChecked: true, isRecurring: true),
        ]
        #expect(ShoppingListModel.boughtToPutAway(items) == ["Onion"])
    }

    @MainActor @Test("After a shop is put away, the plan doesn't ask for it again")
    func putAwayStopsThePlanAskingAgain() {
        let shopping = makeShopping()
        let kitchen = KitchenInventoryManager(storage: LocalStore(userDefaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard),
                                              kitchenStore: InMemoryKitchenStore())
        let summary = WeekShoppingSummary(items: [line("onion", 2)], mealsCovered: 1, missingRecipeNames: [])
        WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: nil)
        shopping.toggleItem(at: 0)

        kitchen.putAway(ShoppingListModel.boughtToPutAway(shopping.items))
        shopping.clearChecked(ids: Set(shopping.items.map(\.id)))
        let after = WeekGroceryPlan(summary: summary, kitchenNames: kitchen.items.map(\.name), listItems: shopping.items)

        #expect(shopping.items.isEmpty)
        #expect(kitchen.hasItem("onion"))
        #expect(after.candidates.isEmpty)
    }

    @MainActor @Test("Put away skips what's already at home and blank names")
    func putAwaySkipsDuplicates() {
        let kitchen = KitchenInventoryManager(storage: LocalStore(userDefaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard),
                                              kitchenStore: InMemoryKitchenStore())
        kitchen.putAway(["Onion"])
        kitchen.putAway(["onion ", "  ", "Rice"])

        #expect(kitchen.items.map { $0.name }.sorted() == ["Onion", "Rice"])
    }

    @MainActor
    private func makeShopping(_ items: [ShoppingListModel] = []) -> ShoppingListManager {
        let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard
        return ShoppingListManager(storage: LocalStore(userDefaults: defaults), shoppingListStore: InMemoryShoppingListStore(items))
    }

    @MainActor @Test("Adding tops the list up to what the plan needs, and adding again changes nothing")
    func addingTwiceNeverDoubles() {
        let shopping = makeShopping()
        shopping.addItem(name: "Onion", quantity: 1, unit: "", category: nil)
        let summary = WeekShoppingSummary(items: [line("onion", 3), line("rice", 1)], mealsCovered: 2, missingRecipeNames: [])

        WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items).add(to: shopping, at: nil)
        let again = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: shopping.items)
        again.add(to: shopping, at: nil)

        let quantities = Dictionary(uniqueKeysWithValues: shopping.items.map { ($0.name.lowercased(), $0.quantity) })
        #expect(quantities == ["onion": 3, "rice": 1])
        #expect(again.candidates.isEmpty)
    }

    @Test("Spoonfuls of one food under its UK and US names ask for one, and a listed one covers them")
    func spoonfulsUnderTwoNamesAskForOne() {
        let spoonfuls = ["Bicarbonate Of Soda", "Baking Soda"].map {
            WeekShoppingSummary.Item(name: $0, quantity: 1, unit: "", isCupboardMeasure: true)
        }
        let summary = WeekShoppingSummary(items: spoonfuls, mealsCovered: 2, missingRecipeNames: [])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: []).candidates.map(\.quantity) == [1])
        #expect(WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Baking Soda", 1)]).candidates.isEmpty)
    }

    private func spoonful(_ name: String) -> WeekShoppingSummary.Item {
        WeekShoppingSummary.Item(name: name, quantity: 1, unit: "", isCupboardMeasure: true)
    }

    @Test("A spoonful is covered by the plan's own weight or volume of that food, in either order")
    func aSpoonfulIsCoveredByThePlansOwnAmount() {
        for items in [[spoonful("Olive Oil"), line("Olive Oil", 500, "ml")],
                      [line("Olive Oil", 500, "ml"), spoonful("Olive Oil")]] {
            let summary = WeekShoppingSummary(items: items, mealsCovered: 2, missingRecipeNames: [])
            let plan = WeekGroceryPlan(summary: summary, kitchenNames: [])
            #expect(plan.candidates == [line("Olive Oil", 500, "ml")])
            #expect(plan.skippedOnList == 0)
            #expect(plan.skippedInKitchen == 0)
        }
    }

    /// "garlic, smoked" names a kind; the ordinary cloves it adds up with still cover the spoonful.
    @Test("A spoonful is covered when only some of the amount names another kind, whatever comes first", arguments: [
        ["garlic, minced", "garlic, smoked"], ["garlic, smoked", "garlic, minced"],
    ])
    func anOrdinaryAmountCoversASpoonfulBesideAnotherKind(cloves: [String]) {
        let lines = [Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced")]
            + cloves.map { Ingredient(baseQuantity: 3, unit: "clove", name: $0) }
        for ingredients in [lines, lines.reversed()] {
            #expect(planned(ingredients).candidates == [line("Garlic", 6, "clove")])
        }
    }

    @Test("Cloves the recipe would swap for powder cover a spoonful of garlic on their own")
    func clovesWithASwapCoverASpoonful() {
        let lines = [Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced"),
                     Ingredient(baseQuantity: 3, unit: "clove", name: "garlic (or 1 tsp garlic powder)")]
        for ingredients in [lines, lines.reversed()] {
            #expect(planned(ingredients).candidates == [line("Garlic", 3, "clove")])
        }
    }

    @Test("Garlic cloves or powder add up with garlic, and garlic powder at home doesn't cover them")
    func garlicOrPowderIsOneRowWithGarlic() {
        let lines = [Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced"),
                     Ingredient(baseQuantity: 3, unit: "", name: "garlic cloves or 1 tsp garlic powder"),
                     Ingredient(baseQuantity: 2, unit: "clove", name: "garlic, or 1 tsp garlic powder")]
        for ingredients in [lines, lines.reversed()] {
            #expect(planned(ingredients).candidates == [line("Garlic", 5, "clove")])
        }
        #expect(planned(lines, atHome: ["Garlic"]).candidates.isEmpty)
        #expect(planned(lines, atHome: ["Garlic Powder"]).candidates == [line("Garlic", 5, "clove")])
    }

    @Test("Garlic cloves counted or weighed are one row with cloves and spoonfuls of garlic, and garlic cloves at home cover them")
    func garlicNamedByTheCloveIsOneRow() {
        let lines = [Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced"),
                     Ingredient(baseQuantity: 2, unit: "", name: "garlic cloves, crushed"),
                     Ingredient(baseQuantity: 30, unit: "g", name: "peeled garlic cloves"),
                     Ingredient(baseQuantity: 3, unit: "clove", name: "garlic")]
        for ingredients in [lines, lines.reversed()] {
            #expect(planned(ingredients).candidates == [line("Garlic", 11, "clove")])
        }
        for atHome in ["Garlic Cloves", "garlic clove"] {
            let plan = planned(lines, atHome: [atHome])
            #expect(plan.candidates.isEmpty)
            #expect(plan.skippedInKitchen == 1)
        }
    }

    @Test("Garlic worded another way covers a spoonful of garlic, and a bulb or peeled cloves at home cover garlic")
    func garlicWordedAnotherWayIsOneRow() {
        let spoonful = Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced")
        let cloves = [Ingredient(baseQuantity: 3, unit: "clove", name: "garlic, thickly sliced"),
                      Ingredient(baseQuantity: 2, unit: "", name: "plump garlic cloves peeled and chopped")]
        #expect(planned([spoonful] + cloves).candidates == [line("Garlic", 5, "clove")])
        #expect(planned([spoonful, Ingredient(baseQuantity: 1, unit: "", name: "garlic bulb")]).candidates == [line("Garlic", 1, "head")])
        for atHome in ["Garlic Bulb", "Head of garlic", "Peeled Garlic Cloves", "Whole Garlic", "Large garlic cloves", "Fresh Garlic"] {
            #expect(planned(cloves, atHome: [atHome]).candidates.isEmpty)
        }
        for atHome in ["Roasted Garlic Bulb", "Black Garlic Cloves", "Garlic Bread", "Garlic Powder", "Frozen Garlic Bulbs", "Garlic And Cloves", "Cloves", "Whole Cloves"] {
            #expect(planned(cloves, atHome: [atHome]).candidates == [line("Garlic", 5, "clove")])
        }
    }

    /// Dried and drained cloves are listed as "Garlic Cloves", so nothing else tells them from fresh garlic.
    @Test("Garlic at home doesn't hide cloves of another kind, nor a jar of them", arguments: [
        (3, "", "frozen garlic cloves"), (100, "g", "frozen garlic cloves"), (3, "", "garlic cloves, drained"),
        (3, "", "dried garlic cloves"), (3, "", "garlic cloves, roasted"), (1, "jar", "garlic cloves"),
    ])
    func garlicAtHomeDoesNotHideOtherCloves(amount: Double, unit: String, name: String) {
        let ingredient = Ingredient(baseQuantity: amount, unit: unit, name: name)
        #expect(planned([ingredient], atHome: ["Garlic"]).candidates.count == 1)
        #expect(planned([ingredient, Ingredient(baseQuantity: 2, unit: "", name: "garlic")]).candidates.count == 2)
    }

    @Test("Garlic by weight or by the inch is one row with cloves and spoonfuls of it")
    func garlicByWeightOrLengthIsOneRow() {
        let lines = [Ingredient(baseQuantity: 1, unit: "tsp", name: "garlic, minced"),
                     Ingredient(baseQuantity: 14.2, unit: "g", name: "garlic, cut into small triangles"),
                     Ingredient(baseQuantity: 2, unit: "inch", name: "garlic"),
                     Ingredient(baseQuantity: 4, unit: "cloves", name: "garlic, crushed")]
        for ingredients in [lines, lines.reversed()] {
            #expect(planned(ingredients).candidates.map { "\($0.name) \($0.quantity)" } == ["Garlic 9"])
        }
        for amount in lines[1...2] {
            #expect(planned([lines[0], amount]).candidates.map(\.unit) == ["clove"])
        }
    }

    @Test("A spoonful stays to buy when all of the amount names another kind, or the spoonful does", arguments: [
        (["sugar"], ["sugar, brown", "sugar, brown"]), (["sugar, brown"], ["sugar", "sugar"]),
        (["sugar", "sugar, brown"], ["sugar", "sugar"]), (["sugar, brown", "sugar"], ["sugar", "sugar"]),
    ] as [([String], [String])])
    func anotherKindNeverCoversASpoonful(spoonfuls: [String], amounts: [String]) {
        let ingredients = spoonfuls.map { Ingredient(baseQuantity: 1, unit: "tbsp", name: $0) }
            + amounts.map { Ingredient(baseQuantity: 100, unit: "g", name: $0) }
        #expect(planned(ingredients).candidates == [line("Sugar", 1, ""), line("Sugar", 200, "g")])
    }

    /// The plan for one dinner per ingredient, in that order.
    private func planned(_ ingredients: [Ingredient], atHome: [String] = []) -> WeekGroceryPlan {
        let recipes = ingredients.map { TestFixtures.recipe(ingredients: [$0]) }
        let meals = recipes.map {
            MealPlanModel(recipeId: $0.id, recipeName: $0.name, date: Date(timeIntervalSince1970: 0), mealTime: .dinner,
                          servings: $0.baseServings, isCompleted: false)
        }
        return WeekGroceryPlan(summary: WeekShoppingSummary(meals: meals, recipes: recipes), kitchenNames: atHome)
    }

    @Test("A spoonful is covered by a weight or volume of the food on the list, to buy or bought", arguments: [false, true])
    func aSpoonfulIsCoveredByTheList(isTicked: Bool) {
        let summary = WeekShoppingSummary(items: [spoonful("Olive Oil")], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(
            summary: summary, kitchenNames: [], listItems: [listItem("Olive Oil", 500, "ml", checked: isTicked)])
        #expect(plan.candidates.isEmpty)
        #expect(plan.skippedOnList == 1)
    }

    @Test("A spoonful isn't covered by another food, nor an amount by the same food in another unit")
    func aSpoonfulOfAnotherFoodIsStillToBuy() {
        let items = [spoonful("Caster Sugar"), line("White Sugar", 200, "g"), line("Flour", 2, "cups")]
        let summary = WeekShoppingSummary(items: items, mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Flour", 200, "g")])
        #expect(plan.candidates.map(\.name) == ["Caster Sugar", "White Sugar", "Flour"])
    }

    @Test("A spoonful stays to buy when the plan's amount is covered by a food that isn't quite the same")
    func aSpoonfulNeedsAnAmountThatEndsUpListed() {
        let summary = WeekShoppingSummary(
            items: [line("White Sugar", 200, "g"), spoonful("White Sugar")], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Caster Sugar", 200, "g")])
        #expect(plan.candidates == [line("White Sugar", 1)])
    }

    @Test("Dried and fresh of one herb both reach the plan")
    func driedAndFreshAreBothToBuy() {
        let recipe = TestFixtures.recipe(ingredients: [
            Ingredient(baseQuantity: 1, unit: "tbsp", name: "dried mint"), Ingredient(baseQuantity: 1, unit: "bunch", name: "mint"),
        ])
        let items = recipe.ingredients.compactMap { RecipeShoppingList.item(from: $0) }
        let plan = WeekGroceryPlan(
            summary: WeekShoppingSummary(items: items, mealsCovered: 1, missingRecipeNames: []), kitchenNames: [])
        #expect(plan.candidates == [line("Dried Mint", 1), line("Mint", 1, "bunch")])
    }

    @Test("After Not now, a spoonful that loses its cover doesn't bring the card back")
    func aDismissedSpoonfulStaysDismissed() {
        let both = WeekShoppingSummary(
            items: [line("Olive Oil", 500, "ml"), spoonful("Olive Oil")], mealsCovered: 2, missingRecipeNames: [])
        let left = WeekShoppingSummary(items: [spoonful("Olive Oil")], mealsCovered: 1, missingRecipeNames: [])
        let dismissed = WeekGroceryPlan(summary: both, kitchenNames: [])
        let now = WeekGroceryPlan(summary: left, kitchenNames: [])
        #expect(now.candidates == [line("Olive Oil", 1)])
        #expect(!now.needsMore(than: dismissed))
    }

    @Test("Empty plan has nothing to add")
    func emptyPlan() {
        #expect(WeekGroceryPlan.empty.candidates.isEmpty)
    }

    @Test("A UK name in the recipe matches the US name at home")
    func matchesUKAndUSNames() {
        let plan = WeekGroceryPlan(summary: summary(["Courgettes", "Spring Onions", "Rice"]),
                                   kitchenNames: ["Zucchini", "Green Onion"])

        #expect(plan.candidates.map(\.name) == ["Rice"])
        #expect(plan.skippedInKitchen == 2)
    }

    /// The catalogue offers "Ginger Powder"; recipes write "ground ginger". Fresh ginger is another thing to buy.
    @Test("Ginger powder at home covers ground ginger, not the fresh root", arguments: [
        ("Ginger Powder", "Ground Ginger"), ("Ground Ginger", "Ginger Powder"),
    ])
    func gingerPowderAtHomeCoversGroundGinger(kitchen: String, needed: String) {
        let plan = WeekGroceryPlan(summary: summary([needed, "Ginger"]), kitchenNames: [kitchen])

        #expect(plan.candidates.map(\.name) == ["Ginger"])
        #expect(plan.skippedInKitchen == 1)
    }

    @Test("A food at home counts once, however many ways the recipes write it", arguments: [
        ([("Bay Leaf", ""), ("Bay Leaves", "")], ["Bay leaves"]),
        ([("Bay Leaf", ""), ("Small Bay Leaves", ""), ("Medium Bay Leaf", "")], ["Bay Leaf"]),
        ([("Courgette", ""), ("Zucchini", "")], ["Courgettes"]),
        ([("Olive Oil", ""), ("Olive Oil", "ml")], ["Olive oil", "Extra virgin olive oil"]),
    ])
    func aFoodAtHomeCountsOnce(needed: [(name: String, unit: String)], kitchen: [String]) {
        let items = needed.map { line($0.name, 1, $0.unit) } + [line("Rice", 200, "g")]
        let plan = WeekGroceryPlan(
            summary: WeekShoppingSummary(items: items, mealsCovered: 2, missingRecipeNames: []), kitchenNames: kitchen)

        #expect(plan.candidates.map(\.name) == ["Rice"])
        #expect(plan.cardDetail == "1 item for 2 planned meals · 1 at home")
    }

    /// The buy name drops "fresh", so the plan can't tell which leaf the recipe means: ask for it.
    @Test("Dried bay leaves at home leave a recipe's bay leaves to buy")
    func driedBayAtHomeLeavesBayToBuy() {
        let plan = WeekGroceryPlan(summary: summary(["Bay Leaves"]), kitchenNames: ["Dried bay leaves"])

        #expect(plan.candidates.map(\.name) == ["Bay Leaves"])
        #expect(plan.skippedInKitchen == 0)
    }

    @Test("Bay leaves of any size add up on one line")
    func bayLeavesOfAnySizeAddUp() {
        let items = [line("Bay Leaf", 1), line("Small Bay Leaves", 2), line("Medium Bay Leaf", 2)]
        let plan = WeekGroceryPlan(
            summary: WeekShoppingSummary(items: items, mealsCovered: 3, missingRecipeNames: []), kitchenNames: [])

        #expect(plan.candidates == [line("Bay Leaf", 5)])
    }

    /// Lines saved before sizes were dropped still count, and so does a bag of onions at home.
    @Test("An onion of any size on the list or at home covers the plan's")
    func onionsOfAnySizeCoverThePlan() {
        let needed = WeekShoppingSummary(items: [line("Onion", 5), line("Red Onion", 1)], mealsCovered: 3, missingRecipeNames: [])

        let partlyListed = WeekGroceryPlan(summary: needed, kitchenNames: ["Red onions"], listItems: [listItem("Medium Onion", 2)])
        #expect(partlyListed.candidates == [line("Onion", 3)])

        let atHome = WeekGroceryPlan(summary: needed, kitchenNames: ["Onions"])
        #expect(atHome.candidates == [line("Red Onion", 1)])
    }

    @Test("Eggs at home cover a recipe's one egg, and one egg listed counts toward the eggs")
    func eggsAtHomeCoverOneEgg() {
        let needed = WeekShoppingSummary(items: [line("Egg", 1), line("Eggs", 3)], mealsCovered: 2, missingRecipeNames: [])

        let atHome = WeekGroceryPlan(summary: needed, kitchenNames: ["Eggs"])
        #expect(atHome.candidates.isEmpty)
        #expect(atHome.skippedInKitchen == 1)

        let listed = WeekGroceryPlan(summary: needed, kitchenNames: [], listItems: [listItem("Eggs", 1)])
        #expect(listed.candidates == [line("Egg", 3)])
    }

    /// Put away, a tin is "Tomatoes" too.
    @Test("Tomatoes at home leave a recipe's fresh tomato to buy")
    func tinsAtHomeLeaveAFreshTomatoToBuy() {
        let plan = WeekGroceryPlan(summary: summary(["Tomato"]), kitchenNames: ["Tomatoes"])

        #expect(plan.candidates.map(\.name) == ["Tomato"])
    }

    @Test("Black pepper at home isn't the peppers the plan needs; mince at home isn't beef mince")
    func differentFoodsStillToBuy() {
        let plan = WeekGroceryPlan(summary: summary(["Peppers", "Ground Beef"]), kitchenNames: ["Pepper", "Mince"])

        #expect(plan.candidates.map(\.name) == ["Peppers", "Ground Beef"])
    }

    @Test("Salt and vinegar crisps at home aren't the salt the plan needs")
    func foodContainingAMappedNameStillToBuy() {
        let plan = WeekGroceryPlan(summary: summary(["Salt", "Rice"]),
                                   kitchenNames: ["Sea salt and vinegar crisps", "Rice"])

        #expect(plan.candidates.map(\.name) == ["Salt"])
        #expect(plan.skippedInKitchen == 1)
    }

    @Test("Salmon fillets at home are the salmon the plan needs")
    func pluralOfAMappedNameAtHome() {
        let plan = WeekGroceryPlan(summary: summary(["Salmon", "Rice"]), kitchenNames: ["Salmon fillets"])

        #expect(plan.candidates.map(\.name) == ["Rice"])
        #expect(plan.skippedInKitchen == 1)
    }

    @Test("A list line under the other name counts toward the same food")
    func listLineUnderTheOtherName() {
        let summary = WeekShoppingSummary(items: [line("Courgette", 2)], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Zucchini", 2)])

        #expect(plan.candidates.isEmpty)
        #expect(plan.skippedOnList == 1)
    }

    private static let saltAndPepper = [
        "salt and pepper, to taste", "salt and freshly ground black pepper", "sea salt and black pepper", "salt", "black pepper, freshly ground",
    ].map { Ingredient(baseQuantity: 0, unit: "", name: $0) }

    @Test("Recipes that name salt and pepper together or apart ask for one of each")
    func saltAndPepperIsOneOfEach() {
        #expect(planned(Self.saltAndPepper).candidates == [line("Salt", 1), line("Black Pepper", 1)])
    }

    @Test("Salt at home leaves the pepper to buy")
    func saltAtHomeLeavesThePepper() {
        #expect(planned(Self.saltAndPepper, atHome: ["Salt"]).candidates == [line("Black Pepper", 1)])
    }

    @Test("A \"Salt And Pepper\" row from before still counts as both at home")
    func anOldSaltAndPepperRowAtHomeCoversBoth() {
        let plan = planned(Self.saltAndPepper, atHome: ["Salt And Pepper"])
        #expect(plan.candidates.isEmpty)
        #expect(plan.skippedInKitchen == 2)
    }

    @Test("A \"Salt And Pepper\" row from before still counts as both on the list, to buy or bought", arguments: [false, true])
    func anOldSaltAndPepperRowOnTheListCoversBoth(isTicked: Bool) {
        let summary = WeekShoppingSummary(items: [spoonful("Salt"), spoonful("Black Pepper")], mealsCovered: 1, missingRecipeNames: [])
        let plan = WeekGroceryPlan(summary: summary, kitchenNames: [], listItems: [listItem("Salt And Pepper", 1, checked: isTicked)])
        #expect(plan.candidates.isEmpty)
    }

    @Test("Food named after salt and pepper at home is neither")
    func saltAndPepperCrispsCoverNeither() {
        let plan = planned(Self.saltAndPepper, atHome: ["Salt And Pepper Crisps", "Salt & Pepper Halloumi"])
        #expect(plan.candidates.map(\.name) == ["Salt", "Black Pepper"])
    }

    @Test("Food flavoured with seasonings at home doesn't hide the plain food")
    func flavouredButterAtHomeLeavesTheButter() {
        let butter = [Ingredient(baseQuantity: 250, unit: "g", name: "butter")]
        #expect(planned(butter, atHome: ["Butter, Garlic Powder & Parsley"]).candidates.map(\.name) == ["Butter"])
    }
}
