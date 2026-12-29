import Testing
import Foundation
@testable import RecipeFinder

/// Plan's week as a day strip over one day's meals (owner 2026-12-07, option A): every planned meal shows on its day
/// with no tap ("we literally can't see what we added to breakfast"), past days stay in the strip, and a meal's
/// long-press actions match its VoiceOver hint. Fixed UTC calendar, week of Monday 16 Nov 2026.
@Suite struct PlanDayTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC") ?? .current
        cal.locale = Locale(identifier: "en_GB")
        return cal
    }()

    /// Monday 16 Nov 2026 at `hour` + `offset` days.
    private func day(_ offset: Int, hour: Int = 0) -> Date {
        let monday = cal.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: hour)) ?? Date()
        return cal.date(byAdding: .day, value: offset, to: monday) ?? monday
    }

    private var week: [Date] { (0..<7).map { day($0) } }

    private func recipe(_ name: String) -> RecipeModel {
        TestFixtures.recipe(name: name, prepTime: "0 min", cookingTime: "20 min", instructions: ["Cook"])
    }

    private func plan(_ recipe: RecipeModel, on date: Date, _ mealTime: MealTime = .dinner) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: date, mealTime: mealTime)
    }

    private func labels(_ meals: [PlanDay.Meal]) -> [String] { meals.map(\.label) }

    // MARK: - The selected day's meals

    /// The owner's bug: a breakfast (or any meal) is on show the moment the day is, not hidden behind "+1 more".
    @Test(arguments: MealTime.allCases)
    func aDayWithOneMealShowsIt(_ mealTime: MealTime) {
        let dish = recipe("Dish")
        let meals = PlanDay.meals(on: day(3), plans: [plan(dish, on: day(3, hour: 9), mealTime)], recipes: [dish],
                                  isPast: false, calendar: cal)
        #expect(labels(meals).contains("\(mealTime.rawValue) · Dish"))
    }

    /// All four show. Order follows the owner's chosen mock-up (dinner as the photo card first, then breakfast, lunch,
    /// snack), not a strict time order — the BACKLOG test line's "in that order" is asked of the owner.
    @Test func aDayWithAllFourShowsAllFour() {
        let dishes = MealTime.allCases.map { ($0, recipe("\($0.rawValue) dish")) }
        let plans = dishes.map { plan($0.1, on: day(3, hour: 8), $0.0) }
        let meals = PlanDay.meals(on: day(3), plans: plans, recipes: dishes.map(\.1), isPast: false, calendar: cal)
        #expect(labels(meals) == ["Dinner · Dinner dish", "Breakfast · Breakfast dish", "Lunch · Lunch dish",
                                  "Snack · Snack dish"])
    }

    /// A free day ahead offers dinner, breakfast and lunch to fill; snack only shows once one is planned.
    @Test func aFreeDayOffersDinnerBreakfastAndLunch() {
        let meals = PlanDay.meals(on: day(3), plans: [], recipes: [], isPast: false, calendar: cal)
        #expect(meals.map(\.mealTime) == [.dinner, .breakfast, .lunch])
        #expect(meals.allSatisfy { $0.plan == nil })
        #expect(labels(meals) == ["Dinner", "Breakfast", "Lunch"])
    }

    /// A day with breakfast, lunch and dinner planned still takes a snack: its free row appears.
    @Test func aFullDayOffersASnack() {
        let dish = recipe("Dish")
        let plans = [MealTime.breakfast, .lunch, .dinner].map { plan(dish, on: day(3, hour: 8), $0) }
        let meals = PlanDay.meals(on: day(3), plans: plans, recipes: [dish], isPast: false, calendar: cal)
        #expect(meals.map(\.mealTime) == [.dinner, .breakfast, .lunch, .snack])
        #expect(meals.last?.plan == nil)
    }

    /// A past day is history: only what it had, nothing to fill (dinner stays first, empty, for its "no dinner" line).
    @Test func aPastDayShowsOnlyItsMeals() {
        let toast = recipe("Toast")
        let meals = PlanDay.meals(on: day(1), plans: [plan(toast, on: day(1, hour: 8), .breakfast)], recipes: [toast],
                                  isPast: true, calendar: cal)
        #expect(meals.map(\.mealTime) == [.dinner, .breakfast])
        #expect(meals.first?.plan == nil)
    }

    @Test func otherDaysMealsStayOff() {
        let pasta = recipe("Pasta")
        let meals = PlanDay.meals(on: day(3), plans: [plan(pasta, on: day(4), .lunch)], recipes: [pasta],
                                  isPast: false, calendar: cal)
        #expect(meals.allSatisfy { $0.plan == nil })
    }

    @Test func aDeletedRecipeStillShowsItsPlannedName() {
        let gone = recipe("Gone")
        let meals = PlanDay.meals(on: day(3), plans: [plan(gone, on: day(3))], recipes: [], isPast: false, calendar: cal)
        #expect(meals.first?.label == "Dinner · Gone")
        #expect(meals.first?.recipe == nil)
    }

    // MARK: - Day strip

    @Test func theStripHasSevenDaysWithADotPerMeal() {
        let dish = recipe("Dish")
        var twin = plan(dish, on: day(2, hour: 8), .breakfast)
        twin.id = UUID()
        let plans = [plan(dish, on: day(2, hour: 8), .breakfast), twin, plan(dish, on: day(2, hour: 19))]
        let cells = PlanDay.cells(week: week, plans: plans, today: day(2, hour: 12), calendar: cal)
        #expect(cells.map(\.date) == week)
        // A synced twin is one breakfast, not two.
        #expect(cells[2].mealCount == 2)
        #expect(cells[3].mealCount == 0)
        #expect(cells[2].isToday && !cells[2].isPast)
    }

    /// Owner 2026-12-07: a past day looks like any other day; only a past day that had a meal is dimmed (done).
    @Test func onlyAPastDayWithAMealIsDone() {
        let dish = recipe("Dish")
        let cells = PlanDay.cells(week: week, plans: [plan(dish, on: day(0)), plan(dish, on: day(4))],
                                  today: day(2, hour: 12), calendar: cal)
        #expect(cells[0].isDone)
        #expect(!cells[1].isDone)
        #expect(cells[1].isPast)
        #expect(!cells[2].isDone)
        #expect(!cells[4].isDone)
    }

    @Test func aCellSaysItsDayAndMeals() {
        let cells = PlanDay.cells(week: week, plans: [], today: day(2, hour: 12), calendar: cal)
        #expect(PlanDay.cellLabel(cells[2], meals: [.breakfast, .dinner], calendar: cal)
                == "Today, Wednesday 18, breakfast and dinner planned")
        #expect(PlanDay.cellLabel(cells[4], meals: [], calendar: cal) == "Friday 20, nothing planned")
        #expect(PlanDay.cellLabel(cells[5], meals: [.breakfast, .lunch, .dinner], calendar: cal)
                == "Saturday 21, breakfast, lunch and dinner planned")
    }

    // MARK: - Month

    /// Month dots: one per meal other than dinner (dinner is the photo), in time order; a synced twin counts once.
    @Test func monthDotsAreOnePerOtherMeal() {
        let soup = recipe("Soup")
        let plans = [plan(soup, on: day(2), .snack), plan(soup, on: day(2), .breakfast),
                     plan(soup, on: day(2), .breakfast), plan(soup, on: day(2), .dinner),
                     plan(soup, on: day(2), .lunch), plan(soup, on: day(3), .dinner)]
        #expect(PlanDay.otherMeals(on: day(2), plans: plans, calendar: cal) == [.breakfast, .lunch, .snack])
        #expect(PlanDay.otherMeals(on: day(3), plans: plans, calendar: cal).isEmpty)
        #expect(PlanDay.otherMeals(on: day(4), plans: plans, calendar: cal).isEmpty)
    }

    /// VoiceOver reads every meal on a month day by name, not "meals planned".
    @Test func monthCellSaysEveryMeal() {
        let plans = [plan(recipe("Curry"), on: day(2), .dinner), plan(recipe("Porridge"), on: day(2), .breakfast),
                     plan(recipe("Porridge"), on: day(2), .breakfast), plan(recipe("Soup"), on: day(2), .lunch),
                     plan(recipe("Toast"), on: day(3), .breakfast), plan(recipe("Pie"), on: day(0), .dinner)]
        let today = day(2, hour: 12)
        #expect(PlanDay.monthCellLabel(day(2), plans: plans, today: today, calendar: cal)
                == "Today, Wednesday 18 November, breakfast: Porridge, lunch: Soup and dinner: Curry")
        #expect(PlanDay.monthCellLabel(day(3), plans: plans, today: today, calendar: cal)
                == "Thursday 19 November, breakfast: Toast")
        #expect(PlanDay.monthCellLabel(day(4), plans: plans, today: today, calendar: cal)
                == "Friday 20 November, nothing planned")
        #expect(PlanDay.monthCellLabel(day(0), plans: plans, today: today, calendar: cal)
                == "Monday 16 November, dinner: Pie, cooked")
    }

    @Test func dinnerTitleSaysTonightOrTheDay() {
        #expect(PlanDay.dinnerTitle(for: day(2, hour: 3), today: day(2, hour: 12), calendar: cal) == "Tonight's dinner")
        #expect(PlanDay.dinnerTitle(for: day(5), today: day(2, hour: 12), calendar: cal) == "Saturday's dinner")
    }

    /// SHIP_BAR F10: a phone set to French still reads Plan's English copy with English day and month names, not
    /// "samedi's dinner" (`calendar.weekdaySymbols` follow the device language).
    @Test func dayNamesStayEnglishOnAFrenchPhone() {
        var french = cal
        french.locale = Locale(identifier: "fr_FR")
        let today = day(2, hour: 12)
        #expect(PlanDay.dinnerTitle(for: day(5), today: today, calendar: french) == "Saturday's dinner")
        let cells = PlanDay.cells(week: week, plans: [], today: today, calendar: french)
        #expect(PlanDay.cellLabel(cells[4], meals: [], calendar: french) == "Friday 20, nothing planned")
        #expect(PlanDay.monthCellLabel(day(4), plans: [], today: today, calendar: french)
                == "Friday 20 November, nothing planned")
    }

    /// The strip's letters, the deck's "Skip Sat" and the add toast's weekday share one English source.
    @Test func britishWeekdayNamesEveryWidth() {
        var french = cal
        french.locale = Locale(identifier: "fr_FR")
        #expect(BritishDate.weekday(day(5), calendar: french) == "Saturday")
        #expect(BritishDate.weekday(day(5), .abbreviated, calendar: french) == "Sat")
        #expect(BritishDate.weekday(day(5), .narrow, calendar: french) == "S")
        #expect(BritishDate.monthName(day(5), calendar: french) == "November")
        #expect(BritishDate.mondayFirstLetters == ["M", "T", "W", "T", "F", "S", "S"])
    }

    /// Plan's day digits are Latin on an Arabic phone (was "٢١"), in the caller's calendar like the grid.
    @Test func britishDayNumberUsesLatinDigits() {
        var arabic = cal
        arabic.locale = Locale(identifier: "ar_EG")
        #expect(BritishDate.dayNumber(day(5), calendar: arabic) == "21")
        #expect(BritishDate.dayNumber(day(-15), calendar: arabic) == "1")
    }

    /// A recipe's "last cooked" reads in English on a French phone (was "hier", "il y a 2 minutes").
    @Test func britishRelativeIsEnglish() {
        var french = cal
        french.locale = Locale(identifier: "fr_FR")
        let now = day(5, hour: 18)
        #expect(BritishDate.relative(now.addingTimeInterval(-120), now: now, calendar: french) == "2 minutes ago")
        #expect(BritishDate.relative(day(4, hour: 18), now: now, calendar: french) == "yesterday")
        #expect(BritishDate.relative(day(2, hour: 18), now: now, calendar: french) == "3 days ago")
    }

    // MARK: - Long-press actions and their hint

    /// The hint names what the long-press menu (`PlanDay.actions`) offers; a past meal only opens.
    @Test func hintMatchesTheActions() {
        let pasta = recipe("Pasta"), curry = recipe("Curry")
        var weekly = plan(curry, on: day(4))
        weekly.isRecurring = true
        var reminded = plan(pasta, on: day(5), .lunch)
        reminded.reminderTime = day(5, hour: 12)
        let meal = { (plan: MealPlanModel, recipes: [RecipeModel]) in
            PlanDay.meals(on: plan.date, plans: [plan], recipes: recipes, isPast: false, calendar: cal)
                .first { $0.mealTime == plan.mealTime } ?? PlanDay.Meal(mealTime: .dinner, plan: nil, recipe: nil)
        }

        #expect(PlanDay.hint(for: meal(plan(pasta, on: day(3)), [pasta]), isPast: true, reading: .read) == "Opens the recipe.")
        #expect(PlanDay.hint(for: meal(plan(pasta, on: day(3)), [pasta]), isPast: false, reading: .read)
                == "Opens the recipe. Use actions to cook it, move it, repeat it weekly, set a reminder or take it off the plan.")
        #expect(PlanDay.hint(for: meal(weekly, [curry]), isPast: false, reading: .read)
                == "Opens the recipe. Use actions to cook it, stop it repeating, set a reminder or take it off and stop it repeating.")
        #expect(PlanDay.hint(for: meal(reminded, [pasta]), isPast: false, reading: .read)
                == "Opens the recipe. Use actions to cook it, repeat it weekly, change its reminder, remove its reminder or take it off the plan.")
        #expect(PlanDay.hint(for: meal(plan(pasta, on: day(3)), []), isPast: false, reading: .read)
                == "This recipe is no longer in your library. Use actions to move it, repeat it weekly, set a reminder or take it off the plan.")
    }

    /// A missing recipe is only gone once the library has been read.
    @Test("A planned meal with no recipe yet says why", arguments: [
        (LibraryReading.loading, "Your recipes are still loading."), (.unread, "Your recipes couldn't be loaded."),
        (.read, "This recipe is no longer in your library.")
    ])
    func hintSaysWhyTheRecipeIsMissing(reading: LibraryReading, hint: String) {
        let pasta = recipe("Pasta")
        let missing = PlanDay.Meal(mealTime: .dinner, plan: plan(pasta, on: day(3)), recipe: nil)
        let found = PlanDay.Meal(mealTime: .dinner, plan: plan(pasta, on: day(3)), recipe: pasta)
        #expect(PlanDay.hint(for: missing, isPast: true, reading: reading) == hint)
        #expect(PlanDay.hint(for: found, isPast: true, reading: reading) == "Opens the recipe.")
    }

    @Test func onlyOneOffDinnersAheadMove() {
        let pasta = recipe("Pasta")
        let meals = PlanDay.meals(on: day(3), plans: [plan(pasta, on: day(3)), plan(pasta, on: day(3), .lunch)],
                                  recipes: [pasta], isPast: false, calendar: cal)
        #expect(PlanDay.actions(for: meals[0], isPast: false).contains(.move))
        #expect(!PlanDay.actions(for: meals[2], isPast: false).contains(.move))
        #expect(PlanDay.actions(for: meals[0], isPast: true).isEmpty)
        #expect(PlanDay.actions(for: meals[1], isPast: false).isEmpty)
    }
}
