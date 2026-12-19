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
        ("Milk", [], false)
    ])
    func knowsWhatIsAlreadyOnTheList(name: String, names: [String], expected: Bool) {
        #expect(GroceriesMode.contains(name, in: names) == expected)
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

    /// A UK/US name for a food already at home keeps it, rather than adding the same food twice.
    @Test(arguments: [("Courgette", ["Zucchini"]), ("aubergines", ["Eggplant"]), ("Rocket", ["Arugula"])])
    func atHomeKeepsAFoodAlreadyInTheKitchenUnderAnotherName(name: String, kitchen: [String]) {
        #expect(GroceriesMode.atHome.add(name, kitchenNames: kitchen) == .alreadyInKitchen)
        #expect(GroceriesMode.atHome.holds(name, in: kitchen))
    }

    /// Different foods stay apart: peppers aren't black pepper, bare mince isn't beef mince.
    @Test(arguments: [("Peppers", ["Pepper"]), ("Mince", ["Beef mince"]), ("Saffron", ["Eggs"])])
    func atHomeAddsADifferentFood(name: String, kitchen: [String]) {
        #expect(GroceriesMode.atHome.add(name, kitchenNames: kitchen) == .kitchen(name))
    }

    /// The shopping list merges by name, so its "already added" check stays name-only.
    @Test func toBuyMatchesNamesOnly() {
        #expect(!GroceriesMode.toBuy.holds("Courgette", in: ["Zucchini"]))
        #expect(GroceriesMode.toBuy.holds(" milk", in: ["Milk"]))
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
}
