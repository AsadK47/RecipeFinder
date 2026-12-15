import SwiftUI

/// Plan's Month (vision reset 2026-11-29): a Monday-first grid, each day with its dinner's photo and a dot per other
/// meal (as the week strip), today filled, the picked day outlined; VoiceOver reads every meal by name. Tap a day from
/// today on to see and plan its meals below; past days are dimmed and read-only.
struct PlanMonthView: View {
    /// `PlanWeek.monthDays`: nil pads, one entry per day.
    let days: [Date?]
    /// The month's nights by day (start of day).
    let nights: [Date: WeekDinners.Night]
    /// The month's shown plans by day (start of day), for the dots and VoiceOver.
    let plans: [Date: [MealPlanModel]]
    let selectedDate: Date
    let onSelect: (Date) -> Void

    @ScaledMetric(relativeTo: .body) private var thumbSize: CGFloat = 28
    private let columns = Array(repeating: GridItem(.flexible(), spacing: AppTheme.spacing4), count: 7)

    var body: some View {
        LazyVGrid(columns: columns, spacing: AppTheme.spacing4) {
            // By position: "T" and "S" come twice.
            ForEach(Array(Self.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption2.weight(.semibold))
                    .adaptiveSecondaryForeground()
                    .accessibilityHidden(true)
            }
            ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                if let day {
                    cell(day)
                } else {
                    Color.clear.frame(height: AppTheme.height44)
                }
            }
        }
        .padding(AppTheme.spacing8)
        .appCard()
    }

    @ViewBuilder
    private func cell(_ day: Date) -> some View {
        let night = nights[Calendar.current.startOfDay(for: day)]
        let isSelected = Calendar.current.isDate(day, inSameDayAs: selectedDate)
        let content = cellContent(day, night: night, isSelected: isSelected)
        if night?.isPast == true {
            content
                .opacity(AppTheme.mediumEmphasisOpacity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(PlanDay.monthCellLabel(day, plans: plansOn(day), today: Date()))
                .accessibilityIdentifier("plan.month.day.\(Calendar.current.component(.day, from: day))")
        } else {
            Button {
                HapticManager.shared.light()
                onSelect(day)
            } label: {
                content
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(PlanDay.monthCellLabel(day, plans: plansOn(day), today: Date()))
            .accessibilityHint("Shows this day's meals")
            .accessibilityAddTraits(isSelected ? AccessibilityTraits([.isButton, .isSelected]) : .isButton)
            .accessibilityIdentifier("plan.month.day.\(Calendar.current.component(.day, from: day))")
        }
    }

    private func cellContent(_ day: Date, night: WeekDinners.Night?, isSelected: Bool) -> some View {
        VStack(spacing: 2) {
            Text(day.formatted(.dateTime.day()))
                .font(.caption.weight(.semibold))
                .foregroundStyle(night?.isToday == true ? AppTheme.onAccent : AppTheme.textColor())
                .frame(minWidth: AppTheme.height24, minHeight: AppTheme.height24)
                .background { if night?.isToday == true { Circle().fill(AppTheme.accentColor) } }
            marker(night)
                .frame(width: thumbSize, height: thumbSize)
            dots(PlanDay.otherMeals(on: day, plans: plansOn(day)).count)
        }
        // Room inside the picked day's outline, so the dots don't sit on it.
        .padding(.vertical, AppTheme.spacing4)
        .frame(maxWidth: .infinity, minHeight: AppTheme.height56)
        .contentShape(Rectangle())
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius10, style: .continuous)
                    .strokeBorder(AppTheme.accentColor, lineWidth: 2)
            }
        }
    }

    /// The dinner's photo; a day without dinner keeps the space so the dots line up across the row.
    @ViewBuilder
    private func marker(_ night: WeekDinners.Night?) -> some View {
        if let plan = night?.plan {
            Group {
                if let recipe = night?.recipe {
                    RecipeImageView(recipe: recipe, imageName: recipe.heroImageName, height: thumbSize)
                } else {
                    RecipeImageView(imageName: nil, height: thumbSize, recipeName: plan.recipeName)
                }
            }
            .frame(width: thumbSize, height: thumbSize)
            .clipShape(Circle())
        } else {
            Color.clear
        }
    }

    /// One dot per meal other than dinner (at most three), like the week strip; none keeps the row's height.
    private func dots(_ count: Int) -> some View {
        HStack(spacing: AppTheme.spacing3) {
            ForEach(0..<max(count, 1), id: \.self) { _ in
                Circle()
                    .fill(AppTheme.textColor())
                    .frame(width: AppTheme.spacing5, height: AppTheme.spacing5)
                    .opacity(count == 0 ? 0 : 1)
            }
        }
        .accessibilityHidden(true)
    }

    private func plansOn(_ day: Date) -> [MealPlanModel] {
        plans[Calendar.current.startOfDay(for: day)] ?? []
    }

    /// "M T W T F S S", Monday first like the grid (`PlanWeek.mondayFirst`), English on every device (SHIP_BAR F10).
    private static var weekdaySymbols: [String] {
        var calendar = Calendar.current
        calendar.locale = BritishDate.locale
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        guard symbols.count == 7 else { return symbols }
        return Array(symbols[1...] + symbols[..<1])
    }
}
