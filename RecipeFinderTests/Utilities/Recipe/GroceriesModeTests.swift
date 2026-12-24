import Foundation
import Testing
@testable import RecipeFinder

/// Kitchen you can find (owner 2026-11-17): Groceries opens on To buy, At home is one tap away and remembered.
@Suite("GroceriesMode")
struct GroceriesModeTests {

    @Test func opensOnTheShoppingList() {
        #expect(GroceriesMode.defaultMode == .toBuy)
    }

    @Test func sidesReadToBuyThenAtHome() {
        #expect(GroceriesMode.allCases.map(\.title) == ["To buy", "At home"])
    }

    /// The choice is stored under these strings; renaming one would drop a cook back on To buy.
    @Test func storedValuesStayStable() {
        #expect(GroceriesMode.modeKey == "groceries.mode")
        #expect(GroceriesMode.allCases.map(\.rawValue) == ["toBuy", "atHome"])
        #expect(GroceriesMode(rawValue: "atHome") == .atHome)
    }

    @Test func searchFieldSaysWhereItAdds() {
        #expect(GroceriesMode.toBuy.searchPlaceholder == "Add or search groceries…")
        #expect(GroceriesMode.atHome.searchPlaceholder == "Add to your kitchen…")
        #expect(GroceriesMode.toBuy.listName == "groceries")
        #expect(GroceriesMode.atHome.listName == "kitchen")
    }

    /// Like Recipes' toggle: hidden while suggestions show, which already say where they add.
    @Test(arguments: [(false, true), (true, false)])
    func switchHidesWhileSearching(isSearching: Bool, shows: Bool) {
        #expect(GroceriesMode.showsModePicker(isSearching: isSearching) == shows)
    }

    @Test(arguments: [
        (GroceriesMode.toBuy, true, false, true),
        (.toBuy, false, false, false),
        (.toBuy, true, true, false),
        (.atHome, true, false, false),
        (.atHome, false, false, false)
    ])
    func storeFilterBelongsToTheShoppingList(mode: GroceriesMode, hasStores: Bool, isSearching: Bool, shows: Bool) {
        #expect(GroceriesMode.showsStoreFilter(mode: mode, hasStores: hasStores, isSearching: isSearching) == shows)
    }

    @Test(arguments: [
        ("Milk", ["milk"], true),
        ("  Eggs ", ["Eggs"], true),
        ("Butter", ["Milk", "Eggs"], false),
        ("Milk", [], false),
        // One food under its UK/US name, singular or catalogue plural (`IngredientNormalizer.strictFoodKey`).
        ("Zucchini", ["Courgettes"], true),
        ("aubergine", ["Eggplants"], true),
        ("Chickpea", ["Chickpeas"], true),
        // Different foods stay apart, so the ✓ never blocks adding one.
        ("Carrots", ["carrot"], false),
        ("Dark soy sauce", ["Light soy sauce"], false),
        ("Salt", ["Sea salt and vinegar crisps"], false),
        ("Salmon", ["Smoked salmon fillet"], false),
        ("Flour", ["00 flour"], false),
        ("Peppers", ["Pepper"], false),
        ("Ground Beef", ["Mince"], false)
    ])
    func knowsWhatIsAlreadyOnTheList(name: String, names: [String], expected: Bool) {
        #expect(GroceriesMode.contains(name, in: names) == expected)
    }

    @Test("A food whose one line is at another store can still be added while a store shows", arguments: [
        ("Lidl", ["Eggs", "Tea"]), ("Tesco", ["Milk", "Tea"]), (nil, ["Eggs", "Milk", "Tea"])
    ] as [(String?, [String])])
    func onlyFoodsOnScreenCountAsAdded(store: String?, names: [String]) {
        let items = [
            ShoppingListModel(name: "Eggs", stores: ["Lidl"]), ShoppingListModel(name: "Milk", stores: ["Tesco"]),
            ShoppingListModel(name: "Tea")
        ]
        #expect(GroceriesMode.listedNames(items, at: store) == names)
    }

    // MARK: Adding from the header field

    @Test func toBuyAddsToTheShoppingList() {
        #expect(GroceriesMode.toBuy.add("  Milk ", kitchenNames: ["Milk"]) == .shopping("Milk"))
    }

    @Test func atHomeAddsToTheKitchen() {
        #expect(GroceriesMode.atHome.add(" Saffron ", kitchenNames: ["Eggs"]) == .kitchen("Saffron"))
    }

    /// The kitchen add toggles: re-adding a name it already holds must keep that item, not remove it.
    @Test func atHomeKeepsAnItemAlreadyInTheKitchen() {
        #expect(GroceriesMode.atHome.add("eggs", kitchenNames: ["Eggs"]) == .alreadyInKitchen)
    }

    /// "Zucchini" typed while "Courgettes" is at home is the same food: keep it, don't toggle in a second one.
    @Test func atHomeKeepsTheSameFoodUnderItsOtherName() {
        #expect(GroceriesMode.atHome.add("zucchini", kitchenNames: ["Courgettes"]) == .alreadyInKitchen)
    }

    @Test func atHomeAddsADifferentFoodWithASharedWord() {
        #expect(GroceriesMode.atHome.add("Light soy sauce", kitchenNames: ["Dark soy sauce"]) == .kitchen("Light soy sauce"))
    }

