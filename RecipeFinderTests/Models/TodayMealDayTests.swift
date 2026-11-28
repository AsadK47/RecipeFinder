import Testing
import Foundation
@testable import RecipeFinder

/// Today follows the clock: which meal the hero is for (late evening → tomorrow's breakfast) and how plans order
/// around it. (The day strip's tests went with the strip in the design pass, owner 2026-11-28.)
@Suite struct TodayMealDayTests {

    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return cal
    }()

    /// Wednesday 18 Nov 2026 (mid-week, no clock change nearby), at `hour`.
    private func at(_ hour: Int, _ minute: Int = 0, dayOffset: Int = 0) -> Date {
        let day = cal.date(from: DateComponents(year: 2026, month: 11, day: 18 + dayOffset)) ?? Date()
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }

    private func recipe(
        _ name: String, category: String = "Main", prepTime: String = "5 min", lastCookedAt: Date? = nil
    ) -> RecipeModel {
        RecipeModel(
            name: name, category: category, difficulty: "Basic", prepTime: prepTime, cookingTime: "10 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [], instructions: ["Cook"], notes: "",
            cookCount: lastCookedAt == nil ? 0 : 1, lastCookedAt: lastCookedAt
        )
    }

    private func plan(_ recipe: RecipeModel, _ time: MealTime, dayOffset: Int = 0, done: Bool = false) -> MealPlanModel {
        MealPlanModel(
            recipeId: recipe.id, recipeName: recipe.name, date: at(12, dayOffset: dayOffset), mealTime: time,
            isCompleted: done
        )
    }

    private func feed(
        _ recipes: [RecipeModel], today: [MealPlanModel] = [], tomorrow: [MealPlanModel] = [], at now: Date
    ) -> TodayFeed {
        TodayFeed.make(
            recipes: recipes, todaysPlans: today, kitchenItemNames: [], tomorrowsPlans: tomorrow, now: now, calendar: cal
        )
    }

    private func next(
        _ date: Date, _ plans: [MealPlanModel] = [], recipes: [RecipeModel] = [], eatAt: Int = TonightTiming.defaultEatAt
    ) -> TodayFeed.NextMeal {
        .at(date, todaysPlans: plans, recipes: recipes, eatAt: eatAt, calendar: cal)
    }

    // MARK: Next meal

    static let clock: [(Int, TodayFeed.MealSlot, Bool)] = [
        (1, .breakfast, false), (8, .breakfast, false), (12, .lunch, false), (14, .dinner, false), (17, .dinner, false),
        (20, .dinner, false), (21, .breakfast, true), (23, .breakfast, true),
    ]

    @Test(arguments: clock)
    func theNextMealFollowsTheClock(hour: Int, slot: TodayFeed.MealSlot, isTomorrow: Bool) {
        #expect(next(at(hour)) == TodayFeed.NextMeal(slot: slot, isTomorrow: isTomorrow))
    }

    @Test func anOpenPlannedDinnerKeepsTheEveningOnTonight() {
        let curry = recipe("Curry")
        #expect(next(at(22, 30), [plan(curry, .dinner)], recipes: [curry]) == .tonight)
    }

    @Test func aPlannedDinnerWhoseRecipeIsGoneDoesNotHoldTheEvening() {
        // Curry was deleted after it was planned: nothing to cook, so late evening still looks at tomorrow.
        let curry = recipe("Curry")
        #expect(next(at(22, 30), [plan(curry, .dinner)], recipes: []).isTomorrow)
    }

    @Test func somethingCookedThisEveningWithoutAPlanMovesTheEveningOn() {
        // Cook this on a suggestion at 6pm, then Made it: no plan, but dinner is done.
        let pasta = recipe("Pasta", lastCookedAt: at(18))
        #expect(next(at(19), recipes: [pasta]).isTomorrow)
        // A lunch cooked at 1pm isn't dinner.
        let soup = recipe("Soup", lastCookedAt: at(13))
        #expect(next(at(19), recipes: [soup]) == .tonight)
        // A dessert or breakfast made in the evening isn't dinner.
        let brownie = recipe("Brownie", category: "Dessert", lastCookedAt: at(17))
        let oats = recipe("Overnight oats", category: "Breakfast", lastCookedAt: at(18))
        #expect(next(at(19), recipes: [brownie, oats]) == .tonight)
        // Yesterday evening's cook doesn't count today.
        let stew = recipe("Stew", lastCookedAt: at(19, dayOffset: -1))
        #expect(next(at(19), recipes: [stew]) == .tonight)
    }

    @Test func aCookedDinnerMovesTheEveningOnToTomorrow() {
        let curry = recipe("Curry")
        let tomorrow = TodayFeed.NextMeal(slot: .breakfast, isTomorrow: true)
        #expect(next(at(19), [plan(curry, .dinner, done: true)]) == tomorrow)
        #expect(next(at(22), [plan(curry, .dinner, done: true)]) == tomorrow)
        // Before dinner time a cooked dinner (an early one) doesn't skip lunch.
        #expect(next(at(12), [plan(curry, .dinner, done: true)]) == TodayFeed.NextMeal(slot: .lunch, isTomorrow: false))
    }

    @Test func aLaterDinnerTimeKeepsTheEveningOnTonight() {
        // Dinner at 10pm (the latest choice): tonight until 10:30, then tomorrow.
        #expect(next(at(21, 45), eatAt: 22 * 60) == .tonight)
        #expect(next(at(22, 30), eatAt: 22 * 60) == TodayFeed.NextMeal(slot: .breakfast, isTomorrow: true))
    }

    @Test func aDinnerCookedWithoutMadeItCountsAsDone() {
        // The planned recipe's last cook was today, but the plan was never ticked.
        let curry = recipe("Curry", lastCookedAt: at(19))
        #expect(next(at(21, 30), [plan(curry, .dinner)], recipes: [curry]).isTomorrow)
    }

    @Test func theClockPhaseMovesAtMealBoundariesOnly() {
        let phase = { (date: Date) in TodayFeed.NextMeal.clockPhase(at: date, eatAt: TonightTiming.defaultEatAt, calendar: cal) }
        #expect(phase(at(12)) == phase(at(13, 59)))
        // Design pass (owner 2026-11-28): lunch leads only until about 2pm, then tonight's dinner does.
        #expect(phase(at(13, 59)) != phase(at(14)))
        #expect(phase(at(14)) == phase(at(20, 59)))
        #expect(phase(at(20, 59)) != phase(at(21)))
        #expect(phase(at(23, 59)) != phase(at(0, 0, dayOffset: 1)))
    }

    @Test func theClockPhaseMovesWhenALaterDinnerTimeEnds() {
        // Dinner at 10pm: the evening ends at 10:30, inside the same meal slot, so only the late flag can move it.
        let phase = { (date: Date) in TodayFeed.NextMeal.clockPhase(at: date, eatAt: 22 * 60, calendar: cal) }
        #expect(phase(at(22, 29)) != phase(at(22, 30)))
        #expect(phase(at(22, 30)) == phase(at(23, 59)))
    }

    // MARK: Hero

    @Test func theHeroIsTitledByItsPlansOwnMeal() throws {
        // 8am with only dinner planned: the card (and VoiceOver) says tonight, not breakfast.
        let curry = recipe("Curry")
        let result = feed([curry], today: [plan(curry, .dinner)], at: at(8))
        let hero = try #require(result.hero)
        #expect(result.title(for: hero) == "Tonight")
        #expect(result.title(for: TodayFeed.Hero(recipe: curry, reason: .plannedTomorrow(.dinner))) == "Tomorrow night")
        #expect(result.title(for: TodayFeed.Hero(recipe: curry, reason: .quick(minutes: 15))) == "Breakfast")
    }

    /// Owner 2026-11-26: at breakfast time Today offered tonight's planned dinner with "7 pm" and a prep line.
    @Test func atBreakfastTimeABreakfastIdeaLeadsAndTonightsPlanFollows() {
        let pancakes = recipe("Pancakes", category: "Breakfast"), curry = recipe("Curry")
        let result = feed([pancakes, curry], today: [plan(curry, .dinner)], at: at(8))
        #expect(result.hero == TodayFeed.Hero(recipe: pancakes, reason: .quick(minutes: 15)))
        #expect(result.tonightOptions.map(\.reason) == [.quick(minutes: 15), .planned(.dinner)])
    }

    /// Design pass (owner 2026-11-28): lunch leads only until about 2pm; at 3pm tonight's planned dinner is the hero.
    @Test func midAfternoonTonightsPlannedDinnerLeads() {
        let salad = recipe("Salad"), curry = recipe("Curry")
        let result = feed([salad, curry], today: [plan(curry, .dinner)], at: at(15))
        #expect(result.hero == TodayFeed.Hero(recipe: curry, reason: .planned(.dinner)))
        #expect(result.tonightOptions.map(\.recipe) == [curry])
    }

    @Test func tonightsPlanIsSecondEvenWithManyBreakfastIdeas() {
        let ideas = (1...4).map { recipe("Breakfast \($0)", category: "Breakfast") }, curry = recipe("Curry")
        let result = feed(ideas + [curry], today: [plan(curry, .dinner)], at: at(8))
        #expect(result.tonightOptions.dropFirst().first?.reason == .planned(.dinner))
    }

    @Test func aDinnerThatNeedsMorningPrepStillLeadsAtBreakfast() {
        let pancakes = recipe("Pancakes", category: "Breakfast")
        let stew = RecipeModel(
            name: "Stew", category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: [], prePrepInstructions: [],
            instructions: ["Defrost the chicken in the fridge", "Simmer for an hour"], notes: ""
        )
        let result = feed([pancakes, stew], today: [plan(stew, .dinner)], at: at(8))
        #expect(result.hero?.reason == .planned(.dinner))
    }

    @Test func aMainIsNotPassedOffAsABreakfastIdeaOverTonightsPlan() {
        let wrap = recipe("Wrap"), curry = recipe("Curry")
        let result = feed([wrap, curry], today: [plan(curry, .dinner)], at: at(8))
        #expect(result.hero?.reason == .planned(.dinner))
    }

    @Test func aPlannedBreakfastLeadsInTheMorning() {
        let porridge = recipe("Porridge", category: "Breakfast"), curry = recipe("Curry")
        let result = feed([porridge, curry], today: [plan(curry, .dinner), plan(porridge, .breakfast)], at: at(8))
        #expect(result.tonightOptions.map(\.reason) == [.planned(.breakfast), .planned(.dinner)])
    }

    @Test func aMissedMealComesAfterTheMealsStillAhead() {
        let porridge = recipe("Porridge", category: "Breakfast"), curry = recipe("Curry")
        let result = feed([porridge, curry], today: [plan(porridge, .breakfast), plan(curry, .dinner)], at: at(13))
        #expect(result.tonightOptions.map(\.reason) == [.planned(.dinner), .planned(.breakfast)])
    }

    @Test func lateEveningLeadsWithTomorrowsPlannedBreakfast() throws {
        let porridge = recipe("Porridge", category: "Breakfast"), curry = recipe("Curry")
        let result = feed([porridge, curry], tomorrow: [plan(porridge, .breakfast, dayOffset: 1)], at: at(22))
        #expect(result.hero == TodayFeed.Hero(recipe: porridge, reason: .plannedTomorrow(.breakfast)))
        let hero = try #require(result.hero)
        #expect(result.caption(for: hero) == "Planned for tomorrow's breakfast")
    }

    @Test func lateEveningKeepsTonightsOpenDinner() {
        let curry = recipe("Curry"), porridge = recipe("Porridge", category: "Breakfast")
        let result = feed(
            [curry, porridge], today: [plan(curry, .dinner)], tomorrow: [plan(porridge, .breakfast, dayOffset: 1)],
            at: at(22)
        )
        #expect(result.hero == TodayFeed.Hero(recipe: curry, reason: .planned(.dinner)))
    }

    @Test func lateEveningSuggestsABreakfastAndSaysSo() throws {
        let curry = recipe("Curry"), pancakes = recipe("Pancakes", category: "Breakfast")
        let result = feed([curry, pancakes], at: at(22))
        let hero = try #require(result.hero)
        #expect(hero.recipe == pancakes)
        #expect(result.caption(for: hero) == "For tomorrow's breakfast · Ready in \(DurationFormatter.label(minutes: 15))")
    }

    @Test(arguments: [(8, "For breakfast"), (12, "For lunch"), (18, "For tonight")])
    func aSuggestionNamesItsMeal(hour: Int, label: String) throws {
        let result = feed([recipe("Curry")], at: at(hour))
        let hero = try #require(result.hero)
        #expect(result.caption(for: hero) == "\(label) · Ready in \(DurationFormatter.label(minutes: 15))")
    }
}
