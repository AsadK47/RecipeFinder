import SwiftUI

// Plan's calendar actions — Add to plan's Undo, Week/Month navigation and weekly-dinner copies — split from
// MealPlanningView+Actions to keep each file under ~300 lines (vision reset 2026-11-29).
extension MealPlanningView {
    /// A use-it-up idea planned from the 14-day sheet, confirmed with Undo like a recipe page's Add to plan.
    func addToPlan(_ recipe: RecipeModel, on day: Date, mealTime: MealTime) {
        // Weekly meals too, so the toast names one not yet copied into its week.
        let plans = mealPlanningManager.mealPlans(for: day) + mealPlanningManager.recurringMealPlans
        let addition = PlanAddition.make(recipe: recipe, on: day, mealTime: mealTime, plans: plans, today: Date())
        withAnimation(.appGentle) {
            mealPlanningManager.plan(addition)
            updateSelectedMealTimes(for: selectedDate)
        }
        pendingAddition = addition
        undoNoteDelay.callOff { undoNote = nil }
        weekShoppingFeedback = nil
        removalToast = nil
        moveToast = nil
        additionToast = addition.message
    }

    /// Undo on the Add toast, unless nothing changed (the same dish again).
    var additionUndo: (title: String, perform: () -> Void)? {
        guard pendingAddition?.changesPlan != false else { return nil }
        return (title: "Undo", perform: undoAddition)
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
        case .week: PlanWeek.title(nights: shownNights)
        case .month: PlanWeek.monthTitle(monthsFromNow: monthsFromNow, today: Date())
        }
    }

    /// The header as VoiceOver reads it: the week's name before its dates ("This week, 30 Nov – 6 Dec").
    var calendarSpokenTitle: String {
        switch mode {
        case .week: PlanWeek.spokenTitle(weeksFromNow: weeksFromNow, nights: shownNights)
        case .month: calendarTitle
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

    /// Week ⇄ Month keeps the picked day: the other view opens on the week or month holding it, with it picked.
    func switchMode(to newMode: PlanWeek.Mode) {
        let today = Date()
        let picked = Calendar.current.startOfDay(for: selectedDate) >= Calendar.current.startOfDay(for: today)
            ? selectedDate : nil
        switch newMode {
        case .week: showNights(weeksFromNow: PlanWeek.offset(showing: selectedDate, today: today), selecting: picked)
        case .month:
            showMonth(monthsFromNow: PlanWeek.monthsFromNow(showing: selectedDate, today: today), selecting: picked)
        }
    }

    /// After midnight with a day the cook picked: if that day is now gone, open today's place in the shown period
    /// instead, so Add meal can't plan into the past.
    func refreshAfterMidnight() {
        propagateShownWeeks()
        // A day picked in next week is this week's after Sunday midnight: keep it in the strip.
        if mode == .week, !shownNights.contains(where: { Calendar.current.isDate($0, inSameDayAs: selectedDate) }) {
            showWeek(of: selectedDate)
            return
        }
        guard Calendar.current.startOfDay(for: selectedDate) < Calendar.current.startOfDay(for: Date()) else { return }
        switch mode {
        case .week: showNights(weeksFromNow: weeksFromNow)
        case .month: showMonth(monthsFromNow: monthsFromNow)
        }
    }

    /// Shows the week holding `date` (a Sunday nudge's Monday, or the new today after midnight); a week already gone
    /// opens this one (`PlanWeek.opening`).
    func showWeek(of date: Date) {
        let past = Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date())
        if mode != .week { mode = .week }
        showNights(weeksFromNow: PlanWeek.opening(showing: date, today: Date()), selecting: past ? nil : date)
    }

    /// The strip's picked day is always one on show: the first from today on, or Monday of a week gone (read-only).
    private func showNights(weeksFromNow offset: Int, selecting date: Date? = nil) {
        weeksFromNow = min(max(offset, -PlanWeek.furthestWeeks), PlanWeek.furthestWeeks)
        dayOpen = false
        propagateShownWeeks()
        openDay(date ?? PlanWeek.openingDay(nights: shownNights, today: Date()))
    }

    /// Month shows the picked day's meals under the grid: today in this month, the 1st in a month ahead; a month gone
    /// is read-only, so nothing opens.
    func showMonth(monthsFromNow offset: Int, selecting date: Date? = nil) {
        monthsFromNow = min(max(offset, -PlanWeek.furthestMonths), PlanWeek.furthestMonths)
        propagateShownWeeks()
        let today = Calendar.current.startOfDay(for: Date())
        let firstAhead = date ?? shownMonth.compactMap { $0 }.first { $0 >= today }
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
