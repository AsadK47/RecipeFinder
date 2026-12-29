import Foundation

/// Plan's week as a day strip over one day's meals (owner 2026-12-07 chose option A): seven days across the top, the
/// picked day's dinner as a photo card and its other meals under it, each named with no tap. Replaced the one-row-a-night
/// list, where a breakfast only showed as "+1 more" on a planned dinner and not at all on a day without one. Pure, so
/// the rules are testable with a fixed calendar.
enum PlanDay {
    /// One day in the strip.
    struct Cell: Equatable, Identifiable {
        let date: Date
        /// Planned meal times this day, one dot each (a synced twin counts once).
        let mealCount: Int
        let isToday: Bool
        let isPast: Bool
        var id: Date { date }
        /// A past day that had a meal reads as done (dimmed); any other past day looks like a day ahead (owner 2026-12-07).
        var isDone: Bool { isPast && mealCount > 0 }
    }

    /// One meal slot on the picked day: planned (`plan`) or free to fill.
    struct Meal: Equatable, Identifiable {
        let mealTime: MealTime
        let plan: MealPlanModel?
        /// The dish behind `plan`; nil when free, the recipe was deleted or the library isn't read yet.
        let recipe: RecipeModel?
        var id: MealTime { mealTime }
        /// "Breakfast · Porridge", or "Breakfast" while free.
        var label: String { plan.map { "\(mealTime.rawValue) · \($0.recipeName)" } ?? mealTime.rawValue }
    }

    /// What a planned meal's long-press menu offers, in menu order (and its VoiceOver hint, `hint(for:isPast:reading:)`).
    enum Action: Equatable {
        case cook, move, repeatWeekly, stopRepeating, remind, editReminder, removeReminder, takeOff, takeOffAndStop
    }

    static func cells(week: [Date], plans: [MealPlanModel], today: Date, calendar: Calendar = .current) -> [Cell] {
        let startOfToday = calendar.startOfDay(for: today)
        return week.map { date in
            Cell(
                date: date,
                mealCount: Set(plans.filter { $0.isOn(date, calendar: calendar) }.map(\.mealTime)).count,
                isToday: calendar.isDate(date, inSameDayAs: today),
                isPast: calendar.startOfDay(for: date) < startOfToday
            )
        }
    }

    /// The day's meals in the order drawn: dinner first (the photo card, planned or not), then breakfast and lunch
    /// (free ones invite a plan) and a snack once planned — or free once the other three are, so a full day can still
    /// take one. A past day keeps only what it had — nothing to fill.
    static func meals(
        on date: Date, plans: [MealPlanModel], recipes: [RecipeModel], isPast: Bool, calendar: Calendar = .current
    ) -> [Meal] {
        let meal = { (mealTime: MealTime) -> Meal in
            let plan = plans.first { $0.isSlot(date, mealTime, calendar: calendar) }
            return Meal(mealTime: mealTime, plan: plan, recipe: plan.flatMap { $0.recipe(in: recipes) })
        }
        let all = [meal(.dinner)] + [MealTime.breakfast, .lunch, .snack].map(meal)
        let mainsFull = all.filter { $0.mealTime != .snack }.allSatisfy { $0.plan != nil }
        return all.enumerated().filter { index, meal in
            index == 0 || meal.plan != nil || (!isPast && (meal.mealTime != .snack || mainsFull))
        }.map(\.element)
    }

    /// "Tonight's dinner", else "Saturday's dinner".
    static func dinnerTitle(for date: Date, today: Date, calendar: Calendar = .current) -> String {
        calendar.isDate(date, inSameDayAs: today) ? "Tonight's dinner" : "\(weekday(date, calendar: calendar))'s dinner"
    }

    /// VoiceOver for a strip day: "Today, Wednesday 18, breakfast and dinner planned".
    static func cellLabel(_ cell: Cell, meals: [MealTime], calendar: Calendar = .current) -> String {
        let day = "\(weekday(cell.date, calendar: calendar)) \(calendar.component(.day, from: cell.date))"
        let lead = cell.isToday ? "Today, \(day)" : day
        let names = meals.sorted { $0.sortOrder < $1.sortOrder }.map { $0.rawValue.lowercased() }
        return "\(lead), " + (names.isEmpty ? "nothing planned" : "\(joined(names, with: "and")) planned")
    }

