import Testing
import Foundation
@testable import RecipeFinder

/// "Add to plan" (vision reset 2026-11-29): the next 14 days with what's planned, one tap plans the chosen meal (the
/// recipe's own by default), Undo puts the day back as it was; and Plan's recipe picker (search, recent, favourites).
@Suite struct PlanDayChoicesTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return cal
    }()

    /// Saturday 28 Nov 2026, 15:00 London.
    private var now: Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 15)) ?? Date()
    }

    private func day(_ offset: Int, hour: Int = 19) -> Date {
        let start = cal.startOfDay(for: now)
        let date = cal.date(byAdding: .day, value: offset, to: start) ?? start
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }

    private func recipe(_ name: String, favourite: Bool = false, lastCooked: Date? = nil) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, currentServings: 3, ingredients: [], prePrepInstructions: [], instructions: ["Cook"],
            notes: "", isFavorite: favourite, lastCookedAt: lastCooked
        )
    }

    private func plan(_ recipe: RecipeModel, on offset: Int, _ time: MealTime = .dinner,
                      recurring: Bool = false) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: day(offset), mealTime: time,
                      isRecurring: recurring)
    }

    private func days(_ plans: [MealPlanModel], _ mealTime: MealTime = .dinner) -> [PlanDayChoices.Day] {
        PlanDayChoices.days(today: now, plans: plans, mealTime: mealTime, calendar: cal)
    }

    // MARK: Days

    @Test func offersFourteenDaysFromToday() {
        #expect(days([]).map(\.date) == (0..<14).map { cal.startOfDay(for: day($0)) })
    }

    /// SHIP_BAR F10: a US-region phone still reads "Monday 30 Nov", not "Monday, Nov 30".
    @Test func laterDaysReadBritishOnAUSDevice() {
        var american = cal
        american.locale = Locale(identifier: "en_US")
        let shown = PlanDayChoices.days(today: now, plans: [], mealTime: .dinner, calendar: american)
        #expect(shown[2].title == "Monday 30 Nov")
        #expect(shown[3].title == "Tuesday 1 Dec")
    }

    @Test func todayIsTonightAndTomorrowIsNamed() {
        let shown = days([])
        #expect(shown[0].title == "Tonight")
        #expect(shown[1].title == "Tomorrow")
        #expect(!["Tonight", "Tomorrow"].contains(shown[2].title))
    }

    @Test func eachDayShowsItsPlannedDinner() {
        let curry = recipe("Curry"), toast = recipe("Toast")
        let shown = days([plan(curry, on: 2), plan(toast, on: 3, .breakfast)])
        #expect(shown[2].mealName == "Curry")
        #expect(shown[3].mealName == nil)
        #expect(shown[0].mealName == nil)
    }

    /// A weekly dinner from last Tuesday will be copied into Tuesday: that day isn't free.
    @Test func aWeeklyDinnerHoldsItsWeekdayAhead() {
        let soup = recipe("Soup")
        let shown = days([plan(soup, on: -4, recurring: true)])
        #expect(shown[3].mealName == "Soup")
        #expect(shown[3].isRepeating)
        #expect(shown[10].mealName == "Soup")
        #expect(shown[4].mealName == nil)
    }

    // MARK: Any meal (owner 2026-12-04 "why can you only add dinner?")

    @Test func eachDayShowsThatMealsEntry() {
        let curry = recipe("Curry"), toast = recipe("Toast")
        let shown = days([plan(curry, on: 3), plan(toast, on: 3, .breakfast)], .breakfast)
        #expect(shown[3].mealName == "Toast")
        #expect(shown[2].mealName == nil)
    }

    @Test func aWeeklyBreakfastHoldsItsWeekdayAhead() {
        let oats = recipe("Oats")
        let shown = days([plan(oats, on: -4, .breakfast, recurring: true)], .breakfast)
        #expect(shown[3].mealName == "Oats")
        #expect(shown[3].isRepeating)
        #expect(days([plan(oats, on: -4, .breakfast, recurring: true)])[3].mealName == nil)
    }

    @Test func todayIsTodayForMealsOtherThanDinner() {
        #expect(days([], .lunch)[0].title == "Today")
        #expect(days([], .dinner)[0].title == "Tonight")
    }

    @Test(arguments: [("Breakfast", MealTime.breakfast), ("breakfast", .breakfast), ("Main", .dinner),
                      ("Dessert", .dinner), ("", .dinner)])
    func aRecipePlansAsItsOwnMeal(category: String, expected: MealTime) {
        let dish = RecipeModel(
            name: "Dish", category: category, difficulty: "Basic", prepTime: "", cookingTime: "", baseServings: 2,
            ingredients: [], prePrepInstructions: [], instructions: [], notes: ""
        )
        #expect(PlanDayChoices.mealTime(for: dish) == expected)
    }

    @Test func planningABreakfastLandsOnThatDaysBreakfast() {
        let oats = recipe("Oats"), curry = recipe("Curry")
        let dinner = plan(curry, on: 1)
        let addition = PlanAddition.make(recipe: oats, on: day(1), mealTime: .breakfast, plans: [dinner], today: now,
                                         calendar: cal)
        #expect(addition.added.mealTime == .breakfast)
        #expect(addition.added.date == cal.startOfDay(for: day(1)))
        #expect(addition.replaced == nil)
        #expect(addition.message == "Planned for breakfast tomorrow")
    }

    @Test func aBreakfastOverABreakfastNamesWhatItReplaces() {
        let toast = plan(recipe("Toast"), on: 0, .breakfast)
        let addition = PlanAddition.make(recipe: recipe("Oats"), on: day(0), mealTime: .breakfast,
                                         plans: [toast, plan(recipe("Curry"), on: 0)], today: now, calendar: cal)
        #expect(addition.replaced == toast)
        #expect(addition.message == "Planned for breakfast today, instead of Toast")
    }

    // MARK: Adding

    @Test func addingPlansDinnerOnThatDay() {
        let pasta = recipe("Pasta")
        let addition = PlanAddition.make(recipe: pasta, on: day(1), plans: [], today: now, calendar: cal)
        #expect(addition.added.recipeId == pasta.id)
        #expect(addition.added.mealTime == .dinner)
        #expect(addition.added.date == cal.startOfDay(for: day(1)))
        #expect(addition.added.servings == 3)
        #expect(addition.replaced == nil)
        #expect(addition.message == "Planned for tomorrow")
    }

    /// SHIP_BAR F10: a day a week or more off is named by its date, day first, on a US-region phone too.
    @Test func addingAWeekAheadNamesTheDateBritish() {
        var american = cal
        american.locale = Locale(identifier: "en_US")
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: day(9), plans: [], today: now,
                                         calendar: american)
        #expect(addition.message == "Planned for Monday 7 Dec")
    }

    /// SHIP_BAR F10: a weekday within the week is named in English and in the plan's own time zone. 09:00 Wed 2 Dec
    /// at UTC+14 is still Tuesday in London or the US, so reading the device's zone (or language) would fail.
    @Test func addingLaterThisWeekNamesTheWeekdayInEnglish() throws {
        var far = Calendar(identifier: .gregorian)
        far.locale = Locale(identifier: "fr_FR")
        far.timeZone = try #require(TimeZone(identifier: "Pacific/Kiritimati"))
        let today = try #require(far.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 15)))
        let wednesday = try #require(far.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 9)))
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: wednesday, plans: [], today: today, calendar: far)
        #expect(addition.message == "Planned for Wednesday")
    }

    @Test func addingTonightSaysTonight() {
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: day(0), plans: [], today: now, calendar: cal)
        #expect(addition.message == "Planned for tonight")
    }

    @Test func addingOverADinnerNamesWhatItReplaces() {
        let curry = recipe("Curry")
        let existing = plan(curry, on: 0)
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: day(0), plans: [existing, plan(curry, on: 1)],
                                         today: now, calendar: cal)
        #expect(addition.replaced == existing)
        #expect(addition.message == "Planned for tonight, instead of Curry")
    }

    /// The same dish again changes nothing: no new plan (which would drop its reminder, weekly repeat and tick) and no
    /// Undo that would do nothing.
    @Test func addingTheSameDishAgainChangesNothing() {
        let pasta = recipe("Pasta")
        let addition = PlanAddition.make(recipe: pasta, on: day(0), plans: [plan(pasta, on: 0)], today: now,
                                         calendar: cal)
        #expect(addition.message == "Already planned for tonight")
        #expect(!addition.changesPlan)
    }

    /// A weekly dinner not yet copied into next week is still what the cook sees there: the toast names it, though
    /// nothing is replaced (its copy simply won't be made).
    @Test func aWeeklyDinnerAheadIsNamedInTheToast() {
        let soup = recipe("Soup")
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: day(3), plans: [plan(soup, on: -4, recurring: true)],
                                         today: now, calendar: cal)
        #expect(addition.replaced == nil)
        #expect(addition.changesPlan)
        #expect(addition.message.hasSuffix(", instead of Soup"))
    }

    @Test func aDinnerMovesToAnyOtherDayExceptWeeklyOnes() {
        let curry = recipe("Curry")
        let dinner = plan(curry, on: 1)
        let shown = days([dinner, plan(recipe("Soup"), on: -4, recurring: true), plan(recipe("Fish"), on: 2)])
        #expect(!PlanDayChoices.canMove(dinner, to: shown[1], calendar: cal))
        #expect(!PlanDayChoices.canMove(dinner, to: shown[3], calendar: cal))
        #expect(PlanDayChoices.canMove(dinner, to: shown[2], calendar: cal))
        #expect(PlanDayChoices.canMove(dinner, to: shown[0], calendar: cal))
    }

    @Test func aLaterDayIsNamed() {
        let message = PlanAddition.make(recipe: recipe("Pasta"), on: day(4), plans: [], today: now, calendar: cal).message
        #expect(message.hasPrefix("Planned for "))
        #expect(!message.contains("tomorrow") && !message.contains("tonight"))
    }

    // MARK: Picker

    @Test func pickerLeadsWithRecentThenFavouritesThenAll() {
        let old = recipe("Old", lastCooked: day(-20))
        let new = recipe("New", lastCooked: day(-1))
        let fave = recipe("Fave", favourite: true)
        let sections = RecipePicker.sections(recipes: [fave, old, new], search: "")
        #expect(sections.map(\.title) == ["Recent", "Favourites", "All recipes"])
        #expect(sections[0].recipes.map(\.name) == ["New", "Old"])
        #expect(sections[1].recipes.map(\.name) == ["Fave"])
        #expect(sections[2].recipes.count == 3)
    }

    @Test func recentIsCapped() {
        let recipes = (0..<10).map { recipe("R\($0)", lastCooked: day(-$0)) }
        let sections = RecipePicker.sections(recipes: recipes, search: "")
        #expect(sections[0].recipes.count == RecipePicker.recentCount)
    }

    @Test func aNewLibraryShowsAllRecipesOnly() {
        let sections = RecipePicker.sections(recipes: [recipe("Soup")], search: "")
        #expect(sections.map(\.title) == ["All recipes"])
    }

    // F11: an empty picker always has a button that can fill it.
    @Test func emptyPickerWithNoSearchOffersAddARecipe() {
        #expect(RecipePicker.EmptyAction(search: "") == .addRecipe)
        // Whitespace searches nothing (`sections` trims it), so clearing it wouldn't fill the picker.
        #expect(RecipePicker.EmptyAction(search: "   ") == .addRecipe)
    }

    // UI tests find the picker's button by these, not by "Add a recipe" (Discover's empty button shares the title).
    @Test func emptyPickerActionsHaveTheirOwnIdentifiers() {
        #expect(RecipePicker.EmptyAction.addRecipe.identifier == "picker.addRecipe")
        #expect(RecipePicker.EmptyAction.clearSearch.identifier == "picker.clearSearch")
    }

    @Test func emptyPickerWithASearchOffersClearSearch() {
        #expect(RecipePicker.EmptyAction(search: "zzz") == .clearSearch)
        #expect(RecipePicker.EmptyAction(search: " pie ") == .clearSearch)
    }

    // F11: a collection's picker is fed the whole library, so it's empty either because the library is (add one,
    // whatever is typed) or because the search matched nothing (clear it).
    @Test func emptyCollectionPickerOffersAddARecipeWhenTheLibraryIsEmpty() {
        #expect(RecipePicker.EmptyAction(libraryIsEmpty: true) == .addRecipe)
    }

    @Test func emptyCollectionPickerOffersClearSearchWhenTheSearchEmptiedIt() {
        #expect(RecipePicker.EmptyAction(libraryIsEmpty: false) == .clearSearch)
    }

    @Test func emptyActionsHaveDistinctCopy() {
        #expect(RecipePicker.EmptyAction.addRecipe.title == "Add a recipe")
        #expect(RecipePicker.EmptyAction.clearSearch.title == "Clear search")
        #expect(RecipePicker.EmptyAction.addRecipe.message != RecipePicker.EmptyAction.clearSearch.message)
    }

    @Test func searchShowsOneListOfMatches() {
        let sections = RecipePicker.sections(
            recipes: [recipe("Chicken curry", favourite: true), recipe("Soup"), recipe("Curry rice")], search: " curry ")
        #expect(sections.map(\.title) == ["Results"])
        #expect(sections[0].recipes.map(\.name) == ["Chicken curry", "Curry rice"])
    }

    @Test func noMatchesAndNoRecipesShowNothing() {
        #expect(RecipePicker.sections(recipes: [recipe("Soup")], search: "zzz").isEmpty)
        #expect(RecipePicker.sections(recipes: [], search: "").isEmpty)
    }
}