    @Test(arguments: GroceriesMode.allCases)
    func blankAddsNothing(mode: GroceriesMode) {
        #expect(mode.add("   ", kitchenNames: []) == .nothing)
    }

    // MARK: Arriving from elsewhere

    /// The expiry reminder is about the kitchen; the groceries reminder and the shopping badge are about the list.
    @Test(arguments: [
        ("expiry", GroceriesMode.atHome),
        ("groceries-reminder", .toBuy),
        (nil, .toBuy)
    ] as [(String?, GroceriesMode)])
    func opensTheSideTheReminderIsAbout(type: String?, side: GroceriesMode) {
        #expect(GroceriesMode.side(openedBy: type) == side)
    }

    /// A `type` that names a side by its raw value opens that side.
    @Test(arguments: GroceriesMode.allCases)
    func opensTheSideATypeNames(mode: GroceriesMode) {
        #expect(GroceriesMode.side(openedBy: mode.rawValue) == mode)
    }

    /// The tab root stores the side directly instead of observing the key with `@AppStorage`: a root that observes
    /// UserDefaults re-renders every tab on any defaults write (a11y audit, 2026-11-17). Groceries' own
    /// `@AppStorage` reads what's stored here.
    @Test func remembersTheSideAReminderOpens() throws {
        let defaults = try #require(UserDefaults(suiteName: "GroceriesModeTests.\(UUID().uuidString)"))
        GroceriesMode.rememberSide(openedBy: NotificationKind.expiry.rawValue, in: defaults)
        #expect(defaults.string(forKey: GroceriesMode.modeKey) == "atHome")
        GroceriesMode.rememberSide(openedBy: nil, in: defaults)
        #expect(defaults.string(forKey: GroceriesMode.modeKey) == "toBuy")
    }


    // MARK: To buy layout (design pass 2026-11-28, Screen rules 1 and 6)

    /// One card above the list at a time, and the plan's card comes first.
    @Test(arguments: [
        (true, true, GroceriesMode.ContextCard.fromPlan),
        (true, false, .fromPlan),
        (false, true, .stillGot)
    ] as [(Bool, Bool, GroceriesMode.ContextCard)])
    func showsOneContextCardPlanFirst(showsPlan: Bool, hasStillGot: Bool, expected: GroceriesMode.ContextCard) {
        #expect(GroceriesMode.contextCard(showsPlan: showsPlan, hasStillGot: hasStillGot) == expected)
    }

    @Test func showsNoCardWhenNothingAsks() {
        #expect(GroceriesMode.contextCard(showsPlan: false, hasStillGot: false) == nil)
    }

    /// "0/5 completed" is an empty zero: the bar waits for the first tick.
    @Test(arguments: [(0, false), (1, true), (5, true)])
    func progressShowsFromTheFirstTick(checkedCount: Int, shows: Bool) {
        #expect(GroceriesMode.showsProgress(checkedCount: checkedCount) == shows)
    }

    // MARK: Screen rules moved out of `KitchenShoppingView` (2026-12-21)

    /// A renamed or deleted store falls back to All, and so does "" (nothing picked).
    @Test(arguments: [
        ("Aldi", ["Aldi", "Tesco"], "Aldi"),
        ("Lidl", ["Aldi", "Tesco"], nil),
        ("", ["Aldi"], nil),
        ("Aldi", [], nil)
    ] as [(String, [String], String?)])
    func storeFilterFallsBackToAll(filter: String, stores: [String], expected: String?) {
        #expect(GroceriesMode.activeStore(filter, in: stores) == expected)
    }

    @Test(arguments: [
        (GroceriesMode.toBuy, false, [true, false], true),
        (.toBuy, false, [true, true], false),
        (.toBuy, false, [], false),
        (.toBuy, true, [false], false),
        (.atHome, false, [false], false)
    ] as [(GroceriesMode, Bool, [Bool], Bool)])
    func shopShowsWhileSomethingIsStillToBuy(mode: GroceriesMode, isSearching: Bool, ticks: [Bool], shows: Bool) {
        let items = ticks.map { ShoppingListModel(name: "Milk", isChecked: $0, category: "Dairy & Eggs") }
        #expect(GroceriesMode.offersShopMode(mode: mode, isSearching: isSearching, items: items) == shows)
    }

    @Test(arguments: [
        (true, nil, false),
        (true, .stillGot, false),
        (true, .fromPlan, true),
        (false, nil, true),
        (false, .stillGot, true),
        (false, .fromPlan, true)
    ] as [(Bool, GroceriesMode.ContextCard?, Bool)])
    func menuQuickAddHidesBesideTheEmptyMessage(listIsEmpty: Bool, card: GroceriesMode.ContextCard?, offers: Bool) {
        #expect(GroceriesMode.menuOffersQuickAdd(listIsEmpty: listIsEmpty, card: card) == offers)
    }

    @Test(arguments: [
        (2, 3, 3, true),
        (0, 1, 1, true),
        (1, 2, 3, false),
        // Deleting the last unticked item, deleting a ticked one, and clearing the list.
        (2, 2, 2, false),
        (3, 2, 2, false),
        (1, 0, 0, false)
    ])
    func celebratesOnlyTheTickThatFinishesTheList(before: Int, now: Int, total: Int, celebrates: Bool) {
        #expect(GroceriesMode.finishesList(checkedBefore: before, checkedNow: now, total: total) == celebrates)
    }
}
