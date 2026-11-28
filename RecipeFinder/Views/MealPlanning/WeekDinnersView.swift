import SwiftUI

/// Plan's nights as dinner photos, tonight first and full width. Tap a planned night to open its recipe; hold it to
/// cook it, move it to another night (swapping with that night's dinner) or take it off. Tap an empty night to plan its
/// dinner. Tap a night's day row for its breakfast, lunch and snacks. Past nights come only when cooked (`PlanWeek`).
struct WeekDinnersView: View {
    let nights: [WeekDinners.Night]
    /// Meals other than dinner planned on a night, for its day row.
    let otherMeals: (Date) -> [MealTime]
    /// Opens the recipe page (owner 2026-11-20: a tap is not a decision to cook now).
    let onOpen: (RecipeModel) -> Void
    let onCook: (RecipeModel) -> Void
    let onPlan: (Date) -> Void
    let onOpenDay: (Date) -> Void
    let onMove: (MealPlanModel, Date) -> Void
    let onRemove: (MealPlanModel) -> Void

    @ScaledMetric(relativeTo: .body) private var photoHeight: CGFloat = 96
    @ScaledMetric(relativeTo: .body) private var tonightPhotoHeight: CGFloat = 160

    /// Tonight leads on its own row (design pass 2026-11-28); the rest pair up.
    private var rows: [[Int]] {
        var rows: [[Int]] = []
        var rest = Array(nights.indices)
        if let first = rest.first, nights[first].isToday {
            rows.append([first])
            rest.removeFirst()
        }
        for start in stride(from: 0, to: rest.count, by: 2) {
            rows.append(Array(rest[start..<min(start + 2, rest.count)]))
        }
        return rows
    }