/// The manager side of Add to plan: the day is planned, and Undo leaves it exactly as it was.
@MainActor
@Suite struct PlanAdditionManagerTests {
    private func makeManager() throws -> MealPlanningManager {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let storage = LocalStore(userDefaults: defaults)
        return TestManagers.mealPlanning(
            storage: storage, mealPlanStore: InMemoryMealPlanStore(),
            badgeManager: BadgeManager(storage: storage, badgeStore: InMemoryEarnedBadgeStore()),
            reminders: FakeMealReminderScheduler(), planNudges: FakePlanNudgeScheduler()
        )
    }

    private func recipe(_ name: String) -> RecipeModel {
        RecipeModel(name: name, category: "Main", difficulty: "Basic", prepTime: "", cookingTime: "", baseServings: 2,
                    ingredients: [], prePrepInstructions: [], instructions: [], notes: "")
    }

    private let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()

    @Test func planningAddsTheDinner() throws {
        let sut = try makeManager()
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(addition)
        #expect(sut.mealPlan(for: tomorrow, mealTime: .dinner)?.recipeName == "Pasta")
    }

    @Test func planningABreakfastFromTheRecipePageLandsOnThatDaysBreakfast() throws {
        let sut = try makeManager()
        let oats = recipe("Oats")
        let addition = PlanAddition.make(recipe: oats, on: tomorrow, mealTime: .breakfast, plans: sut.mealPlans,
                                         today: Date())
        sut.plan(addition)
        #expect(sut.mealPlan(for: tomorrow, mealTime: .breakfast)?.recipeName == "Oats")
        #expect(sut.mealPlan(for: tomorrow, mealTime: .dinner) == nil)
    }

