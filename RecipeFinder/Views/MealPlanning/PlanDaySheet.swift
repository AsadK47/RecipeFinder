import SwiftUI

/// Half sheet of the next 14 days with each day's meal (vision reset 2026-11-29): "Add to plan" from a recipe page,
/// and Plan's ⋯ › Move to…. Add shows Breakfast / Lunch / Dinner / Snack on top, set to the recipe's own meal (owner
/// 2026-12-04); one tap on a day picks it and closes the sheet; the caller confirms with a toast.
struct PlanDaySheet: View {
    enum Purpose {
        case add(RecipeModel)
        /// Moving this dinner: its own day and days held by a weekly dinner can't take it (`WeekDinners.move`).
        case move(MealPlanModel)
    }

    let purpose: Purpose
    let onPick: (Date, MealTime) -> Void

    @Environment(\.mealPlanning) private var mealPlanning
    @Environment(\.dismiss) private var dismiss
    /// Read once as the sheet opens (Performance: no lookups in `body`).
    @State private var days: [PlanDayChoices.Day] = []
    @State private var mealTime: MealTime

    init(purpose: Purpose, onPick: @escaping (Date, MealTime) -> Void) {
        self.purpose = purpose
        self.onPick = onPick
        switch purpose {
        case .add(let recipe): _mealTime = State(initialValue: PlanDayChoices.mealTime(for: recipe))
        case .move(let plan): _mealTime = State(initialValue: plan.mealTime)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing8) {
                if case .add = purpose { mealPicker }
                Text(subtitle)
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, AppTheme.spacing4)
                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    row(day, index: index)
                }
            }
            .padding(.horizontal, AppTheme.spacing20)
            .padding(.vertical, AppTheme.spacing8)
        }
        .onAppear(perform: loadDays)
        .onChange(of: mealTime) { _, _ in loadDays() }
        .sheetCloseButton()
        .sheetScaffold(title)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ day: PlanDayChoices.Day, index: Int) -> some View {
        let enabled = isEnabled(day)
        return Button {
            HapticManager.shared.success()
            onPick(day.date, mealTime)
            dismiss()
        } label: {
            HStack(spacing: AppTheme.spacing12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(day.title)
                        .font(.body.weight(.semibold))
                        .adaptiveForegroundColor()
                    Text(day.mealName ?? "Free")
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                        .lineLimit(1)
                }
                Spacer(minLength: AppTheme.spacing8)
                Image(systemName: icon(day))
                    .font(.title3)
                    .adaptiveForegroundColor(opacity: AppTheme.highEmphasisOpacity)
            }
            .padding(.horizontal, AppTheme.spacing16)
            .frame(maxWidth: .infinity, minHeight: AppTheme.height56, alignment: .leading)
            .contentShape(Rectangle())
            .appCard()
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : AppTheme.lowEmphasisOpacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.title), \(day.mealName.map { "\($0) planned" } ?? "free")")
        .accessibilityHint(hint(day))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("planDay.\(index)")
    }

    /// The meal is a visible choice, not a hidden menu: a recipe can be planned for any meal in one tap.
    private var mealPicker: some View {
        Picker("Meal", selection: $mealTime) {
            ForEach(MealTime.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .padding(.bottom, AppTheme.spacing4)
        .accessibilityIdentifier("planDay.mealTime")
    }

    private var title: String {
        switch purpose {
        case .add: "Add to plan"
        case .move: "Move to…"
        }
    }

    private var subtitle: String {
        switch purpose {
        case .add(let recipe): "Pick \(mealTime == .dinner ? "a night" : "a day") for \(recipe.name)"
        case .move(let plan): "Pick \(mealTime == .dinner ? "a night" : "a day") for \(plan.recipeName)"
        }
    }

    private func isEnabled(_ day: PlanDayChoices.Day) -> Bool {
        guard case .move(let plan) = purpose else { return true }
        return PlanDayChoices.canMove(plan, to: day)
    }

    /// + for a free day; Add replaces (↻), Move swaps (⇄); ✓ where this recipe already is.
    private func icon(_ day: PlanDayChoices.Day) -> String {
        guard day.mealName != nil else { return "plus.circle" }
        switch purpose {
        case .add(let recipe): return day.mealName == recipe.name ? "checkmark.circle" : "arrow.triangle.2.circlepath"
        case .move: return "arrow.left.arrow.right"
        }
    }

    private func hint(_ day: PlanDayChoices.Day) -> String {
        switch purpose {
        case .add(let recipe):
            day.mealName == recipe.name ? "Already planned"
                : day.mealName.map { "Plans it instead of \($0)" } ?? "Plans it for \(mealTime.rawValue.lowercased())"
        case .move: day.mealName.map { "Swaps with \($0)" } ?? "Moves \(mealTime.rawValue.lowercased()) here"
        }
    }

    private func loadDays() {
        let today = Date()
        let dates = (0..<PlanDayChoices.dayCount).compactMap {
            Calendar.current.date(byAdding: .day, value: $0, to: Calendar.current.startOfDay(for: today))
        }
        let plans = dates.flatMap { mealPlanning.mealPlans(for: $0) } + mealPlanning.recurringMealPlans
        days = PlanDayChoices.days(today: today, plans: plans, mealTime: mealTime)
    }
}
