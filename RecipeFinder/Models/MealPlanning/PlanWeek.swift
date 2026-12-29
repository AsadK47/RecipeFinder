import Foundation

/// Plan's calendar (vision reset 2026-11-29): a Monday–Sunday week stepped a week at a time, or a Monday-first month
/// grid, with one main action at the bottom of the week (Screen rule 1). Replaced the rolling seven nights from tonight (design
/// pass 2026-11-28), which the owner found confusing to plan with. Pure, so the rules are testable with a fixed calendar.
enum PlanWeek {
    /// What the main button does for the shown week. Get groceries left Plan (redesign slice 5, owner 2026-12-07):
    /// Groceries' own "From your plan" card turns the plan into the list.
    enum Action: Equatable {
        /// A night from tonight on has no dinner: "Fill the week for me" deals the deck (Plan my week) for them.
        case fillTheWeek
        /// The same button waiting: the deck needs the recipes, and they're still loading.
        case waitForRecipes
        /// The recipes couldn't be read, so there's nothing to deal and planned meals have no picture: load them again.
        case tryAgain
        /// Try again was tapped and the recipes are loading: the button spins where it was, on a full week too.
        case tryingAgain
        /// Every night ahead has a dinner, or the week has gone: nothing to fill.
        case none

        /// About the library, not the week, so Month shows it too.
        var loadsRecipes: Bool { self == .tryAgain || self == .tryingAgain }
    }

    /// Week or Month: the header's text button names the other one.
    enum Mode: String {
        case week = "Week"
        case month = "Month"
        var other: Mode { self == .week ? .month : .week }
    }

    /// How far either way ‹ › go: a year of weeks or months, enough for a holiday or a look back.
    static let furthestWeeks = 52
    static let furthestMonths = 12

    /// `calendar` with Monday first: Plan's weeks run Monday to Sunday whatever the region (the product spec).
    static func mondayFirst(_ calendar: Calendar) -> Calendar {
        var monday = calendar
        monday.firstWeekday = 2
        return monday
    }

    /// Monday to Sunday of the week `weeksFromNow` weeks from the one holding `today`.
    static func nights(weeksFromNow offset: Int, today: Date, calendar: Calendar = .current) -> [Date] {
        let monday = mondayFirst(calendar)
        let start = monday.startOfDay(for: today)
        let shifted = monday.date(byAdding: .day, value: 7 * offset, to: start) ?? start
        return MealPlanCalendar(calendar: monday).daysInWeek(containing: shifted)
    }

    /// The `weeksFromNow` whose Monday–Sunday holds `date` (a Sunday nudge's Monday, a day picked in Month).
    static func offset(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        let monday = mondayFirst(calendar)
        guard let from = monday.dateInterval(of: .weekOfYear, for: today)?.start,
              let to = monday.dateInterval(of: .weekOfYear, for: date)?.start else { return 0 }
        // Both are Mondays, so the day count is a whole number of weeks.
        return (monday.dateComponents([.day], from: from, to: to).day ?? 0) / 7
    }

    /// The day a shown week opens on: today in this week, the first day of a week ahead, Monday of a week gone (read
    /// only) — always one in the strip, so its meals show with no tap.
    static func openingDay(nights: [Date], today: Date, calendar: Calendar = .current) -> Date {
        let start = calendar.startOfDay(for: today)
        return nights.first { calendar.startOfDay(for: $0) >= start } ?? nights.first ?? start
    }

    /// The `weeksFromNow` a request opens on: never history — a nudge tapped days late opens this week.
    static func opening(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        max(0, offset(showing: date, today: today, calendar: calendar))
    }

    /// The week's dates ("30 Nov – 6 Dec") for every week, this one too (Plan redesign slice 1, owner 2026-12-07).
    static func title(nights: [Date], calendar: Calendar = .current) -> String {
        guard let first = nights.first, let last = nights.last else { return "" }
        return BritishDate.range(first, last, calendar: calendar)
    }

    /// What VoiceOver reads for the header: "This week, 30 Nov – 6 Dec"; weeks further off by their dates alone.
    static func spokenTitle(weeksFromNow: Int, nights: [Date], calendar: Calendar = .current) -> String {
        let dates = title(nights: nights, calendar: calendar)
        switch weeksFromNow {
        case 0: return "This week, \(dates)"
        case 1: return "Next week, \(dates)"
        case -1: return "Last week, \(dates)"
        default: return dates
        }
    }

    /// The month `monthsFromNow` from today's as a Monday-first grid: `nil` pads, one entry per day.
    static func monthDays(monthsFromNow offset: Int, today: Date, calendar: Calendar = .current) -> [Date?] {
        let monday = mondayFirst(calendar)
        guard let date = month(offset, today: today, calendar: monday) else { return [] }
        return MealPlanCalendar(calendar: monday).monthGrid(containing: date)
    }

    /// The `monthsFromNow` whose month holds `date`.
    static func monthsFromNow(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        let from = calendar.dateComponents([.year, .month], from: today)
        let to = calendar.dateComponents([.year, .month], from: date)
        return ((to.year ?? 0) - (from.year ?? 0)) * 12 + (to.month ?? 0) - (from.month ?? 0)
    }

    /// "December 2026".
    static func monthTitle(monthsFromNow offset: Int, today: Date, calendar: Calendar = .current) -> String {
        month(offset, today: today, calendar: calendar).map { BritishDate.month($0, calendar: calendar) } ?? ""
    }

    /// The main button for `weeksFromNow`'s `nights`: Fill the week for me shows exactly when the deck has a night to
    /// deal (`PlanDeck.emptyDinnerDays`, which counts a weekly dinner's night as taken before its copy exists) and the
    /// library is read: a deck built before that has no dish, and would say every one had been dealt.
    static func action(
        weeksFromNow offset: Int, nights: [Date], plans: [MealPlanModel], reading: LibraryReading, triedAgain: Bool = false,
        today: Date, calendar: Calendar = .current
    ) -> Action {
        // Any week, full or gone: its planned meals can't open either.
        if reading == .unread { return .tryAgain }
        if reading == .loading, triedAgain { return .tryingAgain }
        guard offset >= 0 else { return .none }
        let empty = PlanDeck.emptyDinnerDays(week: nights, plans: plans, today: today, calendar: calendar)
        if empty.isEmpty { return .none }
        return reading == .loading ? .waitForRecipes : .fillTheWeek
    }

    private static func month(_ offset: Int, today: Date, calendar: Calendar) -> Date? {
        guard let first = calendar.dateInterval(of: .month, for: today)?.start else { return nil }
        return calendar.date(byAdding: .month, value: offset, to: first)
    }
}
