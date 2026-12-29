import SwiftUI

/// The day picked in Plan's strip (owner 2026-12-07, option A): dinner as a photo card with Cook ("Tonight's dinner"),
/// or a Pick dinner card while free; under it breakfast and lunch as slim rows ("Add" while free) and a snack once
/// planned — every meal named with no tap. Tap a meal to open its recipe; swipe it left to take it off; its ⋯ (or a
/// long-press) holds the rest (`PlanDay.actions`: Cook, Move to…, Repeat weekly, reminders, Take off; SHIP_BAR F4).
/// A past day is read-only.
struct PlanDayView: View {
    /// "Tonight's dinner", "Saturday's dinner".
    let dinnerTitle: String
    let isPast: Bool
    /// Dinner first, then the day's other meals (`PlanDay.meals`).
    let meals: [PlanDay.Meal]
    /// A planned meal with no recipe says why (`PlanDay.hint`).
    let reading: LibraryReading
    let onOpen: (RecipeModel) -> Void
    let onCook: (RecipeModel) -> Void
    /// A free meal's Add: the recipe picker for that meal.
    let onAdd: (MealTime) -> Void
    let onMoveTo: (MealPlanModel) -> Void
    let onToggleRecurring: (MealPlanModel) -> Void
    let onEditReminder: (MealTime) -> Void
    let onRemoveReminder: (MealTime) -> Void
    let onTakeOff: (MealPlanModel) -> Void

    @ScaledMetric(relativeTo: .body) private var photoHeight: CGFloat = 150
    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 40

    var body: some View {
        VStack(spacing: AppTheme.spacing8) {
            if let dinner = meals.first {
                dinnerCard(dinner)
            }
            ForEach(meals.dropFirst()) { meal in
                row(meal)
            }
        }
    }

    // MARK: - Dinner

    @ViewBuilder
    private func dinnerCard(_ meal: PlanDay.Meal) -> some View {
        if let plan = meal.plan {
            plannedDinner(meal, plan: plan)
        } else if isPast {
            // A past night with no dinner: one quiet line, never a dead tile.
            Text("No dinner")
                .font(.subheadline.weight(.semibold))
                .adaptiveSecondaryForeground()
                .frame(maxWidth: .infinity, minHeight: AppTheme.height44, alignment: .leading)
                .padding(.horizontal, AppTheme.spacing12)
                .accessibilityIdentifier("plan.noDinner")
        } else {
            pickDinner
        }
    }

