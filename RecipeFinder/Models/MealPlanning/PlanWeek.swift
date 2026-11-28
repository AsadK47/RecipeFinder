import Foundation

/// Plan's week (design pass 2026-11-28): a rolling seven nights from tonight — the window Today's "This week" uses —
/// stepped a week at a time; past nights folded (Screen rule 5); and one main action (rule 1). Replaced the calendar
/// week, which on a Saturday drew six of seven nights as past. Pure, so the rules are testable with a fixed calendar.
enum PlanWeek {
    /// What the main button does for the shown nights.
    enum Action: Equatable {
        /// A night from tonight on has no dinner: deal the deck for them.
        case planMyWeek
        /// Every night ahead has a dinner: shopping is the next step (Groceries turns the plan into a list).
        case getGroceries
        /// History: nothing to plan or buy for nights that have gone.
        case none
    }

    /// The seven nights `weeksFromNow` weeks on: 0 is tonight on, 1 the seven after, -1 the seven before tonight.
    static func nights(weeksFromNow offset: Int, today: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.date(byAdding: .day, value: 7 * offset, to: calendar.startOfDay(for: today)) ?? today
        return MealPlanCalendar(calendar: calendar).rollingWeek(from: start)
    }

    /// The `weeksFromNow` whose nights hold `date` (a Sunday nudge's Monday, say).
    static func offset(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        // Floor, not truncate: the night before tonight is last week (-1), not this one.
        return days >= 0 ? days / 7 : -((-days + 6) / 7)
    }

    /// The nights Plan draws: every night from tonight on, and a past night only when it holds a dinner — Plan's
    /// plans are already filtered to what was cooked (`MealPlanModel.isShown`). A missed night is never a dead tile.
    static func shown(_ nights: [WeekDinners.Night]) -> [WeekDinners.Night] {
        nights.filter { !$0.isPast || $0.plan != nil }
    }

    /// Dinners cooked in the seven nights before `weeksFromNow`'s, for "Last week: N cooked →"; one per night, so a
    /// synced twin can't count twice. Weeks ahead fold nothing.
    static func cookedBefore(
        weeksFromNow offset: Int, plans: [MealPlanModel], recipes: [RecipeModel], today: Date,
        calendar: Calendar = .current
    ) -> Int {
        guard offset <= 0 else { return 0 }
        let startOfToday = calendar.startOfDay(for: today)
        let before = Set(nights(weeksFromNow: offset - 1, today: today, calendar: calendar))
        let cooked = plans.filter { plan in
            plan.mealTime == .dinner && plan.date < startOfToday
                && before.contains(calendar.startOfDay(for: plan.date))
                && plan.wasCooked(in: recipes, calendar: calendar)
        }
        return Set(cooked.map { calendar.startOfDay(for: $0.date) }).count
    }

    /// The folded line for `cookedBefore`; nil hides it (Screen rule 6: no empty zeros).
    static func foldTitle(cooked: Int, weeksFromNow offset: Int) -> String? {
        guard cooked > 0 else { return nil }
        return "\(offset == 0 ? "Last week" : "Week before"): \(cooked) cooked"
    }

    /// The `weeksFromNow` a request opens on (a Sunday nudge's Monday, the new today after midnight): never history —
    /// a nudge tapped days late still opens on nights the cook can plan.
    static func opening(showing date: Date, today: Date, calendar: Calendar = .current) -> Int {
        max(0, offset(showing: date, today: today, calendar: calendar))
    }

    /// The main button for `weeksFromNow`'s `nights`. Plan my week shows exactly when the deck has a night to deal
    /// (`PlanDeck.emptyDinnerDays`, which counts a weekly dinner's night as taken before its copy exists). Get
    /// groceries only for tonight's seven nights: Groceries' plan card covers seven nights from today, so a full week
    /// further on would open a list without its dishes.
    static func action(
        weeksFromNow offset: Int, nights: [Date], plans: [MealPlanModel], today: Date, calendar: Calendar = .current
    ) -> Action {
        guard offset >= 0 else { return .none }
        let empty = PlanDeck.emptyDinnerDays(week: nights, plans: plans, today: today, calendar: calendar)
        if !empty.isEmpty { return .planMyWeek }
        return offset == 0 ? .getGroceries : .none
    }
}
