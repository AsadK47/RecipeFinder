import Testing
import Foundation
@testable import RecipeFinder

/// Today's "Use it up" row: which kitchen items are going off and which recipe each is paired with.
@Suite struct UseSoonTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return cal
    }()

    /// Monday 9 Nov 2026, 10:00 London.
    private var now: Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: 9, hour: 10)) ?? Date()
    }

    private func item(_ name: String, days: Int?, quantity: Double = 1) -> KitchenInventoryModel {
        KitchenInventoryModel(
            name: name, category: .produce, quantity: quantity, unit: "",
            // Late in the day, so it's the calendar day that counts, not 24-hour blocks.
            expiryDate: days.flatMap { cal.date(byAdding: .day, value: $0, to: now) }
                .flatMap { cal.date(bySettingHour: 23, minute: 0, second: 0, of: $0) }
        )
    }

    private func recipe(
        _ name: String, _ ingredients: [String], favourite: Bool = false, sample: Bool = false, category: String = "Main"
    ) -> RecipeModel {
        RecipeModel(
            name: name, category: category, difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: ingredients.map { Ingredient(baseQuantity: 1, unit: "", name: $0) },
            prePrepInstructions: [], instructions: ["Cook"], notes: "",
            isFavorite: favourite, isSampleRecipe: sample
        )
    }

    private func pairs(_ items: [KitchenInventoryModel], _ recipes: [RecipeModel], kitchen: [String] = []) -> [UseSoonPair] {
        UseSoon.pairs(items: items, recipes: recipes, kitchenItemNames: kitchen, now: now, calendar: cal)
    }

    // MARK: Which items

    @Test(arguments: [0, 1, 2, 3])
    func itemsGoingOffWithinThreeDaysArePaired(days: Int) {
        let saag = recipe("Saag paneer", ["spinach", "paneer"])
        #expect(pairs([item("Spinach", days: days)], [saag]).map(\.recipe) == [saag])
    }

    @Test(arguments: [-1, 4, 30])
    func itemsExpiredOrFurtherOffAreLeftOut(days: Int) {
        #expect(pairs([item("Spinach", days: days)], [recipe("Saag paneer", ["spinach"])]).isEmpty)
    }

    @Test func itemsWithoutADateOrUsedUpAreLeftOut() {
        let saag = recipe("Saag paneer", ["spinach", "paneer"])
        #expect(pairs([item("Spinach", days: nil), item("Paneer", days: 1, quantity: 0)], [saag]).isEmpty)
    }

    @Test func anItemNoRecipeUsesIsLeftOut() {
        let result = pairs([item("Kale", days: 1), item("Spinach", days: 2)], [recipe("Saag paneer", ["spinach"])])
        #expect(result.map(\.itemNames) == [["Spinach"]])
    }

    @Test func soonestFirstAndCappedAtTheLimit() {
        let items = [item("Milk", days: 3), item("Spinach", days: 0), item("Feta", days: 2), item("Leeks", days: 1)]
        let recipes = [
            recipe("Rice pudding", ["milk"]), recipe("Saag", ["spinach"]),
            recipe("Feta salad", ["feta"]), recipe("Leek soup", ["leeks"])
        ]
        let result = pairs(items, recipes)
        #expect(result.map(\.itemNames) == [["Spinach"], ["Leeks"], ["Feta"]])
        #expect(result.count == UseSoon.limit)
    }

    @Test func theSameIngredientTwiceShowsOnceAtItsSoonestDate() {
        let result = pairs([item("Spinach", days: 3), item("spinach ", days: 1)], [recipe("Saag", ["spinach"])])
        #expect(result.count == 1)
        #expect(result.first?.daysLeft == 1)
    }

    // MARK: Which recipe

    @Test func aRecipeUsingMoreOfWhatsGoingOffWins() {
        // The soup is first by name and the kitchen covers all of it, so only "uses more of what's going off" picks the pie.
        let soup = recipe("A spinach soup", ["spinach", "stock"])
        let pie = recipe("Z spinach and feta pie", ["spinach", "feta", "pastry"])
        let result = pairs([item("Spinach", days: 1), item("Feta", days: 2)], [soup, pie], kitchen: ["Stock"])
        #expect(result.first?.recipe == pie)
    }

    @Test func thenTheRecipeTheKitchenCoversMostOf() {
        // First by name, so only kitchen coverage puts the saag ahead.
        let curry = recipe("A spinach curry", ["spinach", "coconut milk", "lentils"])
        let saag = recipe("Saag paneer", ["spinach", "paneer", "garam masala"])
        let result = pairs([item("Spinach", days: 1)], [curry, saag], kitchen: ["Paneer", "Garam masala"])
        #expect(result.first?.recipe == saag)
    }

    @Test func thenFavouritesThenYourOwnOverSamples() {
        let sample = recipe("A sample", ["spinach"], sample: true)
        let own = recipe("B own", ["spinach"])
        let favourite = recipe("C favourite", ["spinach"], favourite: true)
        #expect(pairs([item("Spinach", days: 1)], [sample, own, favourite]).first?.recipe == favourite)
        #expect(pairs([item("Spinach", days: 1)], [sample, own]).first?.recipe == own)
    }

    @Test func eachItemGetsItsOwnRecipeWhenThereIsOne() {
        let pie = recipe("Spinach and feta pie", ["spinach", "feta"])
        let salad = recipe("Greek salad", ["feta", "tomato"])
        let result = pairs([item("Spinach", days: 1), item("Feta", days: 2)], [pie, salad])
        #expect(result.map(\.recipe) == [pie, salad])
    }

    @Test func anItemWhoseRecipesAreTakenJoinsThatRow() {
        let pie = recipe("Spinach and feta pie", ["spinach", "feta"])
        let result = pairs([item("Spinach", days: 1), item("Feta", days: 2)], [pie])
        #expect(result.count == 1)
        #expect(result.first?.itemNames == ["Spinach", "Feta"])
        #expect(result.first?.message == "Spinach and Feta: use by tomorrow")
    }

    @Test func withTheRowsFullAnItemJoinsAShownRecipeThatUsesIt() {
        let items = [item("Spinach", days: 0), item("Leeks", days: 1), item("Feta", days: 2), item("Milk", days: 3)]
        let recipes = [
            recipe("Saag", ["spinach"]), recipe("Leek soup", ["leeks"]),
            recipe("Feta and milk bake", ["feta", "milk"]), recipe("Rice pudding", ["milk"])
        ]
        let result = pairs(items, recipes)
        #expect(result.count == UseSoon.limit)
        #expect(result.last?.itemNames == ["Feta", "Milk"])
    }

    @Test func threeNamesReadAsAList() {
        let traybake = recipe("Traybake", ["leeks", "feta", "spinach"])
        let result = pairs([item("Leeks", days: 1), item("Feta", days: 1), item("Spinach", days: 1)], [traybake])
        #expect(result.first?.message == "Feta, Leeks and Spinach: use by tomorrow")
    }

    @Test func wholeWordsOnlySoGingerIsNotGin() {
        #expect(pairs([item("Gin", days: 1)], [recipe("Stir fry", ["ginger"])]).isEmpty)
    }

    // MARK: Wording

    @Test(arguments: [(0, "Spinach: use by today"), (1, "Spinach: use by tomorrow"), (3, "Spinach: use by Thu")])
    func messageSaysWhenItGoesOff(days: Int, expected: String) {
        #expect(pairs([item("Spinach", days: days)], [recipe("Saag", ["spinach"])]).first?.message == expected)
    }

    /// The weekday reads like Plan's (`BritishDate.weekday`): English on a French phone, and on an Islamic calendar.
    @Test(arguments: [Calendar.Identifier.gregorian, .islamicUmmAlQura])
    func whenLabelIsEnglishOnAnyDevice(identifier: Calendar.Identifier) throws {
        var device = Calendar(identifier: identifier)
        device.locale = Locale(identifier: "fr_FR")
        device.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        let thursday = try #require(cal.date(byAdding: .day, value: 3, to: now))
        #expect(UseSoon.whenLabel(daysLeft: 3, day: thursday, calendar: device) == "Thu")
        #expect(UseSoon.whenLabel(daysLeft: 3, day: thursday, calendar: device)
            == BritishDate.weekday(thursday, .abbreviated, calendar: device))
    }

    // MARK: Plan's "Use soon" line (Plan redesign (4))

    private func day(_ offset: Int, hour: Int = 18) -> Date {
        cal.date(byAdding: .day, value: offset, to: now).flatMap { cal.date(bySettingHour: hour, minute: 0, second: 0, of: $0) } ?? now
    }

    private func dinner(_ name: String, on offset: Int) -> MealPlanModel {
        MealPlanModel(recipeId: UUID(), recipeName: name, date: day(offset), mealTime: .dinner, servings: 2)
    }

    private func planLine(
        on offset: Int, plans: [MealPlanModel] = [], _ items: [KitchenInventoryModel], _ recipes: [RecipeModel],
        preferences: FoodPreferences = .empty
    ) -> UseSoonPair? {
        UseSoon.planLine(day: day(offset), plans: plans, items: items, recipes: recipes, preferences: preferences,
                         now: now, calendar: cal)
    }

    @Test func planLineNamesTheItemsAndTheMain() {
        let pie = recipe("Classic Fish Pie", ["lemons", "spinach", "fish"])
        let line = planLine(on: 0, [item("Lemons", days: 1), item("Spinach", days: 2)], [pie])
        #expect(line?.recipe == pie)
        #expect(line?.planText == "Use soon: Lemons, Spinach → Classic Fish Pie")
    }

    @Test(arguments: ["Dessert", "Side", "Drink", "Breakfast", "Starter"])
    func planLineSuggestsMainsOnly(category: String) {
        // The old strip offered a lemon cake for dinner (preview 70-plan-week).
        let cake = recipe("Lemon drizzle", ["lemons", "flour"], category: category)
        #expect(planLine(on: 0, [item("Lemons", days: 1)], [cake]) == nil)
        let soup = recipe("Lemon soup", ["lemons", "stock"], category: " soup ")
        #expect(planLine(on: 0, [item("Lemons", days: 1)], [cake, soup])?.recipe == soup)
    }

    @Test(arguments: ["Dinner", "Main Course", "main dish", "Entrée", "Supper"])
    func planLineCountsImportedDinnerCourses(category: String) {
        let pie = recipe("Fish pie", ["lemons"], category: category)
        #expect(planLine(on: 0, [item("Lemons", days: 1)], [pie])?.recipe == pie)
    }

    @Test func planLineCountsAMainWithATrailingNewline() {
        let pie = recipe("Fish pie", ["lemons"], category: "Main\n")
        #expect(planLine(on: 0, [item("Lemons", days: 1)], [pie])?.recipe == pie)
    }

    @Test func planLineHidesWhenTheDayHasDinner() {
        let pie = recipe("Fish pie", ["lemons"])
        #expect(planLine(on: 0, plans: [dinner("Curry", on: 0)], [item("Lemons", days: 1)], [pie]) == nil)
        #expect(planLine(on: 1, plans: [dinner("Curry", on: 0)], [item("Lemons", days: 1)], [pie])?.recipe == pie)
    }

    @Test func planLineHidesWhenAWeeklyDinnerFallsThatDay() {
        // A weekly dinner from last week, not yet copied into this week, still holds the night.
        var weekly = dinner("Curry", on: -7)
        weekly.isRecurring = true
        #expect(planLine(on: 0, plans: [weekly], [item("Lemons", days: 1)], [recipe("Fish pie", ["lemons"])]) == nil)
    }

    @Test func planLineSkipsADishAlreadyPlanned() {
        // The pie uses all of what it needs from the kitchen, so only "already planned" can put the risotto ahead.
        let pie = recipe("A fish pie", ["lemons"])
        let risotto = recipe("B lemon risotto", ["lemons", "rice"])
        var planned = dinner(pie.name, on: 1)
        planned.recipeId = pie.id
        #expect(planLine(on: 0, plans: [planned], [item("Lemons", days: 2)], [pie, risotto])?.recipe == risotto)
        // By name too, so a re-imported dish (new id) still counts; a dish only in the past doesn't.
        #expect(planLine(on: 0, plans: [dinner("a fish pie ", on: 2)], [item("Lemons", days: 2)], [pie, risotto])?.recipe == risotto)
        #expect(planLine(on: 0, plans: [dinner(pie.name, on: -2)], [item("Lemons", days: 2)], [pie, risotto])?.recipe == pie)
    }

    @Test func planLineSkipsADishPlannedWithATrailingNewline() {
        // A plan named "A fish pie\n" (imported name) is still the pie; and a recipe name with a newline matches too.
        let pie = recipe("A fish pie", ["lemons"])
        let risotto = recipe("B lemon risotto", ["lemons", "rice"])
        #expect(planLine(on: 0, plans: [dinner("A fish pie\n", on: 2)], [item("Lemons", days: 2)], [pie, risotto])?.recipe == risotto)
        let newlinePie = recipe("A fish pie\n", ["lemons"])
        #expect(planLine(on: 0, plans: [dinner("a fish pie", on: 2)], [item("Lemons", days: 2)], [newlinePie, risotto])?.recipe == risotto)
    }

    @Test func planLineHidesOnAPastDay() {
        #expect(planLine(on: -1, [item("Lemons", days: 1)], [recipe("Fish pie", ["lemons"])]) == nil)
    }

    @Test func planLineUsesOnlyWhatIsStillGoodThatDay() {
        let pie = recipe("Lemon pie", ["lemons"])
        let saag = recipe("Saag", ["spinach"])
        let items = [item("Lemons", days: 1), item("Spinach", days: 3)]
        #expect(planLine(on: 1, items, [pie, saag])?.recipe == pie)
        // Saturday's dinner can't use lemons gone off on Tuesday.
        #expect(planLine(on: 2, items, [pie, saag])?.recipe == saag)
        #expect(planLine(on: 2, items, [pie, saag])?.itemNames == ["Spinach"])
        #expect(planLine(on: 4, items, [pie, saag]) == nil)
    }

    @Test func planLineLeavesOutWhatTheCookAvoids() {
        let pie = recipe("A fish pie", ["lemons", "peppers"])
        let risotto = recipe("B lemon risotto", ["lemons", "rice"])
        let line = planLine(on: 0, [item("Lemons", days: 1)], [pie, risotto],
                            preferences: FoodPreferences(dislikes: ["peppers"]))
        #expect(line?.recipe == risotto)
    }

    @Test func aCatalogueUSNamePairsWithAUKRecipe() {
        let ratatouille = recipe("Ratatouille", ["courgettes", "aubergine"])
        #expect(pairs([item("Zucchini", days: 1)], [ratatouille]).map(\.recipe) == [ratatouille])
    }
}
