import SwiftUI

// Plan's actions — saving/removing meals, reminders and week navigation — split from
// MealPlanningView (Smell Batch D). Shopping for the plan lives in Groceries (`PlanGroceriesCard`).
extension MealPlanningView {
    /// One Identifiable target for the recipe-picker / quick-snack sheets so content rebuilds from the value
    /// (`.sheet(item:)`) instead of reading a `currentMealTime` set in the same action — which rendered the
    /// sheet with a nil meal time on first present.
    enum MealPlanSheet: Identifiable {
        case recipeSelection(MealTime)
        case quickSnack(MealTime)

        var id: String {
            switch self {
            case .recipeSelection(let mealTime): "recipe-\(mealTime)"
            case .quickSnack(let mealTime): "snack-\(mealTime)"
            }
        }
    }

    /// A dinner photo's recipe pushed onto Plan's stack: its page, or straight into cooking from the hold menu's Cook.
    struct OpenedDinner: Hashable {
        let recipe: RecipeModel
        let startsCooking: Bool
    }

    /// Identifiable payload driving the meal-reminder time-picker sheet.
    struct ReminderContext: Identifiable {
        let id = UUID()
        let mealTime: MealTime
        let recipeName: String
        let initialTime: Date
    }

    // MARK: - Meal plan actions

    func saveMealPlan(recipe: RecipeModel, for date: Date, mealTime: MealTime) {
        let mealPlan = MealPlanModel(
            recipeId: recipe.id,
            recipeName: recipe.name,
            date: date,
            mealTime: mealTime,
            servings: recipe.currentServings
        )
        mealPlanningManager.addMealPlan(mealPlan)
        selectedMealTimes.insert(mealTime)
        HapticManager.shared.success()
    }

    func getRecipe(for date: Date, mealTime: MealTime) -> RecipeModel? {
        guard let mealPlan = mealPlanningManager.mealPlan(for: date, mealTime: mealTime) else {
            return nil
        }
        return mealPlan.recipe(in: recipes)
    }

