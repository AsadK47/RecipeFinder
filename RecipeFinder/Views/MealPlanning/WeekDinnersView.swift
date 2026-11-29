import SwiftUI

/// Plan's week calendar (vision reset 2026-11-29): Monday to Sunday, one row a day with its dinner's photo and name,
/// tonight outlined. Tap a dinner to open its recipe; a free night's + plans one. Each dinner ahead has a visible ⋯
/// (Cook, Move to…, Take off) and can be dragged onto another day — the drag is the bonus (principle 2). Past days are
/// read-only and quiet: dimmed, a cooked dinner still readable, nothing to tap but the recipe.
struct WeekDinnersView: View {
    let nights: [WeekDinners.Night]
    /// This week's days before today, folded into one line (`PlanWeek.pastToFold`, Screen rule 5).
    let pastFolded: Int
    /// Meals other than dinner planned on a night, for its day.
    let otherMeals: (Date) -> [MealTime]
    /// Opens the recipe page (owner 2026-11-20: a tap is not a decision to cook now).
    let onOpen: (RecipeModel) -> Void
    let onCook: (RecipeModel) -> Void
    let onPlan: (Date) -> Void
    let onOpenDay: (Date) -> Void
    /// ⋯ › Move to…: opens the next 14 days for this dinner.
    let onMoveTo: (MealPlanModel) -> Void
    /// A dragged dinner (by id) dropped on a night; true when it moved.
    let onDrop: (UUID, Date) -> Bool
    let onRemove: (MealPlanModel) -> Void

    @ScaledMetric(relativeTo: .body) private var photoSize: CGFloat = 56
    @ScaledMetric(relativeTo: .body) private var dayWidth: CGFloat = 44
    /// The night a dragged dinner is over, outlined so the drop lands where the cook expects.
    @State private var dropTarget: Date?
    /// The folded past days, opened by their line.
    @State private var showsPast = false

    var body: some View {
        // Not lazy: seven rows, every night in the tree for VoiceOver and UI tests.
        VStack(spacing: AppTheme.spacing8) {
            if pastFolded > 0 { pastLine }
            ForEach(Array(nights.enumerated()), id: \.element.id) { index, night in
                if index >= pastFolded || showsPast { row(night, index: index) }
            }
        }
    }

