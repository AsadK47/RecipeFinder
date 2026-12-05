import Foundation

/// "Add to plan" and "Move to…" (vision reset 2026-11-29): the next 14 days with the meal already on each, so a
/// recipe is planned with one tap — no wizard. The meal shows as a visible choice, defaulting to the recipe's own
/// (owner 2026-12-04: "why can you only add dinner?").
enum PlanDayChoices {
    static let dayCount = 14

    struct Day: Identifiable, Equatable {
        let date: Date
        /// The meal in this slot: planned, or a weekly one that will be copied in. Nil when the slot is free.
        let mealName: String?
        /// A weekly meal holds the slot, so a moved dinner can't swap with it (`WeekDinners.move`).
        let isRepeating: Bool
        /// "Tonight" (dinner) or "Today", "Tomorrow", then "Wednesday 2 Dec".
        let title: String
        var id: Date { date }
    }

    static func days(
        today: Date, plans: [MealPlanModel], mealTime: MealTime = .dinner, calendar: Calendar = .current
    ) -> [Day] {
        let start = calendar.startOfDay(for: today)
        return (0..<dayCount).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }.map { date in
            let held = meal(on: date, mealTime: mealTime, plans: plans, calendar: calendar)
            return Day(date: date, mealName: held?.recipeName, isRepeating: held?.isRecurring == true,
                       title: title(for: date, today: today, mealTime: mealTime, calendar: calendar))
        }
    }

    static func title(
        for date: Date, today: Date, mealTime: MealTime = .dinner, calendar: Calendar = .current
    ) -> String {
        if calendar.isDate(date, inSameDayAs: today) { return mealTime == .dinner ? "Tonight" : "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: today),
           calendar.isDate(date, inSameDayAs: tomorrow) { return "Tomorrow" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }

    /// The meal a recipe is planned as by default: a Breakfast-category recipe for breakfast, anything else dinner.
    static func mealTime(for recipe: RecipeModel) -> MealTime {
        recipe.category.localizedCaseInsensitiveContains(MealTime.breakfast.rawValue) ? .breakfast : .dinner
    }

    /// Move to… can take `dinner` to `day` unless it's already there or a weekly dinner holds it (a swap would be
    /// refilled from the series — `WeekDinners.move`).
    static func canMove(_ dinner: MealPlanModel, to day: Day, calendar: Calendar = .current) -> Bool {
        !dinner.isOn(day.date, calendar: calendar) && !day.isRepeating
    }

    /// The day's meal, else the newest weekly one of that meal on that weekday from before it (copied in only once
    /// its week is shown — `MealPlanningManager.weeklyCopies`).
    static func meal(
        on day: Date, mealTime: MealTime = .dinner, plans: [MealPlanModel], calendar: Calendar = .current
    ) -> MealPlanModel? {
        if let planned = plans.first(where: { $0.isSlot(day, mealTime, calendar: calendar) }) { return planned }
        let start = calendar.startOfDay(for: day)
        let weekday = calendar.component(.weekday, from: day)
        return plans
            .filter { $0.isRecurring && $0.mealTime == mealTime && $0.date < start
                && calendar.component(.weekday, from: $0.date) == weekday }
            .max { $0.date < $1.date }
    }
}

/// One tap's plan: the new meal, the one it replaced (a slot holds one meal), and the toast that confirms it — so
/// Undo can leave the day exactly as it was.
struct PlanAddition: Equatable, Identifiable {
    let added: MealPlanModel
    let replaced: MealPlanModel?
    let message: String
    /// False when the same dish is already there: nothing is saved (a new plan would drop its reminder, weekly repeat
    /// and tick) and the toast offers no Undo.
    let changesPlan: Bool
    var id: UUID { added.id }

    static func make(
        recipe: RecipeModel, on day: Date, mealTime: MealTime = .dinner, plans: [MealPlanModel], today: Date,
        calendar: Calendar = .current
    ) -> PlanAddition {
        let date = calendar.startOfDay(for: day)
        let added = MealPlanModel(recipeId: recipe.id, recipeName: recipe.name, date: date, mealTime: mealTime,
                                  servings: recipe.currentServings)
        let replaced = plans.first { $0.isSlot(date, mealTime, calendar: calendar) }
        // What the cook sees there: a weekly meal not yet copied into its week counts too (it won't be copied now).
        let shown = PlanDayChoices.meal(on: date, mealTime: mealTime, plans: plans, calendar: calendar)
        let when = spoken(date, mealTime: mealTime, today: today, calendar: calendar)
        if let replaced, replaced.recipeId == recipe.id {
            return PlanAddition(added: added, replaced: replaced, message: "Already planned for \(when)", changesPlan: false)
        }
        let message = shown.map { "Planned for \(when), instead of \($0.recipeName)" } ?? "Planned for \(when)"
        return PlanAddition(added: added, replaced: replaced, message: message, changesPlan: true)
    }

    /// "tonight", "tomorrow", a weekday within the week, else "Tuesday 8 Dec"; other meals are named, as the sheet
    /// that chose them has closed ("breakfast today").
    private static func spoken(_ date: Date, mealTime: MealTime, today: Date, calendar: Calendar) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: date).day ?? 0
        let when = switch days {
        case 0: mealTime == .dinner ? "tonight" : "today"
        case 1: "tomorrow"
        case 2...6: date.formatted(.dateTime.weekday(.wide))
        default: date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        }
        return mealTime == .dinner ? when : "\(mealTime.rawValue.lowercased()) \(when)"
    }
}

extension MealPlanningManaging {
    func plan(_ addition: PlanAddition) {
        guard addition.changesPlan else { return }
        addMealPlan(addition.added)
    }

    /// Takes the new meal off and puts back the one it replaced.
    func undo(_ addition: PlanAddition) {
        guard addition.changesPlan else { return }
        takeOff(addition.added)
        if let replaced = addition.replaced { restore([replaced]) }
    }
}