    /// Month: the meal times other than dinner planned on a day (dinner is the cell's photo), one dot each, in time
    /// order; a synced twin counts once.
    static func otherMeals(on date: Date, plans: [MealPlanModel], calendar: Calendar = .current) -> [MealTime] {
        Set(plans.filter { $0.mealTime != .dinner && $0.isOn(date, calendar: calendar) }.map(\.mealTime))
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    /// VoiceOver for a month day, every meal by name: "Today, Wednesday 18 November, breakfast: Porridge and dinner:
    /// Curry". A past day's meals were cooked (Plan shows only those, `MealPlanModel.isShown`).
    static func monthCellLabel(_ date: Date, plans: [MealPlanModel], today: Date, calendar: Calendar = .current) -> String {
        let month = BritishDate.monthName(date, calendar: calendar)
        let day = "\(weekday(date, calendar: calendar)) \(calendar.component(.day, from: date)) \(month)"
        let lead = calendar.isDate(date, inSameDayAs: today) ? "Today, \(day)" : day
        let meals = MealTime.allCases.sorted { $0.sortOrder < $1.sortOrder }.compactMap { mealTime in
            plans.first { $0.isSlot(date, mealTime, calendar: calendar) }
                .map { "\(mealTime.rawValue.lowercased()): \($0.recipeName)" }
        }
        guard !meals.isEmpty else { return "\(lead), nothing planned" }
        let isPast = calendar.startOfDay(for: date) < calendar.startOfDay(for: today)
        return "\(lead), \(joined(meals, with: "and"))\(isPast ? ", cooked" : "")"
    }

    /// A planned meal's actions; a past one is read-only (it only opens). Only a one-off dinner moves: moving swaps
    /// dinners (`WeekDinners.move`), and a weekly one's copy would refill the night it left.
    static func actions(for meal: Meal, isPast: Bool) -> [Action] {
        guard let plan = meal.plan, !isPast else { return [] }
        var actions: [Action] = []
        if meal.recipe != nil { actions.append(.cook) }
        if meal.mealTime == .dinner, !plan.isRecurring { actions.append(.move) }
        actions.append(plan.isRecurring ? .stopRepeating : .repeatWeekly)
        actions += plan.reminderTime == nil ? [.remind] : [.editReminder, .removeReminder]
        actions.append(plan.isRecurring ? .takeOffAndStop : .takeOff)
        return actions
    }

    /// VoiceOver hint naming the long-press actions (`actions(for:isPast:)`). A missing dish is gone only from a library
    /// that has been read.
    static func hint(for meal: Meal, isPast: Bool, reading: LibraryReading) -> String {
        let opens = if meal.recipe != nil {
            "Opens the recipe."
        } else {
            switch reading {
            case .loading: "Your recipes are still loading."
            case .unread: "Your recipes couldn't be loaded."
            case .read: "This recipe is no longer in your library."
            }
        }
        let phrases = actions(for: meal, isPast: isPast).map(phrase)
        guard !phrases.isEmpty else { return opens }
        return "\(opens) Use actions to \(joined(phrases, with: "or"))."
    }

    // MARK: - Private

    private static func phrase(_ action: Action) -> String {
        switch action {
        case .cook: "cook it"
        case .move: "move it"
        case .repeatWeekly: "repeat it weekly"
        case .stopRepeating: "stop it repeating"
        case .remind: "set a reminder"
        case .editReminder: "change its reminder"
        case .removeReminder: "remove its reminder"
        case .takeOff: "take it off the plan"
        case .takeOffAndStop: "take it off and stop it repeating"
        }
    }

    /// Joined by hand, not ListFormatStyle: British English whatever the device region (no Oxford comma).
    private static func joined(_ items: [String], with word: String) -> String {
        items.count > 1 ? items.dropLast().joined(separator: ", ") + " \(word) " + (items.last ?? "") : items.joined()
    }

    /// English whatever the device language (SHIP_BAR F10); `calendar.weekdaySymbols` follow the device's.
    private static func weekday(_ date: Date, calendar: Calendar) -> String {
        BritishDate.weekday(date, calendar: calendar)
    }
}
