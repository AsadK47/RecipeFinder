import SwiftUI

// Plan's sections — calendar bar, main action, week or month, a day's meals — split from MealPlanningView to keep
// each file under ~300 lines (design pass 2026-11-28; calendar, vision reset 2026-11-29).
extension MealPlanningView {
    var plannerContent: some View {
        VStack(spacing: AppTheme.spacing16) {
            PlanWeekBar(
                mode: $mode, title: calendarTitle, isCurrent: isCurrentPeriod,
                canGoBack: periodOffset > -furthest, canGoForward: periodOffset < furthest,
                onStep: step, onToday: jumpToToday, onClearPastPlans: askToClearPastPlans
            )

            switch mode {
            case .week:
                mainAction
                weekDaySection
                // Use-it-up ideas: this week only, before the food goes off.
                if weeksFromNow == 0, !pantryExpirySuggestions.isEmpty {
                    ExpiryRecipeSuggestionsSection(
                        suggestions: pantryExpirySuggestions,
                        onPlan: { recipe in
                            addSource = recipe
                            HapticManager.shared.light()
                        }
                    )
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            case .month:
                let month = monthModel
                PlanMonthView(
                    days: shownMonth, nights: month.nights, otherMealDays: month.otherMealDays,
                    selectedDate: selectedDate,
                    onSelect: { date in
                        openDay(date)
                        dayOpen = true
                        dayScrollTarget = date
                    }
                )
            }

            // Week draws its picked day itself (`weekDaySection`); Month opens a tapped day's meals here.
            if mode == .month, dayOpen {
                daySection
                    .id(Self.daySectionID)
            }
        }
    }

    /// One filled button (Screen rule 1) for the week: the deck while a night ahead is empty, then the shop. The
    /// per-day + are plain, so this stays the one primary.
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

    /// The week as a day strip over the picked day's meals (owner 2026-12-07, option A): every meal shows on its day
    /// with no tap. Past days show only what was cooked (`shownPlans`).
    var weekDaySection: some View {
        let now = Date()
        let isPast = Calendar.current.startOfDay(for: selectedDate) < Calendar.current.startOfDay(for: now)
        return VStack(spacing: AppTheme.spacing12) {
            PlanDayStrip(
                cells: PlanDay.cells(week: shownNights,
                                     plans: shownPlansAll.filter { $0.isShown(now: now, recipes: recipes) }, today: now),
                mealTimes: { Set(shownPlans(for: $0).map(\.mealTime)).sorted { $0.sortOrder < $1.sortOrder } },
                selectedDate: selectedDate,
                onSelect: { openDay($0) },
                onSwipe: step,
                onDrop: dropDinner
            )
            PlanDayView(
                dinnerTitle: PlanDay.dinnerTitle(for: selectedDate, today: now),
                isPast: isPast,
                meals: PlanDay.meals(on: selectedDate, plans: shownPlans(for: selectedDate), recipes: recipes,
                                     isPast: isPast),
                onOpen: { openedDinner = OpenedDinner(recipe: $0, startsCooking: false) },
                onCook: { openedDinner = OpenedDinner(recipe: $0, startsCooking: true) },
                onAdd: { mealTime in mealPlanSheet = .recipeSelection(mealTime) },
                onMoveTo: { moveSource = $0 },
                onToggleRecurring: { mealPlanningManager.toggleRecurring($0) },
                onEditReminder: editReminder,
                onRemoveReminder: removeReminder,
                onTakeOff: takeOff
            )
        }
    }

    /// A tapped day's meals. Only days from today on can be tapped (week and month), so a day here is always one you
    /// can plan; the old past-day empty state ("Tap on a date…") went with the week strip.
    @ViewBuilder
    var daySection: some View {
        if selectedMealTimes.isEmpty {
            selectedDayEmptyState
                .transition(.opacity)
        } else {
            selectedMealsSection
                .transition(.move(edge: .bottom).combined(with: .opacity))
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
                // The picker's bar chooses the meal, starting on the first one still free that day (never a step).
                let free = MealTime.allCases.first { !selectedMealTimes.contains($0) } ?? .snack
                mealPlanSheet = .recipeSelection(free)
                HapticManager.shared.light()
            }
        )
    }

    var selectedDayEmptyState: some View {
        SelectedDayEmptyStateView(
            selectedDateString: selectedDateString,
            shortDateString: shortDateString,
            onAddMeal: {
                // Dinner unless the cook picks another meal in the picker's bar (meal type is never a forced step).
                mealPlanSheet = .recipeSelection(.dinner)
                HapticManager.shared.light()
            }
        )
    }
}
