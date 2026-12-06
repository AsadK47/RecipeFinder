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

    /// Plan my week while a night ahead is empty, else Get groceries (this week only); nothing for history
    /// (`PlanWeek.action`). Weekly dinners count for nights not yet filled with their copies, so the deck never opens
    /// on a full week.
    var weekAction: PlanWeek.Action {
        PlanWeek.action(weeksFromNow: weeksFromNow, nights: shownNights,
                        plans: shownPlansAll + mealPlanningManager.recurringMealPlans, today: Date())
    }

    func openPlanDeck() {
        // Weekly dinners not yet copied into these nights (propagation is lazy) still count, as propagation would.
        let plans = shownPlansAll + MealPlanningManager.weeklyCopies(
            of: shownPlansAll + mealPlanningManager.recurringMealPlans, forWeekStarting: shownNights.first ?? Date())
        let days = PlanDeck.emptyDinnerDays(week: shownNights, plans: plans, today: Date())
        guard !days.isEmpty else { return }
        let expiring = kitchenManager.inventoryItems
            .filter(\.isExpiringSoon)
            .sorted { ($0.daysUntilExpiry ?? .max) < ($1.daysUntilExpiry ?? .max) }
            .map(\.name)
        planDeck = PlanDeck(
            days: days, recipes: recipes, plannedThisWeek: plans, expiringItemNames: expiring,
            recentlyPassed: mealPlanningManager.recentlyPassedDinners(),
            preferences: foodPreferences.preferences,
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

    /// Monday to Sunday as dinner rows; a past night shows its dinner only when it was cooked.
    var weekNights: [WeekDinners.Night] {
        let now = Date()
        return WeekDinners.nights(week: shownNights,
                                  plans: shownPlansAll.filter { $0.isShown(now: now, recipes: recipes) },
                                  recipes: recipes, today: now)
    }

    /// The month's nights by day and the days with other meals, read in one pass over the month (Performance).
    var monthModel: (nights: [Date: WeekDinners.Night], otherMealDays: Set<Date>) {
        let now = Date()
        let calendar = Calendar.current
        let byDay = shownMonth.compactMap { $0 }.map { (date: $0, plans: shownPlans(for: $0)) }
        let nights = WeekDinners.nights(week: byDay.map(\.date), plans: byDay.flatMap(\.plans), recipes: recipes, today: now)
        let otherDays = byDay.filter { $0.plans.contains { $0.mealTime != .dinner } }.map { calendar.startOfDay(for: $0.date) }
        return (Dictionary(nights.map { (calendar.startOfDay(for: $0.date), $0) }, uniquingKeysWith: { first, _ in first }),
                Set(otherDays))
    }

    /// A free night's +: picks that night and opens the recipe picker for its dinner.
    func planDinner(on night: Date) {
        openDay(night)
        mealPlanSheet = .recipeSelection(.dinner)
    }

    /// Move to… or a drop: the dinner takes the new night; a dinner already there swaps back to the old one.
    @discardableResult
    func moveDinner(_ dinner: MealPlanModel, to night: Date) -> Bool {
        // The target's plans too: Move to… reaches past the week on show.
        let plans = shownPlansAll + mealPlanningManager.mealPlans(for: night)
        let changed = WeekDinners.move(dinner, to: night, plans: plans, today: Date())
        guard !changed.isEmpty else { return false }
        withAnimation(.appGentle) {
            for plan in changed { mealPlanningManager.updateMealPlan(plan) }
            updateSelectedMealTimes(for: selectedDate)
        }
        HapticManager.shared.success()
        return true
    }

    /// A dinner dragged onto another day of the week (by its id, the drag's payload).
    func dropDinner(_ id: UUID, on night: Date) -> Bool {
        guard let dinner = shownPlansAll.first(where: { $0.id == id && $0.mealTime == .dinner }) else { return false }
        return moveDinner(dinner, to: night)
    }

    /// ⋯ › Move to…: the new day can be weeks off the one on show, so a toast says where the dinner went.
    func moveFromSheet(_ dinner: MealPlanModel, to night: Date) {
        guard moveDinner(dinner, to: night) else { return }
        let day = PlanDayChoices.title(for: night, today: Date())
        undoNoteDelay.callOff { undoNote = nil }
        removalToast = nil
        additionToast = nil
        weekShoppingFeedback = nil
        moveToast = "\(dinner.recipeName) moved to \(["Tonight", "Tomorrow"].contains(day) ? day.lowercased() : day)"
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
        // One toast at a time: they all sit at the bottom.
        weekShoppingFeedback = nil
        additionToast = nil
        moveToast = nil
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
}
