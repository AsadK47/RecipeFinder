import Testing
import Foundation
@testable import RecipeFinder

/// Plan's week (design pass 2026-11-28, Screen rules 1 and 5): a rolling seven nights from tonight — the window Today
/// uses — past nights folded into "Last week: N cooked →", and Plan my week only while a night ahead is empty.
@Suite struct PlanWeekTests {

    /// Monday-first, so the calendar week holding a Saturday starts five days before it.
    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_GB")
        cal.firstWeekday = 2
        cal.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return cal
    }()

    /// Saturday 28 Nov 2026, 15:00 London: the day the brief found six of seven tiles dead.
    private var now: Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 15)) ?? Date()
    }

    private func day(_ offset: Int, hour: Int = 19) -> Date {
        let start = cal.startOfDay(for: now)
        let date = cal.date(byAdding: .day, value: offset, to: start) ?? start
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }

    private func recipe(_ name: String, lastCooked: Date? = nil) -> RecipeModel {
        RecipeModel(
            name: name, category: "Main", difficulty: "Basic", prepTime: "5 min", cookingTime: "10 min",
            baseServings: 2, ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "egg")],
            prePrepInstructions: [], instructions: ["Cook"], notes: "", lastCookedAt: lastCooked
        )
    }

    private func plan(
        _ recipe: RecipeModel, on offset: Int, _ time: MealTime = .dinner, completed: Bool = false,
        recurring: Bool = false
    ) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: day(offset), mealTime: time,
                      isCompleted: completed, isRecurring: recurring)
    }

    private func nights(_ offset: Int = 0) -> [Date] {
        PlanWeek.nights(weeksFromNow: offset, today: now, calendar: cal)
    }

    // MARK: Window

    @Test func nightsStartTonight() {
        #expect(nights() == (0..<7).map { cal.startOfDay(for: day($0)) })
    }

    @Test func nextWeekIsTheSevenNightsAfter() {
        #expect(nights(1) == (7..<14).map { cal.startOfDay(for: day($0)) })
    }

    @Test func lastWeekIsTheSevenNightsBeforeTonight() {
        #expect(nights(-1) == (-7..<0).map { cal.startOfDay(for: day($0)) })
    }

    @Test func planAndTodayShareOneWindow() {
        let today = TodayWeek.make(recipes: [], plans: [], tonightIDs: [], now: now, calendar: cal)
        #expect(nights() == today.days.map(\.date))
    }

    @Test(arguments: [(0, 0), (6, 0), (7, 1), (13, 1), (14, 2), (-1, -1), (-7, -1), (-8, -2)])
    func offsetHoldsTheDate(dayOffset: Int, expected: Int) {
        #expect(PlanWeek.offset(showing: day(dayOffset), today: now, calendar: cal) == expected)
    }

    /// A Sunday nudge tapped on Wednesday names a Monday already gone: open tonight's nights, not empty history.
    @Test(arguments: [(-2, 0), (-9, 0), (1, 0), (8, 1)])
    func aRequestNeverOpensOnHistory(dayOffset: Int, expected: Int) {
        #expect(PlanWeek.opening(showing: day(dayOffset), today: now, calendar: cal) == expected)
    }

    // MARK: Fold

    private func night(_ offset: Int, planned: Bool) -> WeekDinners.Night {
        let dish = recipe("Soup")
        return WeekDinners.Night(
            date: cal.startOfDay(for: day(offset)), plan: planned ? plan(dish, on: offset) : nil, recipe: nil,
            isToday: offset == 0, isPast: offset < 0
        )
    }

    @Test func pastEmptyNightsAreHidden() {
        let shown = PlanWeek.shown([night(-2, planned: false), night(-1, planned: false), night(0, planned: false)])
        #expect(shown.map(\.date) == [cal.startOfDay(for: day(0))])
    }

    @Test func pastCookedNightsAndEmptyNightsAheadStay() {
        let shown = PlanWeek.shown([night(-1, planned: true), night(0, planned: false), night(1, planned: false)])
        #expect(shown.count == 3)
    }

    @Test func lastWeekCountsItsCookedDinners() {
        let curry = recipe("Curry", lastCooked: day(-3, hour: 20))
        let soup = recipe("Soup")
        let toast = recipe("Toast")
        let plans = [
            plan(curry, on: -3),                     // cooked (last cooked that night)
            plan(soup, on: -2, completed: true),     // cooked (ticked)
            plan(soup, on: -1),                      // planned, never cooked
            plan(toast, on: -4, .lunch, completed: true), // not a dinner
            plan(soup, on: -9, completed: true),     // the week before
            plan(soup, on: 0, completed: true),      // tonight: not last week
        ]
        #expect(PlanWeek.cookedBefore(weeksFromNow: 0, plans: plans, recipes: [curry, soup, toast],
                                      today: now, calendar: cal) == 2)
    }

    @Test func historyFoldsTheWeekBeforeIt() {
        let soup = recipe("Soup")
        let plans = [plan(soup, on: -9, completed: true), plan(soup, on: -2, completed: true)]
        #expect(PlanWeek.cookedBefore(weeksFromNow: -1, plans: plans, recipes: [soup], today: now, calendar: cal) == 1)
    }

    @Test func weeksAheadFoldNothing() {
        let soup = recipe("Soup")
        let plans = [plan(soup, on: 3, completed: true)]
        #expect(PlanWeek.cookedBefore(weeksFromNow: 1, plans: plans, recipes: [soup], today: now, calendar: cal) == 0)
    }

    @Test func foldTitleNamesTheCount() {
        #expect(PlanWeek.foldTitle(cooked: 4, weeksFromNow: 0) == "Last week: 4 cooked")
        #expect(PlanWeek.foldTitle(cooked: 1, weeksFromNow: -1) == "Week before: 1 cooked")
    }

    @Test func noCookedDinnersHidesTheFold() {
        #expect(PlanWeek.foldTitle(cooked: 0, weeksFromNow: 0) == nil)
    }

    // MARK: Main action

    @Test func anEmptyNightAheadOffersPlanMyWeek() {
        let soup = recipe("Soup")
        let plans = (0..<6).map { plan(soup, on: $0) }
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, today: now, calendar: cal) == .planMyWeek)
    }

    @Test func aFullWeekOffersGroceries() {
        let soup = recipe("Soup")
        let plans = (0..<7).map { plan(soup, on: $0) }
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, today: now, calendar: cal) == .getGroceries)
    }

    @Test func aWeeklyDinnerFillsItsNight() {
        let soup = recipe("Soup")
        // Friday's dinner repeats; its copy for next Friday isn't made yet, but the night is still taken.
        let plans = (0..<6).map { plan(soup, on: $0) } + [plan(soup, on: -1, recurring: true)]
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, today: now, calendar: cal) == .getGroceries)
    }

    @Test func lastWeekOffersNothing() {
        #expect(PlanWeek.action(weeksFromNow: -1, nights: nights(-1), plans: [], today: now, calendar: cal) == .empty)
    }

    /// Groceries' plan card covers seven nights from today, so a full week further on offers no Get groceries
    /// (it would open a list without those dishes — reviewer 2026-11-28).
    @Test func aFullWeekAheadOffersNoGroceries() {
        let soup = recipe("Soup")
        let plans = (7..<14).map { plan(soup, on: $0) }
        #expect(PlanWeek.action(weeksFromNow: 1, nights: nights(1), plans: plans, today: now, calendar: cal) == .empty)
    }

    @Test func anEmptyNightNextWeekOffersPlanMyWeek() {
        #expect(PlanWeek.action(weeksFromNow: 1, nights: nights(1), plans: [], today: now, calendar: cal) == .planMyWeek)
    }
}
