import SwiftUI

struct MealPlanningView: View {
    @Environment(\.recipeStore) var recipeStore
    var recipes: [RecipeModel] { recipeStore.recipes }
    @Environment(\.mealPlanning) var mealPlanningManager
    @Environment(\.kitchen) var kitchenManager
    @Environment(\.foodPreferences) var foodPreferences
    @State var selectedDate: Date = Date()
    /// Week or Month (vision reset 2026-11-29).
    @State var mode: PlanWeek.Mode = .week
    /// Which Monday–Sunday shows: 0 is this week (`PlanWeek`).
    @State var weeksFromNow = 0
    /// Which month shows in Month: 0 is this month.
    @State var monthsFromNow = 0
    /// The tapped day's meals show under the calendar; closed until a day is tapped.
    @State var dayOpen = false
    /// Set by a tapped day row, so the scroll view brings that day's meals into view once they're drawn.
    @State var dayScrollTarget: Date?
    /// Today as of the last look, so coming back after midnight moves a planner left on "today" to the new day.
    @State private var lastToday: Date = Date()
    @Environment(\.scenePhase) private var scenePhase
    @State var selectedMealTimes: Set<MealTime> = []
    @State var mealPlanSheet: MealPlanSheet?
    /// The picker's empty library asked for the add-recipe flow (F11): opened once the picker has fully closed, since
    /// a sheet presented mid-dismissal of another is silently dropped.
    @State private var addRecipeAfterPicker = false
    @State var weekShoppingFeedback: String?
    /// Display order for the selected day's meal cards: by time of day, or as dragged (kept until the day changes).
    @State var orderedMealTimes: [MealTime] = []
    /// Plan's "Use soon" line for today and the next `UseSoon.windowDays` days, keyed by start of day (worked out
    /// off the main thread; the picked day's dinner is checked again when drawn, so a tap hides it at once).
    @State var useSoonLines: [Date: UseSoonPair] = [:]
    /// A recipe being planned through the 14-day sheet, as a recipe's Add to plan.
    @State var addSource: RecipeModel?
    /// ⋯ › Move to…: the dinner whose new day is being picked.
    @State var moveSource: MealPlanModel?
    /// The last Add to plan here, for its toast's Undo.
    @State var pendingAddition: PlanAddition?
    @State var additionToast: String?
    /// Where a dinner went with Move to… (often off the week on show).
    @State var moveToast: String?
    /// The take-offs in a row while the toast is up: one Undo for them all (owner 2026-11-22: no confirm pop-ups).
    @State var pendingTakeOff: MealPlanTakeOff?
    @State var removalToast: String?
    /// After Undo: names meals that stayed off because another meal holds their slot now.
    @State var undoNote: String?
    /// Waits before showing `undoNote`; a new take-off calls it off so the note can't cover its toast.
    @State var undoNoteDelay = DelayedToast()
    /// Non-nil while the meal-reminder time picker is presented.
    @State var reminderContext: ReminderContext?
    /// Non-nil while "Plan my week" is dealing cards.
    @State var planDeck: PlanDeck?
    /// Set by a dinner photo: tap pushes its recipe page, the hold menu's Cook pushes it straight into cooking.
    @State var openedDinner: OpenedDinner?

    let mealCalendar = MealPlanCalendar()
    /// Set by a tapped Sunday nudge: show the nights holding that day, then clear it.
    var weekRequest: Binding<Date?> = .constant(nil)

    static let daySectionID = "plan.daySection"

    var body: some View {
        // A stack of its own so a dinner photo can push its recipe (or, from Cook, cooking — like Today's "Cook this").
        NavigationStack {
            planner
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(item: $openedDinner) { dinner in
                    RecipeDetailView(recipe: dinner.recipe, startsCooking: dinner.startsCooking)
                }
        }
    }

