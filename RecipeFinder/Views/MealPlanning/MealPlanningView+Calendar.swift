import SwiftUI

// Plan's calendar actions — Add to plan's Undo, Week/Month navigation and weekly-dinner copies — split from
// MealPlanningView+Actions to keep each file under ~300 lines (vision reset 2026-11-29).
extension MealPlanningView {
    /// A use-it-up idea planned from the 14-day sheet, confirmed with Undo like a recipe page's Add to plan.
    func addToPlan(_ recipe: RecipeModel, on day: Date) {
        let addition = PlanAddition.make(recipe: recipe, on: day, plans: mealPlanningManager.mealPlans(for: day),
                                         today: Date())
        withAnimation(.appGentle) {
            mealPlanningManager.plan(addition)
            updateSelectedMealTimes(for: selectedDate)
        }
        pendingAddition = addition
        weekShoppingFeedback = nil
        removalToast = nil
        moveToast = nil
        additionToast = addition.message
    }

    func undoAddition() {
        guard let addition = pendingAddition else { return }
        pendingAddition = nil
        withAnimation(.appGentle) {
            mealPlanningManager.undo(addition)
            updateSelectedMealTimes(for: selectedDate)
        }
        HapticManager.shared.light()
    }

    // MARK: - Calendar navigation

    var furthest: Int { mode == .week ? PlanWeek.furthestWeeks : PlanWeek.furthestMonths }
    var periodOffset: Int { mode == .week ? weeksFromNow : monthsFromNow }
    var isCurrentPeriod: Bool { periodOffset == 0 }

    var calendarTitle: String {
        switch mode {
        case .week: PlanWeek.title(weeksFromNow: weeksFromNow, nights: shownNights)
        case .month: PlanWeek.monthTitle(monthsFromNow: monthsFromNow, today: Date())
        }
    }

    /// ‹ ›: a week or a month either way.
    func step(_ amount: Int) {
        switch mode {
        case .week: showNights(weeksFromNow: weeksFromNow + amount)
        case .month: showMonth(monthsFromNow: monthsFromNow + amount)
        }
    }

    /// "Today": back to this week or month, today picked.
    func jumpToToday() {
        switch mode {
        case .week: showNights(weeksFromNow: 0)
        case .month: showMonth(monthsFromNow: 0)
        }
    }

    /// Week ⇄ Month keeps the picked day: the other view opens on the week or month holding it.
    func switchMode(to newMode: PlanWeek.Mode) {
        let today = Date()
        switch newMode {
        case .week: showNights(weeksFromNow: PlanWeek.offset(showing: selectedDate, today: today))
        case .month: showMonth(monthsFromNow: PlanWeek.monthsFromNow(showing: selectedDate, today: today))
        }
    }

    /// Shows the week holding `date` (a Sunday nudge's Monday, or the new today after midnight); a week already gone
    /// opens this one (`PlanWeek.opening`).
    func showWeek(of date: Date) {
        let past = Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date())
        if mode != .week { mode = .week }
        showNights(weeksFromNow: PlanWeek.opening(showing: date, today: Date()), selecting: past ? nil : date)
    }

    /// A day's meals belong to the week they were opened from, so moving closes them; the selected day becomes the
    /// first night on show from today on (today for a week gone), which the header's Add meal plans for.
    private func showNights(weeksFromNow offset: Int, selecting date: Date? = nil) {
        weeksFromNow = min(max(offset, -PlanWeek.furthestWeeks), PlanWeek.furthestWeeks)
        dayOpen = false
        propagateShownWeeks()
        let today = Calendar.current.startOfDay(for: Date())
        openDay(date ?? shownNights.first(where: { $0 >= today }) ?? today)
    }

    /// Month shows the picked day's meals under the grid: today in this month, the 1st in a month ahead; a month gone
    /// is read-only, so nothing opens.
    func showMonth(monthsFromNow offset: Int) {
        monthsFromNow = min(max(offset, -PlanWeek.furthestMonths), PlanWeek.furthestMonths)
        propagateShownWeeks()
        let today = Calendar.current.startOfDay(for: Date())
        let firstAhead = shownMonth.compactMap { $0 }.first { $0 >= today }
        openDay(firstAhead ?? today)
        dayOpen = firstAhead != nil
    }

    /// Fills weekly dinners into every calendar week on show (a month touches five or six).
    func propagateShownWeeks() {
        let days = mode == .week ? shownNights : shownMonth.compactMap { $0 }
        for start in mealCalendar.weekStarts(touching: days) {
            mealPlanningManager.propagateRecurring(toWeekStarting: start)
        }
    }
}