    @Test func undoTakesANewDinnerOff() throws {
        let sut = try makeManager()
        let addition = PlanAddition.make(recipe: recipe("Pasta"), on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(addition)
        sut.undo(addition)
        #expect(sut.mealPlans.isEmpty)
    }

    @Test func theSameDishAgainKeepsTheStoredPlan() throws {
        let sut = try makeManager()
        let pasta = recipe("Pasta")
        let first = PlanAddition.make(recipe: pasta, on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(first)
        sut.toggleRecurring(first.added)
        let again = PlanAddition.make(recipe: pasta, on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(again)
        #expect(sut.mealPlans.map(\.id) == [first.added.id])
        #expect(sut.mealPlans.first?.isRecurring == true)
        sut.undo(again)
        #expect(sut.mealPlans.map(\.id) == [first.added.id])
    }

    @Test func undoPutsBackTheDinnerItReplaced() throws {
        let sut = try makeManager()
        let curry = recipe("Curry")
        let first = PlanAddition.make(recipe: curry, on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(first)
        let second = PlanAddition.make(recipe: recipe("Pasta"), on: tomorrow, plans: sut.mealPlans, today: Date())
        sut.plan(second)
        #expect(sut.mealPlan(for: tomorrow, mealTime: .dinner)?.recipeName == "Pasta")
        sut.undo(second)
        #expect(sut.mealPlans.map(\.id) == [first.added.id])
    }
}