    private func plannedDinner(_ meal: PlanDay.Meal, plan: MealPlanModel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                open(meal)
            } label: {
                Group {
                    if let recipe = meal.recipe {
                        RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: photoHeight)
                    } else {
                        RecipeImageView(imageName: nil, height: photoHeight, recipeName: plan.recipeName)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: photoHeight)
                .clipped()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHidden(true)

            HStack(spacing: AppTheme.spacing12) {
                Button {
                    open(meal)
                } label: {
                    VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                        Text(dinnerTitle)
                            .font(.caption.weight(.semibold))
                            .adaptiveSecondaryForeground()
                        Text(plan.recipeName)
                            .font(.headline)
                            .adaptiveForegroundColor()
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        if isPast {
                            Label("Cooked", systemImage: "checkmark.circle.fill")
                                .font(.caption2.weight(.bold))
                                .adaptiveSecondaryForeground()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(meal.label + (isPast ? ", cooked" : ""))
                .accessibilityValue(dinnerTitle)
                .accessibilityHint(PlanDay.hint(for: meal, isPast: isPast, reading: reading))
                .accessibilityAddTraits(meal.recipe == nil ? [] : .isButton)
                .accessibilityActions { menuItems(meal, plan: plan) }
                .accessibilityIdentifier("plan.meal.Dinner")

                if let recipe = meal.recipe, !isPast {
                    // Secondary: Plan's one filled button stays the week's (Screen rule 1).
                    PrimaryButton("Cook", systemImage: "frying.pan", size: .compact, variant: .secondary) {
                        onCook(recipe)
                    }
                    .accessibilityIdentifier("plan.cook")
                }
                moreMenu(meal, plan: plan)
            }
            .padding(AppTheme.spacing12)
        }
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius16, style: .continuous))
        .appCard()
        .contextMenu { menuItems(meal, plan: plan) }
        .modifier(SwipeToRemove(isEnabled: !isPast) { onTakeOff(plan) })
        .modifier(DraggableDinner(plan: plan, enabled: PlanDay.actions(for: meal, isPast: isPast).contains(.move)))
    }

    private var pickDinner: some View {
        Button {
            HapticManager.shared.light()
            onAdd(.dinner)
        } label: {
            HStack(spacing: AppTheme.spacing12) {
                VStack(alignment: .leading, spacing: AppTheme.spacing2) {
                    Text(dinnerTitle)
                        .font(.caption.weight(.semibold))
                        .adaptiveSecondaryForeground()
                    Text("Pick dinner")
                        .font(.headline)
                        .adaptiveForegroundColor()
                }
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .adaptiveForegroundColor()
                    .frame(width: AppTheme.height44, height: AppTheme.height44)
                    .appCard(in: Circle())
            }
            .padding(AppTheme.spacing12)
            .frame(maxWidth: .infinity, minHeight: AppTheme.height80, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .appCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(dinnerTitle), pick dinner")
        .accessibilityHint("Opens your recipes to plan dinner")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("plan.add.Dinner")
    }

    // MARK: - Other meals

    @ViewBuilder
    private func row(_ meal: PlanDay.Meal) -> some View {
        if let plan = meal.plan {
            // The ⋯ sits beside the row's Button, never inside its label, so its tap can't also open the recipe.
            HStack(spacing: 0) {
                plannedRow(meal, plan: plan)
                moreMenu(meal, plan: plan)
            }
            // Room for the ⋯'s 8 pt bleed (`RowMenuButton`), so its 44 pt hit area stays on the card.
            .padding(.trailing, isPast ? 0 : AppTheme.spacing8)
            .appCard()
            .contextMenu { menuItems(meal, plan: plan) }
            .modifier(SwipeToRemove(isEnabled: !isPast) { onTakeOff(plan) })
        } else {
            Button {
                HapticManager.shared.light()
                onAdd(meal.mealTime)
            } label: {
                rowContent(meal) {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                        .adaptiveForegroundColor()
                        .frame(width: thumbSize, height: thumbSize)
                } name: {
                    Text("Add")
                        .font(.subheadline)
                        .adaptiveSecondaryForeground()
                }
            }
            .buttonStyle(.plain)
            .appCard()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(meal.mealTime.rawValue), add")
            .accessibilityHint("Opens your recipes to plan \(meal.mealTime.rawValue.lowercased())")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("plan.add.\(meal.mealTime.rawValue)")
        }
    }

    private func plannedRow(_ meal: PlanDay.Meal, plan: MealPlanModel) -> some View {
        Button {
            open(meal)
        } label: {
            rowContent(meal) {
                Group {
                    if let recipe = meal.recipe {
                        RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: thumbSize)
                    } else {
                        RecipeImageView(imageName: nil, height: thumbSize, recipeName: plan.recipeName)
                    }
                }
                .frame(width: thumbSize, height: thumbSize)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius8))
            } name: {
                Text(plan.recipeName)
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(meal.label + (isPast ? ", cooked" : ""))
        .accessibilityHint(PlanDay.hint(for: meal, isPast: isPast, reading: reading))
        .accessibilityAddTraits(meal.recipe == nil ? [] : .isButton)
        .accessibilityActions { menuItems(meal, plan: plan) }
        .accessibilityIdentifier("plan.meal.\(meal.mealTime.rawValue)")
    }

    /// The long-press menu as a visible 44 pt ⋯ (SHIP_BAR F4); none on a past day, which has no actions.
    @ViewBuilder
    private func moreMenu(_ meal: PlanDay.Meal, plan: MealPlanModel) -> some View {
        if !PlanDay.actions(for: meal, isPast: isPast).isEmpty {
            RowMenuButton(accessibilityLabel: "More for \(plan.recipeName)") { menuItems(meal, plan: plan) }
                .accessibilityIdentifier("plan.meal.\(meal.mealTime.rawValue).more")
        }
    }

    /// "Breakfast   Porridge   [photo]": the meal small, the dish prominent (Screen rule 8).
    private func rowContent(
        _ meal: PlanDay.Meal, @ViewBuilder trailing: () -> some View, @ViewBuilder name: () -> some View
    ) -> some View {
        HStack(spacing: AppTheme.spacing12) {
            Text(meal.mealTime.rawValue)
                .font(.caption.weight(.semibold))
                .adaptiveSecondaryForeground()
                .frame(width: AppTheme.height80, alignment: .leading)
            name()
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, AppTheme.spacing12)
        .padding(.vertical, AppTheme.spacing8)
        .frame(maxWidth: .infinity, minHeight: AppTheme.height56, alignment: .leading)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func open(_ meal: PlanDay.Meal) {
        guard let recipe = meal.recipe else { return }
        HapticManager.shared.light()
        onOpen(recipe)
    }

    @ViewBuilder
    private func menuItems(_ meal: PlanDay.Meal, plan: MealPlanModel) -> some View {
        ForEach(PlanDay.actions(for: meal, isPast: isPast), id: \.self) { action in
            switch action {
            case .cook:
                if let recipe = meal.recipe {
                    Button { onCook(recipe) } label: { Label("Cook", systemImage: "frying.pan") }
                }
            case .move:
                Button { onMoveTo(plan) } label: { Label("Move to…", systemImage: "calendar") }
            case .repeatWeekly:
                Button { onToggleRecurring(plan) } label: { Label("Repeat weekly", systemImage: "repeat") }
            case .stopRepeating:
                Button { onToggleRecurring(plan) } label: { Label("Stop repeating", systemImage: "repeat.1") }
            case .remind:
                Button { onEditReminder(meal.mealTime) } label: { Label("Remind me…", systemImage: "bell") }
            case .editReminder:
                Button { onEditReminder(meal.mealTime) } label: { Label("Edit reminder", systemImage: "bell") }
            case .removeReminder:
                Button(role: .destructive) { onRemoveReminder(meal.mealTime) } label: {
                    Label("Remove reminder", systemImage: "bell.slash")
                }
            case .takeOff:
                Button(role: .destructive) { onTakeOff(plan) } label: { Label("Take off the plan", systemImage: "trash") }
            case .takeOffAndStop:
                Button(role: .destructive) { onTakeOff(plan) } label: {
                    Label("Take off and stop repeating", systemImage: "trash")
                }
            }
        }
    }
}

/// Drag a one-off dinner ahead onto another day in the strip; repeating and past dinners stay put.
private struct DraggableDinner: ViewModifier {
    let plan: MealPlanModel
    let enabled: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.draggable(plan.id.uuidString) {
                Text(plan.recipeName)
                    .font(.subheadline.weight(.semibold))
                    .padding(AppTheme.spacing12)
                    .appCard()
            }
        } else {
            content
        }
    }
}