    /// When the selected day's meal in this slot is eaten (its reminder time, else the slot's usual time).
    func minuteOfDay(_ mealTime: MealTime) -> Int {
        mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime)?.minuteOfDay() ?? mealTime.defaultMinuteOfDay
    }

    /// Selects `date`. A dragged order belongs to the day it was made on, so each day opens in time order.
    func openDay(_ date: Date) {
        selectedDate = date
        updateSelectedMealTimes(for: date)
        reorderDayByTime()
    }

    /// Puts the selected day's meals in the order they're eaten (on opening a day, or when a reminder time moves).
    func reorderDayByTime() {
        orderedMealTimes = MealPlanningManager.sortedOrderedMealTimes(
            existing: [], selected: selectedMealTimes, minuteOfDay: minuteOfDay)
    }

    func updateSelectedMealTimes(for date: Date) {
        let mealsForDate = shownPlans(for: date)
        selectedMealTimes = Set(mealsForDate.map { $0.mealTime })
    }

    // MARK: - Clear past plans

    var clearPastTitle: String {
        let count = mealPlanningManager.pastPlanCount(keepingCookedIn: recipes)
        return count == 1 ? "Clear 1 past plan?" : "Clear \(count) past plans?"
    }

    func askToClearPastPlans() {
        guard mealPlanningManager.pastPlanCount(keepingCookedIn: recipes) > 0 else {
            weekShoppingFeedback = "No past plans to clear"
            return
        }
        showClearPastConfirm = true
    }

    func clearPastPlans() {
        withAnimation(.appGentle) {
            mealPlanningManager.clearPastMealPlans(keepingCookedIn: recipes)
            updateSelectedMealTimes(for: selectedDate)
        }
        HapticManager.shared.success()
    }

    // MARK: - Reminders

    func editReminder(for mealTime: MealTime) {
        guard let plan = mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime) else { return }
        reminderContext = ReminderContext(
            mealTime: mealTime,
            recipeName: getRecipe(for: selectedDate, mealTime: mealTime)?.name ?? plan.recipeName,
            initialTime: plan.reminderTime ?? mealTime.defaultReminderTime
        )
        HapticManager.shared.light()
    }

    func saveReminder(_ time: Date, for mealTime: MealTime) {
        guard var plan = mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime) else { return }
        plan.reminderTime = time
        // Reminders are useless without permission; prompt on first opt-in (no-op if already granted).
        NotificationManager.shared.requestPermission { _ in }
        mealPlanningManager.updateMealPlan(plan)
        reorderDayByTime()
        HapticManager.shared.success()
    }

    func removeReminder(for mealTime: MealTime) {
        guard var plan = mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime) else { return }
        plan.reminderTime = nil
        mealPlanningManager.updateMealPlan(plan)
        reorderDayByTime()
        HapticManager.shared.light()
    }

    // MARK: - Plan my week / Get groceries

    /// Every plan on the shown nights (all meal times).
    var shownPlansAll: [MealPlanModel] {
        shownNights.flatMap { mealPlanningManager.mealPlans(for: $0) }
    }

    /// Plan my week while a night ahead is empty, else Get groceries (tonight's seven only); nothing for history
    /// (`PlanWeek.action`). Weekly dinners count for nights not yet filled with their copies, so the deck never opens
    /// on a full week.
    var weekAction: PlanWeek.Action {
        PlanWeek.action(weeksFromNow: weeksFromNow, nights: shownNights,
                        plans: shownPlansAll + mealPlanningManager.recurringMealPlans, today: Date())
    }

    /// Dinners cooked in the seven nights before the shown ones, for "Last week: N cooked →".
    var cookedBefore: Int {
        let earlier = PlanWeek.nights(weeksFromNow: weeksFromNow - 1, today: Date())
        return PlanWeek.cookedBefore(weeksFromNow: weeksFromNow,
                                     plans: earlier.flatMap { mealPlanningManager.mealPlans(for: $0) },
                                     recipes: recipes, today: Date())
    }

    func openPlanDeck() {
        let plans = shownPlansAll
        let days = PlanDeck.emptyDinnerDays(week: shownNights, plans: plans + mealPlanningManager.recurringMealPlans,
                                            today: Date())
        guard !days.isEmpty else { return }
        let expiring = kitchenManager.inventoryItems
            .filter(\.isExpiringSoon)
            .sorted { ($0.daysUntilExpiry ?? .max) < ($1.daysUntilExpiry ?? .max) }
            .map(\.name)
        planDeck = PlanDeck(
            days: days, recipes: recipes, plannedThisWeek: plans, expiringItemNames: expiring,
            recentlyPassed: mealPlanningManager.recentlyPassedDinners(),
            seed: UInt64.random(in: .min ... .max)
        )
        HapticManager.shared.light()
    }

    /// Every night is planned: Groceries' "From your plan" card turns the plan into the list (it owns plan → list).
    func openGroceries() {
        NotificationCenter.default.post(name: .openGroceries, object: nil, userInfo: GroceriesMode.openRequest(for: .toBuy))
    }

    /// Saved as each card is planned, so closing part-way keeps what was picked.
    func savePick(_ pick: PlanDeck.Pick) {
        mealPlanningManager.addMealPlan(MealPlanModel(
            recipeId: pick.recipe.id, recipeName: pick.recipe.name, date: pick.day,
            mealTime: .dinner, servings: pick.recipe.currentServings
        ))
    }

    /// Saved as each card is passed on, like picks, so a closed or killed app keeps it.
    func rememberPass(_ recipe: RecipeModel) {
        mealPlanningManager.rememberPassedDinner(recipe.id)
    }

    func closePlanDeck() {
        planDeck = nil
        updateSelectedMealTimes(for: selectedDate)
    }

    // MARK: - Week of dinners

    /// A day's plans as Plan shows them: past days only what was cooked (`MealPlanModel.isShown`).
    func shownPlans(for date: Date) -> [MealPlanModel] {
        let now = Date()
        return mealPlanningManager.mealPlans(for: date).filter { $0.isShown(now: now, recipes: recipes) }
    }

    /// The shown nights as dinner photos; a past night only when its dinner was cooked (`PlanWeek.shown`).
    var weekNights: [WeekDinners.Night] {
        let now = Date()
        return PlanWeek.shown(WeekDinners.nights(week: shownNights,
                                                 plans: shownPlansAll.filter { $0.isShown(now: now, recipes: recipes) },
                                                 recipes: recipes, today: now))
    }

    /// An empty night's photo: picks that night and opens the recipe picker for its dinner.
    func planDinner(on night: Date) {
        openDay(night)
        mealPlanSheet = .recipeSelection(.dinner)
    }

    /// Hold → move: the dinner takes the new night; a dinner already there swaps back to the old one.
    func moveDinner(_ dinner: MealPlanModel, to night: Date) {
        let changed = WeekDinners.move(dinner, to: night, plans: shownPlansAll, today: Date())
        guard !changed.isEmpty else { return }
        withAnimation(.appGentle) {
            for plan in changed { mealPlanningManager.updateMealPlan(plan) }
            updateSelectedMealTimes(for: selectedDate)
        }
    }

    func removeDinner(_ dinner: MealPlanModel) {
        takeOff(dinner)
    }

    /// Takes a meal off at once — a weekly one stops repeating — with Undo on the toast instead of a confirm pop-up.
    func takeOff(_ plan: MealPlanModel) {
        var tookOff: (removed: MealPlanModel, before: [MealPlanModel])?
        withAnimation(.appGentle) {
            tookOff = mealPlanningManager.takeOff(plan)
            updateSelectedMealTimes(for: selectedDate)
        }
        // Nothing came off (already gone, e.g. synced away): no toast, since its Undo would do nothing.
        guard let result = MealPlanTakeOff.toast(taking: tookOff?.removed ?? plan, changed: tookOff?.before ?? [],
                                                 earlier: removalToast == nil ? nil : pendingTakeOff) else { return }
        undoNoteDelay.callOff { undoNote = nil }
        pendingTakeOff = result
        weekShoppingFeedback = nil // one toast at a time: both sit at the bottom
        removalToast = result.message
    }

    func undoTakeOff() {
        guard let before = pendingTakeOff?.undo else { return }
        pendingTakeOff = nil
        var skipped: [MealPlanModel] = []
        withAnimation(.appGentle) {
            skipped = mealPlanningManager.restore(before)
            updateSelectedMealTimes(for: selectedDate)
            reorderDayByTime()
        }
        guard let note = MealPlanModel.notPutBackMessage(skipped) else { return HapticManager.shared.light() }
        HapticManager.shared.warning()
        // The Undo toast clears as Undo returns; showing this in the same spot at once would overlap it.
        undoNoteDelay.show(note, after: .milliseconds(450)) { undoNote = $0 }
    }

    // MARK: - Week navigation

    /// "Next week ›", "This week" and "Last week: N cooked →": move the seven nights by `weeks`.
    func stepWeeks(_ weeks: Int) {
        showNights(weeksFromNow: weeksFromNow + weeks)
    }

    /// Shows the seven nights holding `date` (a Sunday nudge's Monday, or the new today after midnight); a date
    /// already gone opens tonight's (`PlanWeek.opening`).
    func showWeek(of date: Date) {
        let past = Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: Date())
        showNights(weeksFromNow: PlanWeek.opening(showing: date, today: Date()), selecting: past ? nil : date)
    }

    /// A day's meals belong to the nights they were opened from, so moving closes them; the selected day becomes the
    /// first night on show from tonight on, which the header's Add meal and the pantry suggestions plan for.
    private func showNights(weeksFromNow offset: Int, selecting date: Date? = nil) {
        weeksFromNow = min(offset, PlanWeekBar.furthestAhead)
        dayOpen = false
        propagateShownWeeks()
        let today = Calendar.current.startOfDay(for: Date())
        openDay(date ?? shownNights.first(where: { $0 >= today }) ?? today)
    }

    /// Fills weekly dinners into every calendar week the shown nights touch (a rolling week spans two).
    func propagateShownWeeks() {
        let starts = Set(shownNights.compactMap { mealCalendar.weekRange(containing: $0)?.start })
        for start in starts.sorted() { mealPlanningManager.propagateRecurring(toWeekStarting: start) }
    }
}
