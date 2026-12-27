import Testing
import Foundation
@testable import RecipeFinder

// Design pass (5) Expiry: an estimated use-by on add, plain labels, a question once the date has passed.
@Suite("UseByDate")
struct UseByDateTests {

    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        return calendar
    }()

    /// Wednesday 25 Nov 2026, mid-morning.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 25, hour: 10)) ?? Date()
    }

    private func day(_ offset: Int, hour: Int = 0) -> Date {
        let start = calendar.startOfDay(for: now)
        let shifted = calendar.date(byAdding: .day, value: offset, to: start) ?? start
        return calendar.date(byAdding: .hour, value: hour, to: shifted) ?? shifted
    }

    private func atHome(_ name: String, _ category: String, added offset: Int) -> KitchenItem {
        KitchenItem(name: name, category: category, dateAdded: day(offset, hour: 9))
    }

    private func tracked(_ name: String, expires offset: Int?, bought: Date? = nil, unit: String = "") -> KitchenInventoryModel {
        KitchenInventoryModel(name: name, category: .other, quantity: 1, unit: unit,
                              purchaseDate: bought ?? now, expiryDate: offset.map { day($0) })
    }

    // MARK: Estimate

    @Test("Estimates put-away day plus how long it keeps")
    func estimateAddsKeepsDays() {
        let estimate = UseByDate.estimate(name: "Spinach", category: "Produce", dateAdded: day(0, hour: 21), calendar: calendar)
        #expect(estimate == day(3))
    }

    @Test("Long keepers get a long estimate", arguments: [("Rice", "Grains & Pasta", 365), ("Onions", "Produce", 30), ("Eggs", "Dairy & Eggs", 21)])
    func longKeepersHaveLongEstimates(name: String, category: String, days: Int) {
        #expect(UseByDate.estimate(name: name, category: category, dateAdded: now, calendar: calendar) == day(days))
    }

    @Test("Food the table can't place gets no date", arguments: [("Zorblax", "Other"), ("Frozen peas", "Frozen")])
    func unknownHasNoEstimate(name: String, category: String) {
        #expect(UseByDate.estimate(name: name, category: category, dateAdded: now, calendar: calendar) == nil)
    }

    @Test("An item with no put-away date gets no estimate")
    func undatedHasNoEstimate() {
        let undated = Date(timeIntervalSinceReferenceDate: 0)
        #expect(UseByDate.estimate(name: "Chicken", category: "Meat", dateAdded: undated, calendar: calendar) == nil)
    }

    @Test("Without a set date the use-by is the estimate, marked as one")
    func estimateIsMarked() {
        let useBy = UseByDate.useBy(for: atHome("Chicken", "Meat", added: 0), inventory: [], calendar: calendar)
        #expect(useBy == UseBy(day: day(1), isEstimate: true))
    }

    // MARK: Set date

    @Test("A date the cook set wins over the estimate")
    func setDateWins() {
        let item = atHome("Chicken", "Meat", added: 0)
        let useBy = UseByDate.useBy(for: item, inventory: [tracked("chicken", expires: 5)], calendar: calendar)
        #expect(useBy == UseBy(day: day(5), isEstimate: false))
    }

    @Test("A set \"No date\" means no date, even for a perishable")
    func setNoDate() {
        let item = atHome("Chicken", "Meat", added: 0)
        #expect(UseByDate.useBy(for: item, inventory: [tracked("Chicken", expires: nil)], calendar: calendar) == nil)
    }

    @Test("A row from before this item was put away is an old purchase, so the estimate stands")
    func olderRowIgnored() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let old = tracked("Milk", expires: nil, bought: day(-30), unit: "gallon")
        #expect(UseByDate.useBy(for: item, inventory: [old], calendar: calendar) == UseBy(day: day(7), isEstimate: true))
    }

    /// A restored row with an unreadable restock level, or one with notes, outlives a new date (`isDateOnly`), so both
    /// rows are there.
    private func trackedMilk(expires offset: Int?) -> KitchenInventoryModel {
        var row = tracked("Milk", expires: offset)
        row.minimumQuantity = 0
        return row
    }

    @Test("The date the cook set wins over a tracked row of the same name, whichever comes first", arguments: [9, nil] as [Int?])
    func cooksDateWinsOverATrackedRow(newDate offset: Int?) {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let old = trackedMilk(expires: 2)
        let new = tracked("Milk", expires: offset)
        let expected = offset.map { UseBy(day: day($0), isEstimate: false) }
        for inventory in [[old, new], [new, old]] {
            #expect(UseByDate.setRow(for: item, in: inventory)?.id == new.id)
            #expect(UseByDate.useBy(for: item, inventory: inventory, calendar: calendar) == expected)
        }
    }

    @Test("Beside the cook's date, a tracked row's own date still shows as itself")
    func trackedRowShowsBesideTheCooksDate() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let old = trackedMilk(expires: 2)
        let rows = UseByDate.rows(items: [item], inventory: [old, tracked("Milk", expires: 1)], now: now, calendar: calendar)
        #expect(rows.map(\.subject) == [.atHome(item), .tracked(old)])
        #expect(rows.map(\.daysLeft) == [1, 2])
    }

    @Test("A new date clears the one it replaces, not a tracked row's from an earlier purchase")
    func aNewDateLeavesAnEarlierTrackedRowAlone() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        var earlier = trackedMilk(expires: 3)
        earlier.purchaseDate = day(-20)
        let current = trackedMilk(expires: 2)
        let result = UseByDate.setting(day(9), for: item, in: [earlier, current], now: now)
        var cleared = current
        cleared.expiryDate = nil
        #expect(result.inventory == [earlier, cleared, result.row])
        #expect(result.replaced == [current])
    }

    @Test("A tracked row without a date isn't a \"No date\": the estimate stands")
    func undatedTrackedRowKeepsTheEstimate() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let useBy = UseByDate.useBy(for: item, inventory: [trackedMilk(expires: nil)], calendar: calendar)
        #expect(useBy == UseBy(day: day(7), isEstimate: true))
    }

    @Test("A tracked row alone is still the item's set date")
    func trackedRowAloneStillCounts() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let row = trackedMilk(expires: 2)
        #expect(UseByDate.setRow(for: item, in: [row]) == row)
    }

    @Test("A date from an earlier purchase doesn't win over a tracked row")
    func earlierDateLosesToATrackedRow() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let row = trackedMilk(expires: 2)
        let earlier = tracked("Milk", expires: 1, bought: day(-20))
        #expect(UseByDate.setRow(for: item, in: [earlier, row]) == row)
    }

    // MARK: Labels

    @Test("Set dates read plainly", arguments: [
        (0, "Use today"), (1, "Use tomorrow"), (2, "Use by Fri"), (6, "Use by Tue"), (7, "Use in 7 days"), (12, "Use in 12 days"),
    ])
    func setLabels(offset: Int, expected: String) {
        #expect(UseByDate.label(daysLeft: offset, day: day(offset), isEstimate: false, calendar: calendar) == expected)
    }

    @Test("Estimates say about how long", arguments: [
        (0, "Use about today"), (1, "Use in about a day"), (3, "Use in about 3 days"), (13, "Use in about 13 days"),
        (14, "Use in about 2 weeks"), (59, "Use in about 8 weeks"), (60, "Use in about 2 months"),
        (365, "Use in about 12 months"), (730, "Use in about 2 years"),
    ])
    func estimateLabels(offset: Int, expected: String) {
        #expect(UseByDate.label(daysLeft: offset, day: day(offset), isEstimate: true, calendar: calendar) == expected)
    }

    @Test("Past the date it asks, never says Expired", arguments: [-1, -40])
    func pastAsks(offset: Int) {
        let label = UseByDate.label(daysLeft: offset, day: day(offset), isEstimate: false, calendar: calendar)
        #expect(label == "Past its use-by — still good?")
        #expect(!label.contains("Expired"))
    }

    // MARK: At home row

    private func rowLabel(_ item: KitchenItem, _ inventory: [KitchenInventoryModel] = []) -> String? {
        UseByDate.rowLabels(items: [item], inventory: inventory, now: now, calendar: calendar)[item.id]
    }

    @Test("An At home row shows its estimate as about how long", arguments: [
        ("Basil", "Herbs & Fresh Spices", 0, "Use in about 10 days"), ("Eggs", "Dairy & Eggs", 0, "Use in about 3 weeks"),
    ])
    func rowShowsEstimate(name: String, category: String, added: Int, expected: String) {
        #expect(rowLabel(atHome(name, category, added: added)) == expected)
    }

    @Test("An At home row shows a set date plainly, and nothing for No date")
    func rowShowsSetDate() {
        let item = atHome("Chicken", "Meat", added: 0)
        #expect(rowLabel(item, [tracked("Chicken", expires: 9)]) == "Use in 9 days")
        #expect(rowLabel(item, [tracked("Chicken", expires: nil)]) == nil)
    }

    @Test("A row says nothing Use soon already says, nor for a staple's long life")
    func rowLeavesSoonAndLongToOthers() {
        #expect(rowLabel(atHome("Spinach", "Produce", added: 0)) == nil)      // 3 days: in Use soon
        #expect(rowLabel(atHome("Chicken", "Meat", added: -5)) == nil)        // past: Use soon asks
        #expect(rowLabel(atHome("Rice", "Grains & Pasta", added: 0)) == nil)  // a year: nothing to act on
    }

    // MARK: Past-date answers

    @Test("Still good gives two more days from today")
    func stillGoodAddsTwoDays() {
        #expect(UseByDate.PastAnswer.stillGood.newDate(now: now, calendar: calendar) == day(2))
    }

    @Test("Used it and Bin it take it away", arguments: [UseByDate.PastAnswer.usedIt, .binIt])
    func goneAnswers(answer: UseByDate.PastAnswer) {
        #expect(answer.newDate(now: now, calendar: calendar) == nil)
    }

    @Test("Answers read Used it, Still good, Bin it")
    func answerTitles() {
        #expect(UseByDate.PastAnswer.allCases.map(\.title) == ["Used it", "Still good", "Bin it"])
    }

    // MARK: Use soon rows

    @Test("Use soon lists due and past items soonest first and leaves later ones out")
    func rowsSoonestFirst() {
        let items = [
            atHome("Spinach", "Produce", added: -2),   // keeps 3: about a day
            atHome("Chicken", "Meat", added: -3),      // keeps 1: past
            atHome("Basil", "Herbs & Fresh Spices", added: -10), // keeps 10: about today
            atHome("Peppers", "Produce", added: 0),    // keeps 4: later
            atHome("Rice", "Grains & Pasta", added: -90), // keeps a year
        ]
        let rows = UseByDate.rows(items: items, inventory: [], now: now, calendar: calendar)
        #expect(rows.map(\.name) == ["Chicken", "Basil", "Spinach"])
        #expect(rows.map(\.daysLeft) == [-2, 0, 1])
        #expect(rows.first?.isPast == true)
        #expect(rows.last?.label == "Use in about a day")
    }

    @Test("A tracked item named like an At home item shows once, as the At home item")
    func setRowShowsOnce() {
        let item = atHome("Chicken", "Meat", added: 0)
        let rows = UseByDate.rows(items: [item], inventory: [tracked("Chicken", expires: 1)], now: now, calendar: calendar)
        #expect(rows.count == 1)
        #expect(rows.first?.subject == UseByRow.Subject.atHome(item))
        #expect(rows.first?.label == "Use tomorrow")
    }

    @Test("A same-name tracked row from before the put-away still shows as itself, so its date can be changed")
    func olderTrackedRowStillShows() {
        let item = atHome("Milk", "Dairy & Eggs", added: 0)
        let old = tracked("Milk", expires: -3, bought: day(-20))
        let rows = UseByDate.rows(items: [item], inventory: [old], now: now, calendar: calendar)
        #expect(rows.map(\.id) == [old.id])
        #expect(rows.first?.subject == UseByRow.Subject.tracked(old))
    }

    @Test("Only a row carrying nothing but a date is the feature's to replace or drop")
    func dateOnlyRows() {
        var lowStock = tracked("Milk", expires: 2)
        lowStock.minimumQuantity = 1
        var noted = tracked("Milk", expires: 2)
        noted.notes = "Oat"
        #expect(UseByDate.isDateOnly(tracked("Milk", expires: 2)))
        #expect(!UseByDate.isDateOnly(lowStock))
        #expect(!UseByDate.isDateOnly(noted))
    }

    @Test("Tracked items with their own dates still show, past ones asking")
    func trackedRows() {
        let lemons = tracked("Lemons", expires: 3)
        let old = tracked("Cream", expires: -4)
        let rows = UseByDate.rows(items: [], inventory: [lemons, old, tracked("Flour", expires: nil)], now: now, calendar: calendar)
        #expect(rows.map(\.name) == ["Cream", "Lemons"])
        #expect(rows.first?.label == "Past its use-by — still good?")
        #expect(rows.last?.label == "Use by Sat")
    }

    // MARK: What counts as At home

    private func countedAtHome(_ items: [KitchenItem], _ inventory: [KitchenInventoryModel]) -> [UUID] {
        UseByDate.inventoryAtHome(items: items, inventory: inventory, now: now, calendar: calendar).map(\.id)
    }

    @Test("A set date whose food has gone doesn't count as food while it shows nowhere", arguments: [nil, 4, 40])
    func aDateWithNoFoodIsNotFood(expires: Int?) {
        let rice = atHome("Rice", "Grains & Pasta", added: 0)
        #expect(countedAtHome([rice], [tracked("Cream", expires: expires)]).isEmpty)
    }

    @Test("An old backup's undated amount with nothing At home shows nowhere, so it doesn't count")
    func anUndatedAmountIsNotFood() {
        let flour = KitchenInventoryModel(name: "Flour", category: .baking, quantity: 500, unit: "g")
        #expect(countedAtHome([], [flour]).isEmpty)
    }

    @Test("A date in Use soon counts, as it's on screen", arguments: [3, 0, -2])
    func aDateInUseSoonCounts(expires: Int) {
        let cream = tracked("Cream", expires: expires)
        #expect(countedAtHome([], [cream]) == [cream.id])
    }

    @Test("A date set for food At home counts, No date included", arguments: [nil, 40])
    func aDateBesideItsFoodCounts(expires: Int?) {
        let cream = tracked("double  cream ", expires: expires)
        #expect(countedAtHome([atHome("Double Cream", "Dairy & Eggs", added: -1)], [cream]) == [cream.id])
    }

    @Test("A row tracked with a note, restock level or low stock counts, whatever its date")
    func aTrackedRowCounts() {
        let rows = [
            KitchenInventoryModel(name: "Milk", category: .dairy, quantity: 1, unit: "", expiryDate: day(40), notes: "Oat for Sam"),
            KitchenInventoryModel(name: "Rice", category: .grains, quantity: 2, unit: "kg", minimumQuantity: 1),
            KitchenInventoryModel(name: "Tea", category: .beverages, quantity: 1, unit: "", isLowStock: true),
        ]
        #expect(countedAtHome([], rows) == rows.map(\.id))
    }

    @Test("The plan asks for a food whose date alone is left, until that date is in Use soon")
    func thePlanAsksForFoodThatHasGone() {
        let line = WeekShoppingSummary.Item(name: "Cream", quantity: 1, unit: "")
        let summary = WeekShoppingSummary(items: [line], mealsCovered: 1, missingRecipeNames: [])
        let toBuy = { (expires: Int) in
            let rows = UseByDate.inventoryAtHome(
                items: [], inventory: [self.tracked("Cream", expires: expires)], now: self.now, calendar: self.calendar)
            return WeekGroceryPlan(summary: summary, kitchenNames: rows.map(\.name)).candidates.map(\.name)
        }
        #expect(toBuy(10) == ["Cream"])
        #expect(toBuy(2).isEmpty)
    }

    @Test("Still got it? is asked though a date under its other name was left behind")
    func aLeftoverDateDoesNotHideTheQuestion() {
        let eggs = atHome("Eggs", "Dairy & Eggs", added: -30)
        let left = tracked("Egg", expires: 40)
        let need = WeekShoppingSummary.Item(name: "Eggs", quantity: 1, unit: "")
        let rows = UseByDate.inventoryAtHome(items: [eggs], inventory: [left], now: now, calendar: calendar)
        let check = StillGotCheck(summary: WeekShoppingSummary(items: [need], mealsCovered: 1, missingRecipeNames: []),
                                  kitchenItems: [eggs], inventoryNames: rows.map(\.name), now: now, calendar: calendar)
        #expect(check.first?.item.id == eggs.id)
    }

    private func sample(_ name: String, _ unit: String, _ category: IngredientCategory, _ place: StorageLocation,
                        expires offset: Int) -> KitchenInventoryModel {
        KitchenInventoryModel(name: name, category: category, quantity: 1, unit: unit, storageLocation: place,
                              expiryDate: day(offset))
    }

    // MARK: Sample data repair

    @Test("Clears the dates an early build seeded, and only those")
    func clearsSampleDates() throws {
        let inventory = [
            sample("Milk", "gallon", .dairy, .fridge, expires: -60),
            sample("Chicken Breast", "lbs", .meat, .fridge, expires: -63),
            sample("Rice", "lbs", .grains, .pantry, expires: 300),
            sample("Tomatoes", "count", .produce, .counter, expires: -61),
            sample("Milk", "pint", .dairy, .fridge, expires: 4),
            sample("Milk", "gallon", .dairy, .pantry, expires: 5),
            tracked("Lemons", expires: -2),
        ]
        let cleared = try #require(UseByDate.clearingSampleDates(inventory))
        #expect(cleared.map(\.expiryDate) == [nil, nil, nil, nil, day(4), day(5), day(-2)])
        #expect(cleared.map(\.id) == inventory.map(\.id))
    }

    @Test("Nothing to clear returns nil, so the repair doesn't rewrite the store")
    func nothingToClear() {
        #expect(UseByDate.clearingSampleDates([tracked("Milk", expires: nil, unit: "gallon"), tracked("Lemons", expires: 2)]) == nil)
    }
}