    var body: some View {
        // Not lazy: seven tiles at most, and every night should be in the tree for VoiceOver and UI tests.
        VStack(spacing: AppTheme.spacing12) {
            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: AppTheme.spacing12) {
                    ForEach(row, id: \.self) { cell($0) }
                    if row.count == 1, !nights[row[0]].isToday { Color.clear.frame(maxWidth: .infinity) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func cell(_ index: Int) -> some View {
        let night = nights[index]
        let height = night.isToday ? tonightPhotoHeight : photoHeight
        return VStack(alignment: .leading, spacing: AppTheme.spacing4) {
            dayRow(night, index: index)
            Group {
                if let plan = night.plan {
                    plannedTile(night, plan: plan, photoHeight: height)
                } else {
                    WeekDinnerEmptyTile(night: night, spokenDay: Self.spokenDay(night), photoHeight: height,
                                        onPlan: onPlan)
                }
            }
            .accessibilityIdentifier("plan.dinner.\(index)")
        }
        .padding(AppTheme.spacing8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .appCard()
    }

    /// The day itself: a tap opens its other meals. A past night is history, so its row is a plain label.
    @ViewBuilder
    private func dayRow(_ night: WeekDinners.Night, index: Int) -> some View {
        let others = otherMeals(night.date)
        if night.isPast {
            dayLabel(night, others: others)
                .frame(minHeight: AppTheme.height44, alignment: .leading)
        } else {
            Button {
                HapticManager.shared.light()
                onOpenDay(night.date)
            } label: {
                HStack(spacing: AppTheme.spacing4) {
                    dayLabel(night, others: others)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .adaptiveSecondaryForeground()
                }
                .frame(minHeight: AppTheme.height44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Self.dayRowLabel(night, others: others))
            .accessibilityHint("Shows this day's meals")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("plan.day.\(index)")
        }
    }

    private func plannedTile(_ night: WeekDinners.Night, plan: MealPlanModel, photoHeight: CGFloat) -> some View {
        Button {
            guard let recipe = night.recipe else { return }
            HapticManager.shared.light()
            onOpen(recipe)
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                photo(night, plan: plan, height: photoHeight)
                Text(plan.recipeName)
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu { moveMenu(night, plan: plan) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.spokenDay(night)), dinner: \(plan.recipeName)\(night.isPast ? ", cooked" : "")")
        .accessibilityHint(Self.dinnerHint(night, in: nights))
        .accessibilityAddTraits(night.recipe == nil ? [] : .isButton)
        .accessibilityActions { moveMenu(night, plan: plan) }
    }

    @ViewBuilder
    private func photo(_ night: WeekDinners.Night, plan: MealPlanModel, height: CGFloat) -> some View {
        Group {
            if let recipe = night.recipe {
                RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: height)
            } else {
                RecipeImageView(imageName: nil, height: height, recipeName: plan.recipeName)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius12))
    }

    @ViewBuilder
    private func moveMenu(_ night: WeekDinners.Night, plan: MealPlanModel) -> some View {
        if let recipe = night.recipe {
            Button { onCook(recipe) } label: { Label("Cook", systemImage: "frying.pan") }
        }
        ForEach(WeekDinners.moveTargets(from: night, in: nights)) { target in
            Button { onMove(plan, target.date) } label: {
                Label(Self.moveTitle(to: target), systemImage: target.plan == nil ? "arrow.right" : "arrow.left.arrow.right")
            }
        }
        if plan.isRecurring {
            // Moving one copy of a weekly dinner would be refilled from the series (see WeekDinners); taking it off
            // stops the series (MealPlanningManager), so that's allowed.
            Text("Repeats every \(plan.date.formatted(.dateTime.weekday(.wide)))")
            Button(role: .destructive) { onRemove(plan) } label: {
                Label("Take off and stop repeating", systemImage: "trash")
            }
        } else {
            Button(role: .destructive) { onRemove(plan) } label: { Label("Take off the plan", systemImage: "trash") }
        }
    }

    private func dayLabel(_ night: WeekDinners.Night, others: [MealTime]) -> some View {
        HStack(spacing: AppTheme.spacing4) {
            if night.isToday {
                Text("Tonight")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(AppTheme.onAccent)
                    .padding(.horizontal, AppTheme.spacing8)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(AppTheme.accentColor))
            }
            Text(night.date.formatted(.dateTime.weekday(.abbreviated).day()))
                .font(.caption.weight(.semibold))
                .adaptiveSecondaryForeground()
            if night.isPast {
                // Plan shows a past night only once its dinner was cooked (PlanWeek.shown).
                Label("Cooked", systemImage: "checkmark.circle.fill")
                    .font(.caption2.weight(.bold))
                    .adaptiveSecondaryForeground()
                    .labelStyle(.titleAndIcon)
            }
            if !others.isEmpty, !night.isPast {
                Text("+\(others.count)")
                    .font(.caption2.weight(.semibold))
                    .adaptiveSecondaryForeground()
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// "Saturday 28, also breakfast and lunch": what the day row's "+2" stands for.
    nonisolated static func dayRowLabel(_ night: WeekDinners.Night, others: [MealTime]) -> String {
        let day = night.date.formatted(.dateTime.weekday(.wide).day())
        let lead = night.isToday ? "Tonight, \(day)" : day
        guard !others.isEmpty else { return lead }
        let names = others.map { $0.rawValue.lowercased() }
        let list = names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "") : names.joined()
        return "\(lead), also \(list)"
    }

    /// VoiceOver hint naming every action the hold menu (`moveMenu`) offers for this night, so it can't promise a
    /// move `WeekDinners.moveTargets` withholds (past nights, repeating dinners, no other night ahead).
    nonisolated static func dinnerHint(_ night: WeekDinners.Night, in nights: [WeekDinners.Night]) -> String {
        var actions: [String] = []
        if night.recipe != nil { actions.append(night.isPast ? "cook it again" : "cook it") }
        if !WeekDinners.moveTargets(from: night, in: nights).isEmpty { actions.append("move it") }
        actions.append(night.plan?.isRecurring == true ? "take it off and stop it repeating" : "take it off the plan")
        let opens = night.recipe == nil ? "This recipe is no longer in your library." : "Opens the recipe."
        // Joined by hand, not ListFormatStyle: the hint is British English whatever the device region (no Oxford comma).
        let list = actions.count > 1
            ? actions.dropLast().joined(separator: ", ") + " or " + (actions.last ?? "")
            : actions.joined()
        return "\(opens) Use actions to \(list)."
    }

    private static func spokenDay(_ night: WeekDinners.Night) -> String {
        night.isToday ? "Tonight" : night.date.formatted(.dateTime.weekday(.wide).day())
    }

    private static func moveTitle(to target: WeekDinners.Night) -> String {
        let day = target.isToday ? "tonight" : target.date.formatted(.dateTime.weekday(.wide))
        guard let other = target.plan else { return "Move to \(day)" }
        return "Swap with \(day) (\(other.recipeName))"
    }
}