    /// "Mon 23 – Sat 28 · 2 cooked": the days gone this week in one quiet line; a tap shows them.
    private var pastLine: some View {
        let past = nights.prefix(pastFolded)
        let cooked = past.filter { $0.plan != nil }.count
        let range = [past.first, past.last].compactMap { $0?.date.formatted(.dateTime.weekday(.abbreviated).day()) }
        let title = (Set(range).count > 1 ? range.joined(separator: " – ") : range.first ?? "")
            + (cooked > 0 ? " · \(cooked) cooked" : "")
        return Button {
            HapticManager.shared.light()
            withAnimation(.appGentle) { showsPast.toggle() }
        } label: {
            HStack(spacing: AppTheme.spacing8) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .adaptiveSecondaryForeground()
                Spacer(minLength: 0)
                Image(systemName: showsPast ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .adaptiveSecondaryForeground()
            }
            .padding(.horizontal, AppTheme.spacing12)
            .frame(maxWidth: .infinity, minHeight: AppTheme.height44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(showsPast ? "Hides the days gone this week" : "Shows the days gone this week")
        .accessibilityIdentifier("plan.pastFold")
    }

    @ViewBuilder
    private func row(_ night: WeekDinners.Night, index: Int) -> some View {
        if night.isPast, night.plan == nil {
            // A missed night: just its date on one quiet line — never a dead tile (Screen rule 5).
            Text(night.date.formatted(.dateTime.weekday(.abbreviated).day()))
                .font(.subheadline.weight(.semibold))
                .adaptiveSecondaryForeground()
                .padding(.horizontal, AppTheme.spacing12)
                .frame(maxWidth: .infinity, minHeight: AppTheme.height28, alignment: .leading)
                .accessibilityLabel(Self.dayRowLabel(night, others: []))
                .accessibilityIdentifier("plan.day.\(index)")
        } else {
            card(night, index: index)
        }
    }

    private func card(_ night: WeekDinners.Night, index: Int) -> some View {
        HStack(spacing: AppTheme.spacing12) {
            dayColumn(night, index: index)
            content(night, index: index)
        }
        .padding(.horizontal, AppTheme.spacing12)
        .padding(.vertical, AppTheme.spacing8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .overlay {
            if night.isToday || dropTarget == night.date {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius16, style: .continuous)
                    .strokeBorder(AppTheme.accentColor, lineWidth: 2)
            }
        }
        .opacity(night.isPast ? AppTheme.mediumEmphasisOpacity : 1)
        .dropDestination(for: String.self) { items, _ in
            guard !night.isPast, let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
            return onDrop(id, night.date)
        } isTargeted: { over in
            if over, !night.isPast { dropTarget = night.date } else if dropTarget == night.date { dropTarget = nil }
        }
    }

    /// "Mon / 30": a tap opens the day's other meals. A past day is a plain label.
    @ViewBuilder
    private func dayColumn(_ night: WeekDinners.Night, index: Int) -> some View {
        let others = otherMeals(night.date)
        if night.isPast {
            dayLabel(night)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.dayRowLabel(night, others: []))
                .accessibilityIdentifier("plan.day.\(index)")
        } else {
            Button {
                HapticManager.shared.light()
                onOpenDay(night.date)
            } label: {
                dayLabel(night)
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

    private func dayLabel(_ night: WeekDinners.Night) -> some View {
        VStack(spacing: 0) {
            Text(night.date.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption.weight(.semibold))
                .adaptiveSecondaryForeground()
            Text(night.date.formatted(.dateTime.day()))
                .font(.title3.weight(.bold))
                .foregroundStyle(night.isToday ? AppTheme.onAccent : AppTheme.textColor())
                .frame(minWidth: AppTheme.height34, minHeight: AppTheme.height34)
                .background { if night.isToday { Circle().fill(AppTheme.accentColor) } }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(width: dayWidth)
        .frame(minHeight: AppTheme.height44)
    }

    @ViewBuilder
    private func content(_ night: WeekDinners.Night, index: Int) -> some View {
        if let plan = night.plan {
            plannedTile(night, plan: plan, index: index)
            if !night.isPast { moreMenu(night, plan: plan, index: index) }
        } else if !night.isPast {
            WeekDinnerEmptyTile(night: night, spokenDay: Self.spokenDay(night), onPlan: onPlan)
                .accessibilityIdentifier("plan.add.\(index)")
        }
    }

    private func plannedTile(_ night: WeekDinners.Night, plan: MealPlanModel, index: Int) -> some View {
        let others = night.isPast ? [] : otherMeals(night.date)
        return Button {
            guard let recipe = night.recipe else { return }
            HapticManager.shared.light()
            onOpen(recipe)
        } label: {
            HStack(spacing: AppTheme.spacing12) {
                photo(night, plan: plan)
                VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                    Text(plan.recipeName)
                        .font(.subheadline.weight(.semibold))
                        .adaptiveForegroundColor()
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if night.isPast {
                        Label("Cooked", systemImage: "checkmark.circle.fill")
                            .font(.caption2.weight(.bold))
                            .adaptiveSecondaryForeground()
                    } else if !others.isEmpty {
                        Text("+\(others.count) more")
                            .font(.caption)
                            .adaptiveSecondaryForeground()
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .modifier(DraggableDinner(plan: plan, enabled: WeekDinners.canMove(night)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Self.spokenDay(night)), dinner: \(plan.recipeName)\(night.isPast ? ", cooked" : "")")
        .accessibilityHint(Self.dinnerHint(night))
        .accessibilityAddTraits(night.recipe == nil ? [] : .isButton)
        .accessibilityActions { if !night.isPast { menuItems(night, plan: plan) } }
        .accessibilityIdentifier("plan.dinner.\(index)")
    }

    private func photo(_ night: WeekDinners.Night, plan: MealPlanModel) -> some View {
        Group {
            if let recipe = night.recipe {
                RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: photoSize)
            } else {
                RecipeImageView(imageName: nil, height: photoSize, recipeName: plan.recipeName)
            }
        }
        .frame(width: photoSize, height: photoSize)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cornerRadius12))
    }

    private func moreMenu(_ night: WeekDinners.Night, plan: MealPlanModel, index: Int) -> some View {
        Menu {
            menuItems(night, plan: plan)
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .adaptiveSecondaryForeground()
                .frame(width: AppTheme.height44, height: AppTheme.height44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("More for \(Self.spokenDay(night))")
        .accessibilityIdentifier("plan.more.\(index)")
    }

    @ViewBuilder
    private func menuItems(_ night: WeekDinners.Night, plan: MealPlanModel) -> some View {
        if let recipe = night.recipe {
            Button { onCook(recipe) } label: { Label("Cook", systemImage: "frying.pan") }
        }
        if WeekDinners.canMove(night) {
            Button { onMoveTo(plan) } label: { Label("Move to…", systemImage: "calendar") }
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

    /// "Saturday 28, also breakfast and lunch": what the day's "+2 more" stands for.
    nonisolated static func dayRowLabel(_ night: WeekDinners.Night, others: [MealTime]) -> String {
        let day = night.date.formatted(.dateTime.weekday(.wide).day())
        let lead = night.isToday ? "Tonight, \(day)" : day
        guard !others.isEmpty else { return lead }
        let names = others.map { $0.rawValue.lowercased() }
        let list = names.count > 1 ? names.dropLast().joined(separator: ", ") + " and " + (names.last ?? "") : names.joined()
        return "\(lead), also \(list)"
    }

    /// VoiceOver hint naming what the ⋯ menu (`menuItems`) offers for this night; a past dinner only opens.
    nonisolated static func dinnerHint(_ night: WeekDinners.Night) -> String {
        let opens = night.recipe == nil ? "This recipe is no longer in your library." : "Opens the recipe."
        guard !night.isPast else { return opens }
        var actions: [String] = []
        if night.recipe != nil { actions.append("cook it") }
        if WeekDinners.canMove(night) { actions.append("move it") }
        actions.append(night.plan?.isRecurring == true ? "take it off and stop it repeating" : "take it off the plan")
        // Joined by hand, not ListFormatStyle: the hint is British English whatever the device region (no Oxford comma).
        let list = actions.count > 1
            ? actions.dropLast().joined(separator: ", ") + " or " + (actions.last ?? "")
            : actions.joined()
        return "\(opens) Use actions to \(list)."
    }

    private static func spokenDay(_ night: WeekDinners.Night) -> String {
        night.isToday ? "Tonight" : night.date.formatted(.dateTime.weekday(.wide).day())
    }
}

/// Drag a one-off dinner ahead onto another day; repeating and past dinners stay put (`WeekDinners.canMove`).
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
