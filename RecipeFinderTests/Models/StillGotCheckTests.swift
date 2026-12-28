import Testing
import Foundation
@testable import RecipeFinder

// Groceries writes itself, slice 4: "Still got the coriander?" — asks about perishables At home the plan counts on
// once they've been there longer than they usually keep.
@Suite("StillGotCheck")
struct StillGotCheckTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        return calendar
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 21, hour: 18)) ?? Date()
    }

    private func daysAgo(_ days: Int) -> Date {
        calendar.date(byAdding: .day, value: -days, to: now) ?? now
    }

    private func atHome(_ name: String, _ category: String, daysAgo days: Int) -> KitchenItem {
        KitchenItem(name: name, category: category, dateAdded: daysAgo(days))
    }

    private func summary(_ items: [WeekShoppingSummary.Item]) -> WeekShoppingSummary {
        WeekShoppingSummary(items: items, mealsCovered: 1, missingRecipeNames: [])
    }

    private func need(_ name: String, _ quantity: Int = 1, _ unit: String = "") -> WeekShoppingSummary.Item {
        WeekShoppingSummary.Item(name: name, quantity: quantity, unit: unit)
    }

    private func check(_ needs: [WeekShoppingSummary.Item], _ kitchen: [KitchenItem]) -> StillGotCheck {
        StillGotCheck(summary: summary(needs), kitchenItems: kitchen, now: now, calendar: calendar)
    }

    @Test("Asks about fresh herbs the plan needs once they've been at home longer than they keep")
    func asksAboutOldHerbs() {
        let result = check([need("coriander")], [atHome("Coriander", "Herbs & Fresh Spices", daysAgo: 20)])

        #expect(result.questions.map(\.item.name) == ["Coriander"])
        #expect(result.questions.first?.title == "Still got the coriander?")
    }

    @Test("Doesn't ask about something put away recently")
    func freshItemsAreTrusted() {
        let result = check([need("coriander")], [atHome("Coriander", "Herbs & Fresh Spices", daysAgo: 2)])

        #expect(result.questions.isEmpty)
    }

    @Test("Doesn't ask about pantry staples within their long shelf life")
    func staplesAreTrusted() {
        let result = check([need("rice")], [atHome("Rice", "Grains & Pasta", daysAgo: 200)])

        #expect(result.questions.isEmpty)
    }

    @Test("Doesn't ask about old perishables the plan doesn't need")
    func onlyWhatThePlanNeeds() {
        let result = check([need("onion")], [atHome("Milk", "Dairy & Eggs", daysAgo: 30)])

        #expect(result.questions.isEmpty)
    }

    @Test("Matches the plan's ingredient after normalising the name")
    func matchesNormalisedNames() {
        let result = check([need("Coriander")], [atHome("  coriander ", "Herbs & Fresh Spices", daysAgo: 20)])

        #expect(result.questions.count == 1)
    }

    @Test("Asks about the US name at home when the plan says the UK name")
    func matchesUKAndUSNames() {
        let category = CategoryClassifier.normalizedCategory(nil, for: "Zucchini")
        let result = check([need("courgettes")], [atHome("Zucchini", category, daysAgo: 30)])

        #expect(result.questions.map(\.item.name) == ["Zucchini"], "Zucchini → \(category)")
    }

    /// They cover the plan's garlic, so without asking, old ones would keep it off the list for good.
    @Test("Asks about garlic cloves at home when the plan needs garlic")
    func garlicClovesAtHomeAreAskedAbout() {
        let result = check([need("Garlic", 3, "clove")], [atHome("Garlic Cloves", "Vegetables", daysAgo: 60)])

        #expect(result.questions.map(\.item.name) == ["Garlic Cloves"])
        #expect(result.first?.needs == [need("Garlic", 3, "clove")])
    }

    /// It covers both in the plan, so without asking, an old one would keep them off the list for good.
    @Test("Asks about a \"Salt And Pepper\" row when the plan needs either", arguments: ["Salt", "Black Pepper"])
    func anOldSaltAndPepperRowIsAskedAbout(name: String) {
        let result = check([need(name)], [atHome("Salt And Pepper", "Dried Spices & Seasonings", daysAgo: 4_000)])

        #expect(result.first?.needs == [need(name)])
    }

    @Test("Asks about an old row of several seasonings when the plan needs one")
    func anOldRowOfSeasoningsIsAskedAbout() {
        let result = check([need("Paprika")], [atHome("Salt, Pepper, Paprika", "Dried Spices & Seasonings", daysAgo: 4_000)])

        #expect(result.first?.needs == [need("Paprika")])
    }

    @Test("Doesn't ask about garlic when tracked garlic cloves cover it")
    func trackedGarlicClovesAnswerForGarlic() {
        let result = StillGotCheck(summary: summary([need("Garlic", 3, "clove")]), kitchenItems: [atHome("Garlic", "Vegetables", daysAgo: 60)],
                                   inventoryNames: ["Garlic Cloves"], now: now, calendar: calendar)

        #expect(result.questions.isEmpty)
    }

    @Test("Asks the day after it's been At home longer than it keeps (ShelfLife)", arguments: [
        ("Spinach", "Vegetables"), ("Milk", "Dairy & Eggs"), ("Chicken", "Poultry"), ("Coriander", "Herbs & Fresh Spices"),
    ])
    func asksOnceItsPastItsKeep(name: String, category: String) throws {
        let days = try #require(ShelfLife.shared.days(name: name, category: category))
        #expect(check([need(name)], [atHome(name, category, daysAgo: days)]).questions.isEmpty)
        #expect(check([need(name)], [atHome(name, category, daysAgo: days + 1)]).questions.count == 1)
    }

    @Test("Food with no use-by guess never asks", arguments: [("Frozen peas", "Frozen"), ("Zorblax", "Other")])
    func noGuessNeverAsks(name: String, category: String) {
        #expect(check([need(name)], [atHome(name, category, daysAgo: 400)]).questions.isEmpty)
    }

    @Test("The longest overdue is asked first")
    func longestOverdueFirst() {
        let result = check([need("milk"), need("coriander"), need("chicken")], [
            atHome("Milk", "Dairy & Eggs", daysAgo: 9),               // keeps 7: 2 over
            atHome("Coriander", "Herbs & Fresh Spices", daysAgo: 20), // keeps 14: 6 over
            atHome("Chicken", "Poultry", daysAgo: 5),                 // keeps 1: 4 over
        ])

        #expect(result.questions.map(\.item.name) == ["Coriander", "Chicken", "Milk"])
        #expect(result.first?.item.name == "Coriander")
    }

    @Test("Says how long it's been at home", arguments: [(20, "At home for 20 days"), (31, "At home for over a month")])
    func detailSaysHowLong(days: Int, detail: String) {
        let result = check([need("coriander")], [atHome("Coriander", "Herbs & Fresh Spices", daysAgo: days)])

        #expect(result.first?.detail == detail)
    }

    @Test("An item from before put-away dates were kept isn't asked about: unknown isn't old")
    func undatedItemsAreNotAsked() {
        let item = KitchenItem(name: "Basil", category: "Herbs & Fresh Spices",
                               dateAdded: Date(timeIntervalSinceReferenceDate: 0))

        #expect(check([need("basil")], [item]).questions.isEmpty)
    }

    @Test("Coriander counts as a fresh herb, though the aisle files it with the spice")
    func corianderIsAFreshHerb() {
        let category = CategoryClassifier.normalizedCategory(nil, for: "Coriander")
        let result = check([need("coriander")], [atHome("Coriander", category, daysAgo: 20)])

        #expect(result.first?.title == "Still got the coriander?")
    }

    @Test("Foods that keep for weeks aren't asked about after a few weeks", arguments: [
        "Onions", "Red onion", "Garlic", "Potatoes", "Eggs", "Butter", "Parmesan",
    ])
    func longKeepersArentAsked(name: String) {
        let category = CategoryClassifier.normalizedCategory(nil, for: name)
        #expect(check([need(name)], [atHome(name, category, daysAgo: 20)]).questions.isEmpty)
    }

    @Test("Everyday perishables are asked about, with the real aisle", arguments: ["Spinach", "Milk", "Chicken breast", "Basil"])
    func everydayPerishablesAreAsked(name: String) {
        let category = CategoryClassifier.normalizedCategory(nil, for: name)
        #expect(check([need(name)], [atHome(name, category, daysAgo: 20)]).questions.count == 1, "\(name) → \(category)")
    }

    @Test("Carries every line the plan needs for that ingredient")
    func carriesThePlansNeeds() {
        let result = check([need("milk", 200, "ml"), need("onion"), need("milk", 1, "pint")],
                           [atHome("Milk", "Dairy & Eggs", daysAgo: 20)])

        #expect(result.first?.needs == [need("milk", 200, "ml"), need("milk", 1, "pint")])
    }

    @Test("Isn't asked when tracked inventory also has it At home")
    func trackedInventorySkipsTheQuestion() {
        let result = StillGotCheck(summary: summary([need("coriander")]),
                                   kitchenItems: [atHome("Coriander", "Herbs & Fresh Spices", daysAgo: 20)],
                                   inventoryNames: ["coriander"], now: now, calendar: calendar)

        #expect(result.questions.isEmpty)
    }

    @Test("Ask me later skips to the next question, and back to none")
    func askMeLaterSkips() throws {
        let result = check([need("coriander"), need("milk")], [
            atHome("Coriander", "Herbs & Fresh Spices", daysAgo: 22),
            atHome("Milk", "Dairy & Eggs", daysAgo: 12),
        ])
        let coriander = try #require(result.first)

        #expect(result.first(skipping: []) == coriander)
        #expect(result.first(skipping: [coriander.id])?.item.name == "Milk")
        #expect(result.first(skipping: Set(result.questions.map(\.id))) == nil)
    }

    // MARK: - Answering

    @MainActor
    private func makeShopping() -> ShoppingListManager {
        let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard
        return ShoppingListManager(storage: LocalStore(userDefaults: defaults), shoppingListStore: InMemoryShoppingListStore())
    }

    private var longAgo: Date { Date(timeIntervalSinceNow: -20 * 86_400) }

    /// A kitchen whose store already holds `items` (put away whenever their `dateAdded` says).
    @MainActor
    private func makeKitchen(_ items: [KitchenItem] = []) -> KitchenInventoryManager {
        let defaults = UserDefaults(suiteName: UUID().uuidString) ?? .standard
        return KitchenInventoryManager(storage: LocalStore(userDefaults: defaults), kitchenStore: InMemoryKitchenStore(items))
    }

    @MainActor @Test("No takes it off At home and puts what the plan needs on the list")
    func noMovesItToTheList() throws {
        let kitchen = makeKitchen([KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)])
        let shopping = makeShopping()
        let item = try #require(kitchen.items.first)
        let question = StillGotCheck.Question(item: item, needs: [need("coriander", 2, "bunch")], daysAtHome: 9)

        question.answerNo(kitchen: kitchen, shopping: shopping, at: nil)

        #expect(!kitchen.hasItem("Coriander"))
        #expect(shopping.items.map { $0.name.lowercased() } == ["coriander"])
        #expect(shopping.items.first?.quantity == 2)
    }

    @MainActor @Test("No never doubles what's already on the list")
    func noNeverDoubles() throws {
        let kitchen = makeKitchen([KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)])
        let shopping = makeShopping()
        shopping.addItem(name: "Coriander", quantity: 2, unit: "bunch", category: nil)
        let item = try #require(kitchen.items.first)
        let question = StillGotCheck.Question(item: item, needs: [need("coriander", 2, "bunch")], daysAtHome: 9)

        question.answerNo(kitchen: kitchen, shopping: shopping, at: nil)

        #expect(shopping.items.count == 1)
        #expect(shopping.items.first?.quantity == 2)
    }

    @MainActor @Test("No while the list shows one store puts what's missing on screen, not on another store's line")
    func noAtAStoreShowsItThere() throws {
        let kitchen = makeKitchen([KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)])
        let shopping = makeShopping()
        shopping.addItem(name: "Coriander", quantity: 1, unit: "bunch", category: nil)
        shopping.setStore("Tesco", assigned: true, forItemIDs: Set(shopping.items.map(\.id)))
        let item = try #require(kitchen.items.first)
        let question = StillGotCheck.Question(item: item, needs: [need("coriander", 3, "bunch")], daysAtHome: 9)

        question.answerNo(kitchen: kitchen, shopping: shopping, at: "Lidl")

        #expect(shopping.items.map(\.quantity) == [1, 2])
        #expect(shopping.items.map(\.stores) == [["Tesco"], []])
    }

    @MainActor @Test("Yes keeps it At home and marks it fresh, so the question doesn't come straight back")
    func yesStopsTheQuestion() throws {
        let kitchen = makeKitchen([KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)])
        let item = try #require(kitchen.items.first)
        let plan = summary([need("coriander")])
        #expect(StillGotCheck(summary: plan, kitchenItems: kitchen.items, now: Date()).questions.count == 1)

        StillGotCheck.Question(item: item, needs: [need("coriander")], daysAtHome: 9).answerYes(kitchen: kitchen)

        #expect(kitchen.hasItem("Coriander"))
        #expect(StillGotCheck(summary: plan, kitchenItems: kitchen.items, now: Date()).questions.isEmpty)
    }

    @MainActor @Test("Buying something again that's already At home makes it fresh")
    func putAwayAgainRefreshesTheDate() {
        let kitchen = makeKitchen([KitchenItem(name: "Coriander", category: "Herbs & Fresh Spices", dateAdded: longAgo)])

        kitchen.putAway(["coriander "])

        #expect(kitchen.items.count == 1)
        #expect((kitchen.items.first?.dateAdded ?? .distantPast) > Date(timeIntervalSinceNow: -60))
    }
}
