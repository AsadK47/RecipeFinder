import SwiftUI

// Full-screen cooking mode: large text, screen stays awake, per-step timers.
struct CookingModeView: View {
    let recipe: RecipeModel
    /// Logs the cook and says whether it counted; the caller then shows its Made it sheet (rating + photo) once
    /// this cover dismisses. False = already cooked today (one cook a day), so there's no sheet to close into.
    var onFinish: (() -> Bool)?

    // MARK: - State

    @State private var currentIndex: Int = 0
    /// Set once Finish is tapped, so leaving doesn't save a place to resume.
    @State private var isFinished = false
    /// Already cooked today: a short done screen instead of closing with no word.
    @State private var showDoneCard = false
    @State private var completedItems: Set<Int> = []
    /// Ingredients each item uses — matched once per cook, not on every redraw.
    @State private var stepIngredients: [[StepIngredientMatcher.Use]] = []
    @Environment(\.cookingTimers) private var cookingTimers
    @Environment(\.cookingResume) private var resumeMemory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Which way the last step change went, so the new step slides in from that side.
    @State private var movingForward = true
    /// Restores what the screen was on the way out, so Settings' Keep Screen Awake survives a cook.
    @State private var awake = ScreenAwakeHold(
        read: { UIApplication.shared.isIdleTimerDisabled },
        write: { UIApplication.shared.isIdleTimerDisabled = $0 }
    )

    // MARK: - Cooking items (ingredients + pre-prep + steps combined in order)

    // Pure, unit-tested model owns the ordering, index math and timer parsing; the view just renders it.
    private typealias CookingItem = CookingPlan.Item
    private var plan: CookingPlan { CookingPlan(prePrep: recipe.prePrepInstructions, steps: recipe.instructions) }

    private var motion: CookingStepMotion { CookingStepMotion(reduceMotion: reduceMotion) }

    private var layout: CookingModeLayout { CookingModeLayout(horizontal: horizontalSizeClass, vertical: verticalSizeClass) }

    private var current: CookingItem { plan.items[currentIndex] }
    private var isFirst: Bool { plan.isFirst(currentIndex) }
    private var isLast:  Bool { plan.isLast(currentIndex) }

    // Minutes extracted from the current step's text — drives the timer button.
    private var stepTimerMinutes: Int? { plan.timerMinutes(at: currentIndex) }

    /// One timer per step of this recipe: the step's button can't start a second copy while one is on.
    private var stepTimerKey: String { CookingTimers.stepKey(recipeID: recipe.id, index: currentIndex) }

    private var stepTimerName: String {
        let (label, _) = stepLabelAndTotal
        return CookingTimerName.name(
            for: current.displayText,
            uses: currentStepIngredients,
            ingredients: recipe.ingredients,
            fallback: "\(label) \(stepPositionInPhase)"
        )
    }

    private var currentStepIngredients: [StepIngredientMatcher.Use] {
        stepIngredients.indices.contains(currentIndex) ? stepIngredients[currentIndex] : []
    }

    /// Records the cook (streak + badges, via `onFinish`) and leaves. Shared by the "Finish" button and by
    /// "Done" when the user is already on the last step, so reaching the end credits the cook either way.
    private func finishCooking() {
        guard !isFinished else { return }
        isFinished = true
        resumeMemory.forget(recipe.id)
        BadgeManager.shared.unlockBadge(.headChef)
        // A logged cook closes straight into the caller's Made it sheet; one already counted today has no sheet.
        if onFinish?() ?? true {
            dismiss()
        } else {
            withAnimation(motion.animation) { showDoneCard = true }
        }
    }

    private func goBack() {
        movingForward = false
        withAnimation(motion.animation) { currentIndex -= 1 }
        HapticManager.shared.selection()
    }

    private func goNext() {
        if isLast {
            finishCooking()
        } else {
            movingForward = true
            withAnimation(motion.animation) { currentIndex += 1 }
            HapticManager.shared.selection()
        }
    }

    /// What a saved place is valid for: the cooking-mode lines plus ingredient names, so an edit resets it.
    static func resumeContent(for recipe: RecipeModel) -> [String] {
        let plan = CookingPlan(prePrep: recipe.prePrepInstructions, steps: recipe.instructions)
        return plan.sessionLines + recipe.ingredients.map(\.name)
    }

    /// Picks up where this recipe was left earlier in this app session (step + ticked ingredients).
    private func restorePlace() {
        let content = Self.resumeContent(for: recipe)
        guard let place = resumeMemory.place(for: recipe.id, content: content, itemCount: plan.count) else { return }
        currentIndex = place.index
        completedItems = place.checkedIngredients
    }

