import Testing
import Foundation
@testable import RecipeFinder

/// Plan's calendar (vision reset 2026-11-29): a Monday–Sunday week stepped a week at a time and a Monday-first month
/// grid, with Fill the week for me only while a night ahead is empty (no button for a full week). Replaced the rolling seven nights from tonight — its
/// tests (nightsStartTonight, planAndTodayShareOneWindow, the fold and shown-night tests) went with that feature.
@Suite struct PlanWeekTests {

    /// Sunday-first on purpose: Plan's weeks still run Monday to Sunday.
    private let cal: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "en_US")
        cal.firstWeekday = 1
        cal.timeZone = TimeZone(identifier: "Europe/London") ?? .current
        return cal
    }()

    /// Saturday 28 Nov 2026, 15:00 London: its week runs Monday 23 to Sunday 29.
    private var now: Date {
        cal.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 15)) ?? Date()
    }

    private func day(_ offset: Int, hour: Int = 19) -> Date {
        let start = cal.startOfDay(for: now)
        let date = cal.date(byAdding: .day, value: offset, to: start) ?? start
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: date) ?? date
    }

    private func recipe(_ name: String) -> RecipeModel {
        TestFixtures.recipe(
            name: name, prepTime: "5 min", cookingTime: "10 min",
            ingredients: [Ingredient(baseQuantity: 1, unit: "", name: "egg")], instructions: ["Cook"]
        )
    }

    private func plan(_ recipe: RecipeModel, on offset: Int, recurring: Bool = false) -> MealPlanModel {
        MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: day(offset), mealTime: .dinner,
                      isRecurring: recurring)
    }

    private func nights(_ offset: Int = 0) -> [Date] {
        PlanWeek.nights(weeksFromNow: offset, today: now, calendar: cal)
    }

    // MARK: Week

    @Test func aWeekRunsMondayToSunday() {
        #expect(nights() == (-5...1).map { cal.startOfDay(for: day($0)) })
        #expect(cal.component(.weekday, from: nights()[0]) == 2)
    }

    @Test func nextWeekStartsTheMondayAfter() {
        #expect(nights(1) == (2...8).map { cal.startOfDay(for: day($0)) })
    }

    @Test func lastWeekIsTheMondayToSundayBefore() {
        #expect(nights(-1) == (-12 ... -6).map { cal.startOfDay(for: day($0)) })
    }

    /// Sunday the 29th is still this week; Monday the 30th starts the next.
    @Test(arguments: [(0, 0), (1, 0), (-5, 0), (2, 1), (8, 1), (9, 2), (-6, -1), (-12, -1), (-13, -2)])
    func offsetHoldsTheDate(dayOffset: Int, expected: Int) {
        #expect(PlanWeek.offset(showing: day(dayOffset), today: now, calendar: cal) == expected)
    }

    /// A Sunday nudge tapped days late names a Monday already gone: open this week, not history.
    @Test(arguments: [(-5, 0), (-9, 0), (2, 1)])
    func aRequestNeverOpensOnHistory(dayOffset: Int, expected: Int) {
        #expect(PlanWeek.opening(showing: day(dayOffset), today: now, calendar: cal) == expected)
    }

    /// The header shows every week by its dates, this one too ("‹ 23–29 Nov ›", Plan redesign slice 1), read in the
    /// calendar's own time zone so the day numbers can't slip a day on a host west of London; British order on this
    /// en_US calendar (SHIP_BAR F10).
    @Test(arguments: [(0, ["23", "29"], ["Nov"]), (1, ["30", "6"], ["Nov", "Dec"]), (-1, ["16", "22"], ["Nov"]),
                      (2, ["7", "13"], ["Dec"])])
    func everyWeekShowsItsDates(offset: Int, days: [String], months: [String]) {
        let title = PlanWeek.title(nights: nights(offset), calendar: cal)
        #expect(title.split(whereSeparator: { !$0.isNumber }).map(String.init) == days)
        for month in months { #expect(title.contains(month)) }
        #expect(title.hasPrefix(days[0]))
        #expect(title.hasSuffix(months[months.count - 1]))
        #expect(!title.contains("week"))
    }

    /// VoiceOver still hears which week it is, before the dates.
    @Test(arguments: [(0, "This week"), (1, "Next week"), (-1, "Last week")])
    func nearWeeksAreNamedAloud(offset: Int, name: String) {
        let spoken = PlanWeek.spokenTitle(weeksFromNow: offset, nights: nights(offset), calendar: cal)
        #expect(spoken == "\(name), \(PlanWeek.title(nights: nights(offset), calendar: cal))")
    }

    @Test func furtherWeeksAreSpokenByTheirDates() {
        #expect(PlanWeek.spokenTitle(weeksFromNow: 2, nights: nights(2), calendar: cal)
                == PlanWeek.title(nights: nights(2), calendar: cal))
    }

    /// The header's one text button names the other view: "Month" in Week, "Week" in Month.
    @Test func theModeButtonOffersTheOtherView() {
        #expect(PlanWeek.Mode.week.other == .month)
        #expect(PlanWeek.Mode.month.other == .week)
    }

    /// The strip opens on today (so today's breakfast shows with no tap), a week ahead on its Monday, a week gone on
    /// its Monday too — never a day outside the strip.
    @Test func aWeekOpensOnTodayOrItsFirstDay() {
        #expect(PlanWeek.openingDay(nights: nights(), today: now, calendar: cal) == cal.startOfDay(for: now))
        #expect(PlanWeek.openingDay(nights: nights(1), today: now, calendar: cal) == nights(1).first)
        #expect(PlanWeek.openingDay(nights: nights(-1), today: now, calendar: cal) == nights(-1).first)
    }

    @Test func aWeekRunsAcrossNewYear() {
        let wednesday = cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 9)) ?? now
        let week = PlanWeek.nights(weeksFromNow: 0, today: wednesday, calendar: cal)
        #expect(week.first == cal.date(from: DateComponents(year: 2026, month: 12, day: 28)))
        #expect(week.last == cal.date(from: DateComponents(year: 2027, month: 1, day: 3)))
        let nextMonday = cal.date(from: DateComponents(year: 2027, month: 1, day: 4, hour: 18)) ?? now
        #expect(PlanWeek.offset(showing: nextMonday, today: wednesday, calendar: cal) == 1)
        #expect(PlanWeek.monthsFromNow(showing: nextMonday, today: wednesday, calendar: cal) == 1)
    }

    /// The clocks go forward on Sunday 29 Mar 2026 in London: still seven midnights, Monday to Sunday.
    @Test func aWeekKeepsItsDaysOverAClockChange() {
        let thursday = cal.date(from: DateComponents(year: 2026, month: 3, day: 26, hour: 12)) ?? now
        let week = PlanWeek.nights(weeksFromNow: 0, today: thursday, calendar: cal)
        #expect(week.count == 7)
        #expect(week.map { cal.component(.day, from: $0) } == [23, 24, 25, 26, 27, 28, 29])
        #expect(week.allSatisfy { cal.component(.hour, from: $0) == 0 })
        let next = PlanWeek.nights(weeksFromNow: 1, today: thursday, calendar: cal)
        #expect(next.map { cal.component(.day, from: $0) } == [30, 31, 1, 2, 3, 4, 5])
    }

    // MARK: Month

    /// November 2026 starts on a Sunday: six pads before it in a Monday-first grid.
    @Test func monthGridIsMondayFirst() {
        let grid = PlanWeek.monthDays(monthsFromNow: 0, today: now, calendar: cal)
        #expect(grid.count % 7 == 0)
        #expect(grid.prefix(6).allSatisfy { $0 == nil })
        #expect(grid[6] == cal.date(from: DateComponents(year: 2026, month: 11, day: 1)))
        #expect(grid.compactMap { $0 }.count == 30)
    }

    /// A pin, not a red test: en_US and en_GB both read "December 2026".
    @Test func monthHeaderNamesMonthAndYear() {
        #expect(PlanWeek.monthTitle(monthsFromNow: 1, today: now, calendar: cal) == "December 2026")
    }

    @Test func nextMonthIsDecember() {
        let days = PlanWeek.monthDays(monthsFromNow: 1, today: now, calendar: cal).compactMap { $0 }
        #expect(days.count == 31)
        #expect(days.first == cal.date(from: DateComponents(year: 2026, month: 12, day: 1)))
        // 1 Dec 2026 is a Tuesday: one pad (Monday) before it.
        #expect(PlanWeek.monthDays(monthsFromNow: 1, today: now, calendar: cal).first == .some(nil))
    }

    @Test(arguments: [(0, 0), (3, 1), (-28, -1), (33, 1), (34, 2)])
    func monthOffsetHoldsTheDate(dayOffset: Int, expected: Int) {
        #expect(PlanWeek.monthsFromNow(showing: day(dayOffset), today: now, calendar: cal) == expected)
    }

    // MARK: Main action

    @Test func anEmptyNightAheadOffersFillTheWeek() {
        let soup = recipe("Soup")
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: [plan(soup, on: 0)], reading: .read, today: now,
                                calendar: cal) == .fillTheWeek)
    }

    /// Monday to Friday have gone: they can't be planned, so two dinners fill the week. Get groceries left Plan
    /// (redesign slice 5, owner 2026-12-07): Groceries' "From your plan" card turns the plan into the list.
    @Test func aFullWeekAheadOffersNothing() {
        let soup = recipe("Soup")
        let plans = [plan(soup, on: 0), plan(soup, on: 1)]
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, reading: .read, today: now, calendar: cal) == .none)
    }

    @Test func aWeeklyDinnerFillsItsNight() {
        let soup = recipe("Soup")
        // Sunday's dinner repeats from last Sunday; its copy isn't made yet, but the night is still taken.
        let plans = [plan(soup, on: 0), plan(soup, on: -6, recurring: true)]
        #expect(PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, reading: .read, today: now, calendar: cal) == .none)
    }

    @Test func lastWeekOffersNothing() {
        #expect(PlanWeek.action(weeksFromNow: -1, nights: nights(-1), plans: [], reading: .read, today: now, calendar: cal) == .none)
    }

    @Test func aFullWeekLaterOffersNothing() {
        let soup = recipe("Soup")
        let plans = (2...8).map { plan(soup, on: $0) }
        #expect(PlanWeek.action(weeksFromNow: 1, nights: nights(1), plans: plans, reading: .read, today: now, calendar: cal) == .none)
    }

    @Test func anEmptyNightNextWeekOffersFillTheWeek() {
        #expect(PlanWeek.action(weeksFromNow: 1, nights: nights(1), plans: [], reading: .read, today: now, calendar: cal) == .fillTheWeek)
    }

    /// Before the library is read the deck has no dish to deal, and would open on "That's every dish for now".
    @Test func aWeekWaitsForTheRecipesToLoad() {
        let soup = recipe("Soup")
        let full = [plan(soup, on: 0), plan(soup, on: 1)]
        let action = { (plans: [MealPlanModel]) in
            PlanWeek.action(weeksFromNow: 0, nights: nights(), plans: plans, reading: .loading, today: now, calendar: cal)
        }
        #expect(action([]) == .waitForRecipes)
        #expect(action(full) == .none)
    }

    @Test("An unread library offers Try again on any week", arguments: [-1, 0, 1])
    func anUnreadLibraryOffersTryAgain(week: Int) {
        let soup = recipe("Soup")
        for plans in [[], (0...8).map { plan(soup, on: $0) }] {
            #expect(PlanWeek.action(weeksFromNow: week, nights: nights(week), plans: plans, reading: .unread, today: now,
                                    calendar: cal) == .tryAgain)
        }
    }

    /// Try again keeps its place while it loads, on a full or past week too, and only until that load ends.
    @Test("Try again shows it's loading on any week", arguments: [-1, 0, 1])
    func tryAgainShowsItsLoading(week: Int) {
        let soup = recipe("Soup")
        let full = (0...13).map { plan(soup, on: $0) }
        let action = { (reading: LibraryReading) in
            PlanWeek.action(weeksFromNow: week, nights: nights(week), plans: full, reading: reading, triedAgain: true,
                            today: now, calendar: cal)
        }
        #expect(action(.loading) == .tryingAgain)
        #expect(action(.unread) == .tryAgain)
        #expect(action(.read) == .none)
    }

    @Test func onlyTryAgainShowsInMonth() {
        let shown: [PlanWeek.Action] = [.fillTheWeek, .waitForRecipes, .tryAgain, .tryingAgain, .none].filter(\.loadsRecipes)
        #expect(shown == [.tryAgain, .tryingAgain])
    }
}
