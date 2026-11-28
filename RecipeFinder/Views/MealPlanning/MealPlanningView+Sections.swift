import SwiftUI

// Plan's sections — week bar, main action, nights, fold, a day's meals — split from MealPlanningView to keep each
// file under ~300 lines (design pass 2026-11-28).
extension MealPlanningView {
    var plannerContent: some View {
        VStack(spacing: AppTheme.spacing20) {
            PlanWeekBar(weeksFromNow: weeksFromNow, nights: shownNights, onStep: stepWeeks)

            mainAction

            weekDinnersSection

            foldLink

            if weeksFromNow >= 0, !pantryExpirySuggestions.isEmpty {
                ExpiryRecipeSuggestionsSection(
                    suggestions: pantryExpirySuggestions,
                    onPlan: { recipe in
                        pendingSuggestedRecipe = recipe
                        showMealTimeSelector = true
                        HapticManager.shared.light()
                    }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if dayOpen {
                daySection
                    .id(Self.daySectionID)
            }
        }
    }

    /// One filled button (Screen rule 1): the deck while a night ahead is empty, then the shop.
    @ViewBuilder
    var mainAction: some View {
        switch weekAction {
        case .planMyWeek:
            PrimaryButton("Plan my week", systemImage: "rectangle.stack.fill", fillWidth: true, action: openPlanDeck)
                .accessibilityIdentifier("plan.planMyWeek")
        case .getGroceries:
            PrimaryButton("Get groceries", systemImage: "cart.fill", fillWidth: true, action: openGroceries)
                .accessibilityHint("Opens your shopping list in Groceries")
                .accessibilityIdentifier("plan.getGroceries")
        case .none:
            EmptyView()
        }
    }

    /// Past is read-only and folded (Screen rule 5): one line, the cooked history one tap away.
    @ViewBuilder
    var foldLink: some View {
        if let title = PlanWeek.foldTitle(cooked: cookedBefore, weeksFromNow: weeksFromNow) {
            PlanTextLink(title, systemImage: "arrow.right", leading: false, id: "plan.lastWeek") { stepWeeks(-1) }
                .accessibilityHint("Shows the dinners you cooked")
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, AppTheme.spacing4)
        }
    }

    var weekDinnersSection: some View {
        WeekDinnersView(
            nights: weekNights,
            // One per meal time: a synced twin mustn't read "+2" for one breakfast.
            otherMeals: { date in
                Set(shownPlans(for: date).map(\.mealTime)).subtracting([.dinner]).sorted { $0.sortOrder < $1.sortOrder }
            },
            onOpen: { openedDinner = OpenedDinner(recipe: $0, startsCooking: false) },
            onCook: { openedDinner = OpenedDinner(recipe: $0, startsCooking: true) },
            onPlan: planDinner,
            onOpenDay: { date in
                openDay(date)
                dayOpen = true
                dayScrollTarget = date
            },
            onMove: moveDinner,
            onRemove: removeDinner
        )
    }

    @ViewBuilder
    var daySection: some View {
        switch dayContent {
        case .plannedMeals:
            selectedMealsSection
                .transition(.move(edge: .bottom).combined(with: .opacity))
        case .emptyDay:
            selectedDayEmptyState
                .transition(.opacity)
        case .emptyPast:
            emptyStateView
                .transition(.opacity)
        }
    }

    var selectedMealsSection: some View {
        PlannedMealsSection(
            mealTimes: $orderedMealTimes,
            selectedDateString: selectedDateString,
            recipeFor: { getRecipe(for: selectedDate, mealTime: $0) },
            mealPlanFor: { mealPlanningManager.mealPlan(for: selectedDate, mealTime: $0) },
            onSelectMealTime: { mealTime in
                mealPlanSheet = .recipeSelection(mealTime)
                HapticManager.shared.light()
            },
            onRemove: { mealTime in
                if let plan = mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime) { takeOff(plan) }
            },
            onToggleRecurring: { mealTime in
                if let plan = mealPlanningManager.mealPlan(for: selectedDate, mealTime: mealTime) {
                    mealPlanningManager.toggleRecurring(plan)
                }
            },
            onEditReminder: editReminder,
            onRemoveReminder: removeReminder,
            onAddAnother: {
                showMealTimeSelector = true
                HapticManager.shared.light()
            }
        )
    }

    var selectedDayEmptyState: some View {
        SelectedDayEmptyStateView(
            selectedDateString: selectedDateString,
            shortDateString: shortDateString,
            onAddMeal: {
                showMealTimeSelector = true
                HapticManager.shared.light()
            }
        )
    }

    var emptyStateView: some View {
        MealPlanEmptyStateView(
            onPlanMeal: {
                showMealTimeSelector = true
                HapticManager.shared.light()
            }
        )
    }
}