    private var planner: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 0) {
                MealPlannerHeader()

                ScrollViewReader { proxy in
                    ScrollView {
                        plannerContent
                            .padding(.top, AppTheme.spacing16)
                            .padding(.horizontal, AppTheme.spacing20)
                            .padding(.bottom, AppTheme.spacing100)
                    }
                    .onChange(of: dayScrollTarget) { _, target in
                        guard target != nil else { return }
                        withAnimation(.appGentle) { proxy.scrollTo(Self.daySectionID, anchor: .top) }
                        dayScrollTarget = nil
                    }
                }
            }
            // The deck is drawn over the planner, not presented, so keep VoiceOver from reaching what's under it; the
            // planner fades out under it so only the card and its controls show (owner 2026-11-20: "background noise").
            .accessibilityHidden(planDeck != nil)
            .opacity(planDeck == nil ? 1 : 0)

            if let shown = planDeck {
                // Not `Binding($planDeck)`: that binding force-reads the optional, and the deck's removal animation
                // reads it again after Close set it to nil (crashed). Writes after Close are dropped too, so a card
                // change still in flight can't reopen the deck.
                PlanDeckView(
                    deck: Binding(get: { planDeck ?? shown }, set: { if planDeck != nil { planDeck = $0 } }),
                    onPlan: savePick, onPass: rememberPass, onClose: closePlanDeck
                )
                    .transition(.move(edge: .bottom))
                    .zIndex(1)
            }
        }
        .toolbar(planDeck == nil ? .visible : .hidden, for: .tabBar)
        .animation(.appGentle, value: planDeck == nil)
        .appNavigationChrome()
        .animation(.appGentle, value: selectedMealTimes)
        .animation(.appGentle, value: useSoonLines.count)
        .animation(.appGentle, value: weeksFromNow)
        .animation(.appGentle, value: monthsFromNow)
        .animation(.appGentle, value: mode)
        .toast($weekShoppingFeedback)
        .toast($removalToast, icon: "trash", action: (title: "Undo", perform: undoTakeOff))
        .toast($undoNote, icon: "calendar.badge.exclamationmark")
        // The same dish again changes nothing, so its toast has no Undo.
        .toast($additionToast, icon: "calendar.badge.checkmark", action: additionUndo)
        .toast($moveToast, icon: "calendar")
        // A note still waiting when the cook leaves Plan would show out of context on the way back.
        .onDisappear { undoNoteDelay.callOff { undoNote = nil } }
        .onAppear {
            mealPlanningManager.tidyPastPlans(knowing: recipes)
            rollOverToToday()
            propagateShownWeeks()
            updateSelectedMealTimes(for: selectedDate)
            orderedMealTimes = MealPlanningManager.sortedOrderedMealTimes(
                existing: [], selected: selectedMealTimes, minuteOfDay: minuteOfDay)
            updateUseSoonLines()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                rollOverToToday()
                updateUseSoonLines()
            }
        }
        // Left open in the foreground across midnight: today moves on as it does on return (Inbox 🟡 2026-12-15).
        // The planner stays mounted under the Plan deck, so this covers a deck open at midnight too. Keep
        // `updateUseSoonLines()`: its new day keys redraw the `Date()`-derived highlight when the cook's day stays.
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in () }) {
                rollOverToToday()
                updateUseSoonLines()
            }
        }
        .onChange(of: mode) { _, newMode in switchMode(to: newMode) }
        .onChange(of: weekRequest.wrappedValue, initial: true) { _, date in
            guard let date else { return }
            showWeek(of: date)
            weekRequest.wrappedValue = nil
        }
        .onChange(of: selectedMealTimes) { _, newMealTimes in
            orderedMealTimes = MealPlanningManager.sortedOrderedMealTimes(
                existing: orderedMealTimes, selected: newMealTimes, minuteOfDay: minuteOfDay)
        }
        .onChange(of: kitchenManager.inventoryItems) { _, _ in
            updateUseSoonLines()
        }
        .onChange(of: kitchenManager.items.map(\.name)) { _, _ in
            updateUseSoonLines()
        }
        // A dish planned (or a dinner taken) changes which night's line shows what (no pie two nights running).
        .onChange(of: upcomingPlans) { _, _ in
            updateUseSoonLines()
        }
        .onChange(of: recipes.count) { _, _ in
            updateUseSoonLines()
        }
        .onChange(of: foodPreferences.preferences) { _, _ in
            updateUseSoonLines()
        }
        .sheet(item: $mealPlanSheet, onDismiss: {
            guard addRecipeAfterPicker else { return }
            addRecipeAfterPicker = false
            // ContentView owns the add sheet, so a badge the import earns waits for it (`BadgeReveal.isHeld`).
            NotificationCenter.default.post(name: .openAddRecipe, object: nil)
        }) { sheet in
            switch sheet {
            case .recipeSelection(let mealTime):
                RecipeSelectionSheet(mealTime: mealTime, day: selectedDate, onSelect: { recipe, chosen in
                    saveMealPlan(recipe: recipe, for: selectedDate, mealTime: chosen)
                    mealPlanSheet = nil
                }, onQuickSnack: { mealPlanSheet = .quickSnack(.snack) },
                   onAddRecipe: {
                    addRecipeAfterPicker = true
                    mealPlanSheet = nil
                })
            case .quickSnack(let mealTime):
                QuickSnackSheet { snackRecipe in
                    saveMealPlan(recipe: snackRecipe, for: selectedDate, mealTime: mealTime)
                    mealPlanSheet = nil
                }
            }
        }
        .sheet(item: $addSource) { recipe in
            PlanDaySheet(purpose: .add(recipe)) { day, meal in addToPlan(recipe, on: day, mealTime: meal) }
        }
        .sheet(item: $moveSource) { dinner in
            PlanDaySheet(purpose: .move(dinner)) { day, _ in moveFromSheet(dinner, to: day) }
        }
        .sheet(item: $reminderContext) { context in
            MealReminderSheet(
                mealTime: context.mealTime,
                recipeName: context.recipeName,
                initialTime: context.initialTime,
                onSave: { time in
                    saveReminder(time, for: context.mealTime)
                    reminderContext = nil
                },
                onCancel: { reminderContext = nil }
            )
        }
    }

    private func rollOverToToday() {
        let now = Date()
        switch mealCalendar.rollover(selected: selectedDate, lastToday: lastToday, now: now) {
        case .moveTo(let today):
            if mode == .month { showMonth(monthsFromNow: 0) } else { showWeek(of: today) }
        // The new last night can sit in a calendar week whose weekly dinners haven't been copied in yet
        // (challenger 2026-11-28), so its tile would say "Plan dinner" on a taken night.
        case .refreshWeeks: refreshAfterMidnight()
        case .stay: break
        }
        lastToday = now
    }

    // MARK: - Use soon

    private func updateUseSoonLines() {
        // Suggests from what the cook browses: built-ins without a picture stay out (`PicturelessRecipes`).
        let currentRecipes = recipeStore.browsableRecipes
        let currentInventory = kitchenManager.inventoryItems
        let kitchenNames = kitchenManager.items.map(\.name)
        let currentPreferences = foodPreferences.preferences
        let currentPlans = upcomingPlans
        let now = Date()
        Task {
            let lines = await Task.detached(priority: .userInitiated) {
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: now)
                var lines: [Date: UseSoonPair] = [:]
                for offset in 0...UseSoon.windowDays {
                    guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                    lines[day] = UseSoon.planLine(
                        day: day, plans: currentPlans, items: currentInventory, recipes: currentRecipes,
                        preferences: currentPreferences, kitchenItemNames: kitchenNames, now: now, calendar: calendar)
                }
                return lines
            }.value
            useSoonLines = lines
        }
    }

    /// Plans from today through the Use soon window plus a week, and weekly dinners: what `UseSoon.planLine` needs
    /// to skip a taken night or a dish already on the plan.
    var upcomingPlans: [MealPlanModel] {
        let today = Calendar.current.startOfDay(for: Date())
        let days = (0...(UseSoon.windowDays + 7)).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
        return days.flatMap { mealPlanningManager.mealPlans(for: $0) } + mealPlanningManager.recurringMealPlans
    }

    // MARK: - Derived values

    // British field order on every device (SHIP_BAR F10), in the device's calendar like the Plan grid.
    var selectedDateString: String { BritishDate.full(selectedDate) }
    var shortDateString: String { BritishDate.day(selectedDate) }

    /// Monday to Sunday of the week on show (`PlanWeek`).
    var shownNights: [Date] {
        PlanWeek.nights(weeksFromNow: weeksFromNow, today: Date())
    }

    /// The month on show as a Monday-first grid.
    var shownMonth: [Date?] {
        PlanWeek.monthDays(monthsFromNow: monthsFromNow, today: Date())
    }
}

#Preview {
    MealPlanningView()
}