    private func rememberPlace() {
        guard !isFinished else { return }
        resumeMemory.remember(
            .init(index: currentIndex, checkedIngredients: completedItems),
            for: recipe.id,
            content: Self.resumeContent(for: recipe)
        )
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {
            if showDoneCard {
                Spacer(minLength: 0)
                CookingFinishedCard(recipeName: recipe.name) { dismiss() }
                Spacer(minLength: 0)
            } else {
                CookingProgressBar(progress: plan.progress(currentIndex),
                                   position: plan.positionDescription(at: currentIndex))
                CookingTimerStrip()
                Spacer(minLength: 0)
                // A ZStack so the leaving and arriving steps overlap while they cross-fade, instead of stacking.
                ZStack {
                    contentCard
                        .id(currentIndex)
                        .transition(motion.transition(forward: movingForward))
                }
                // iPad: the step is offered all the free height before the Spacers (a stack otherwise splits it
                // three ways), so ViewThatFits only scrolls a step that really doesn't fit.
                .layoutPriority(layout.centersStep ? 1 : 0)
                Spacer(minLength: 0)
                CookingNavigationRow(isFirst: isFirst, isLast: isLast, onBack: goBack, onNext: goNext)
            }
        }
        .frame(maxWidth: layout.maxContentWidth)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppTheme.spacing20)
        .padding(.bottom, AppTheme.spacing32)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                // On the last step, Done counts as finishing — otherwise a user who cooked all the way
                // through but tapped Done (not Finish) would silently lose streak/badge credit.
                Button("Done") {
                    if showDoneCard { dismiss() } else if isLast { finishCooking() } else { dismiss() }
                }
                    .font(.body.weight(.semibold))
                    .adaptiveForegroundColor()
                    .accessibilityIdentifier("cooking.done")
            }
        }
        .onAppear {
            stepIngredients = plan.ingredientUses(from: recipe.ingredients)
            restorePlace()
            awake.begin()
            CookingSession.shared.start(
                recipeName: recipe.name,
                items: plan.sessionLines
            )
            CookingSession.shared.setIndex(currentIndex)
        }
        .onDisappear {
            rememberPlace()
            awake.end()
            CookingSession.shared.end()
        }
        // Restore idle timer if interrupted (call/PiP/alert) and onDisappear never fires.
        .onChange(of: scenePhase) { _, phase in
            awake.sceneChanged(isActive: phase == .active)
        }
        .onChange(of: currentIndex) { _, new in
            CookingSession.shared.setIndex(new)
        }
        // Next/Back from the Live Activity or Siri (`CookingSession`).
        .task {
            for await _ in NotificationCenter.default.notifications(named: .cookingModeNextStep).map({ _ in () }) {
                guard !isLast else { continue }
                goNext()
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .cookingModePreviousStep).map({ _ in () }) {
                guard !isFirst else { continue }
                goBack()
            }
        }
        .sheetScaffold(recipe.name)
    }

    // MARK: - Content card

    @ViewBuilder
    private var contentCard: some View {
        if current.isIngredientList {
            CookingIngredientChecklist(recipe: recipe, completed: $completedItems, layout: layout)
        } else {
            stepCard
        }
    }

    private var stepCard: some View {
        // Spacing lives on the timer button, so a hidden one (its timer is on) leaves no gap.
        VStack(spacing: 0) {
            if layout.centersStep {
                // Unscrolled when it fits, so the Spacers around the card centre it; long steps still scroll.
                ViewThatFits(in: .vertical) {
                    stepContent
                    ScrollView { stepContent }
                }
            } else {
                ScrollView { stepContent }
            }

            // The button comes back once the step's pill is cleared, not the moment its timer hits zero.
            if let minutes = stepTimerMinutes,
               let title = Self.stepTimerOffer(minutes: minutes, pill: CookingTimerBoard.pill(cookingTimers.timers, forKey: stepTimerKey)) {
                // Key and name taken now: a step fading out after Next must still start its own timer, not the new step's.
                stepTimerButton(title: title, minutes: minutes, key: stepTimerKey, name: stepTimerName)
                    .padding(.top, AppTheme.spacing20)
            }
        }
    }

    private var stepContent: some View {
        VStack(spacing: AppTheme.spacing16) {
            Text(current.displayText)
                .font(.system(layout.stepTextStyle))
                .fontWeight(.medium)
                .adaptiveForegroundColor()
                .lineSpacing(6)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppTheme.spacing24)
                .appCard()

            let used = currentStepIngredients
            if !used.isEmpty {
                CookingStepIngredients(uses: used, ingredients: recipe.ingredients, scaleFactor: recipe.scaleFactor,
                                       lineStyle: layout.stepIngredientStyle)
            }
        }
    }

    private func stepTimerButton(title: String, minutes: Int, key: String, name: String) -> some View {
        Button {
            withAnimation(.appSnappy) {
                _ = cookingTimers.start(name: name, minutes: minutes, key: key)
            }
            HapticManager.shared.success()
        } label: {
            Label(title, systemImage: "timer")
                .font(.headline)
                .padding(.horizontal, AppTheme.spacing24)
                .padding(.vertical, AppTheme.spacing14)
                .frame(maxWidth: .infinity)
                .adaptiveForegroundColor()
                .appCard(in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("cooking.startTimer")
    }

    /// The step's "Start N-minute timer", or nil while its pill shows (running, paused, or done until cleared):
    /// the pill at the top is then the one place that shows it (and pauses, stops or clears it).
    static func stepTimerOffer(minutes: Int?, pill: CookingTimerBoard.Timer?) -> String? {
        guard let minutes, pill == nil else { return nil }
        return "Start \(minutes)-minute timer"
    }

    private var stepLabelAndTotal: (String, Int) { plan.phaseLabel(at: currentIndex) }
    private var stepPositionInPhase: Int { plan.positionInPhase(at: currentIndex) }
}
