import Foundation

/// Plan's week: seven nights shown a week at a time, past nights folded (Screen rule 5), and the one main action.
/// Pure, so the rules are testable with a fixed calendar.
enum PlanWeek {
    /// What the main button does for the shown nights (Screen rule 1: one filled button).
    enum Action: Equatable {
        case planMyWeek
        case getGroceries
        /// History: nothing to plan or buy for nights that have gone.
        case none
    }

    /// The seven nights `weeksFromNow` weeks on.
    static func nights(weeksFromNow offset: Int, today: Date, calendar: Calendar = .current) -> [Date] {
        let planner = MealPlanCalendar(calendar: calendar)
        let day = calendar.date(byAdding: .weekOfYear, value: offset, to: today) ?? today
        return planner.daysInWeek(containing: day)
    }

    /// The `weeksFromNow` whose nights hold `date`.
    static func offset(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        0
    }

    /// The nights Plan draws.
    static func shown(_ nights: [WeekDinners.Night]) -> [WeekDinners.Night] {
        nights
    }

    /// Dinners cooked in the seven nights before the shown ones.
    static func cookedBefore(
        weeksFromNow offset: Int, plans: [MealPlanModel], recipes: [RecipeModel], today: Date,
        calendar: Calendar = .current
    ) -> Int {
        0
    }

    /// The folded line for `cookedBefore`.
    static func foldTitle(cooked: Int, weeksFromNow offset: Int) -> String? {
        nil
    }

    /// The main button for `nights`.
    static func action(
        nights: [Date], plans: [MealPlanModel], today: Date, calendar: Calendar = .current
    ) -> Action {
        .planMyWeek
    }
}
