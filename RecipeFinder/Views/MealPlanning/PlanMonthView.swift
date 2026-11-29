import SwiftUI

/// Plan's Month (vision reset 2026-11-29): a Monday-first grid, each day with its dinner's photo (or a dot for other
/// meals), today filled, the picked day outlined. Tap a day from today on to see and plan its meals below; past days
/// are dimmed and read-only, like the week.
struct PlanMonthView: View {
    /// `PlanWeek.monthDays`: nil pads, one entry per day.
    let days: [Date?]
    /// The month's nights by day (start of day).
    let nights: [Date: WeekDinners.Night]
    /// Days (start of day) with a meal other than dinner, for the dot.
    let otherMealDays: Set<Date>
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
                .accessibilityLabel(Self.cellLabel(day, night: night, otherMeals: false))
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
            .accessibilityLabel(Self.cellLabel(day, night: night, otherMeals: hasOtherMeals(day)))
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
            marker(day, night: night)
                .frame(width: thumbSize, height: thumbSize)
        }
        .frame(maxWidth: .infinity, minHeight: AppTheme.height56)
        .contentShape(Rectangle())
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: AppTheme.cornerRadius10, style: .continuous)
                    .strokeBorder(AppTheme.accentColor, lineWidth: 2)
            }
        }
    }

    @ViewBuilder
    private func marker(_ day: Date, night: WeekDinners.Night?) -> some View {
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
        } else if night?.isPast != true, hasOtherMeals(day) {
            Circle()
                .fill(AppTheme.accentColor)
                .frame(width: AppTheme.height8, height: AppTheme.height8)
        } else {
            Color.clear
        }
    }

    private func hasOtherMeals(_ day: Date) -> Bool {
        otherMealDays.contains(Calendar.current.startOfDay(for: day))
    }

    /// "Monday 30 November, dinner: Curry" — what the cell's photo or dot stands for.
    nonisolated static func cellLabel(_ day: Date, night: WeekDinners.Night?, otherMeals: Bool) -> String {
        let date = day.formatted(.dateTime.weekday(.wide).day().month(.wide))
        let lead = night?.isToday == true ? "Today, \(date)" : date
        if let plan = night?.plan { return "\(lead), dinner: \(plan.recipeName)\(night?.isPast == true ? ", cooked" : "")" }
        return otherMeals ? "\(lead), meals planned" : lead
    }

    /// "M T W T F S S", Monday first like the grid (`PlanWeek.mondayFirst`).
    private static var weekdaySymbols: [String] {
        let symbols = Calendar.current.veryShortStandaloneWeekdaySymbols
        guard symbols.count == 7 else { return symbols }
        return Array(symbols[1...] + symbols[..<1])
    }
}
