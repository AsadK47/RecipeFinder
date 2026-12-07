import SwiftUI

/// Plan's week as seven equal days, Monday to Sunday (owner 2026-12-07, option A): weekday letter, date and a dot per
/// planned meal. Today is the filled date, the picked day sits on a frosted tile; a past day that had a meal is dimmed
/// (done), any other past day looks like a day ahead and every day can be picked. Swipe for the week before or after;
/// drop a dragged dinner on a day ahead to move it there.
struct PlanDayStrip: View {
    let cells: [PlanDay.Cell]
    /// The meal times planned on a day, for its VoiceOver label.
    let mealTimes: (Date) -> [MealTime]
    let selectedDate: Date
    let onSelect: (Date) -> Void
    /// -1 for the week before, 1 for the week after.
    let onSwipe: (Int) -> Void
    /// A dragged dinner (by id) dropped on a day; true when it moved.
    let onDrop: (UUID, Date) -> Bool

    @State private var dropTarget: Date?

    var body: some View {
        HStack(spacing: AppTheme.spacing4) {
            ForEach(Array(cells.enumerated()), id: \.element.id) { index, cell in
                dayButton(cell, index: index)
            }
        }
        // Simultaneous, so a tap still picks a day; only a clearly sideways swipe changes the week.
        .simultaneousGesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let width = value.translation.width
                    guard abs(width) > 60, abs(width) > abs(value.translation.height) * 1.5 else { return }
                    HapticManager.shared.light()
                    onSwipe(width < 0 ? 1 : -1)
                }
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Days this week")
        .accessibilityIdentifier("plan.strip")
    }

    private func dayButton(_ cell: PlanDay.Cell, index: Int) -> some View {
        let isSelected = Calendar.current.isDate(cell.date, inSameDayAs: selectedDate)
        return Button {
            HapticManager.shared.light()
            onSelect(cell.date)
        } label: {
            VStack(spacing: AppTheme.spacing4) {
                Text(cell.date.formatted(.dateTime.weekday(.narrow)))
                    .font(.caption.weight(.semibold))
                    .adaptiveSecondaryForeground()
                Text(cell.date.formatted(.dateTime.day()))
                    .font(.headline)
                    .foregroundStyle(cell.isToday ? AppTheme.onAccent : AppTheme.textColor())
                    .frame(minWidth: AppTheme.height34, minHeight: AppTheme.height34)
                    .background { if cell.isToday { Circle().fill(AppTheme.accentColor) } }
                    // Done: the date and dots dim, not the weekday letter (already secondary — dimming both read ~2.7:1).
                    .opacity(cell.isDone && !isSelected ? AppTheme.mediumEmphasisOpacity : 1)
                dots(cell.mealCount)
                    .opacity(cell.isDone && !isSelected ? AppTheme.mediumEmphasisOpacity : 1)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.vertical, AppTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: AppTheme.height44)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: AppTheme.cornerRadius14, style: .continuous)
                        .fill(AppTheme.subtleFill)
                }
            }
            .overlay {
                if isSelected || dropTarget == cell.date {
                    RoundedRectangle(cornerRadius: AppTheme.cornerRadius14, style: .continuous)
                        .strokeBorder(dropTarget == cell.date ? AppTheme.accentColor : AppTheme.subtleStroke,
                                      lineWidth: dropTarget == cell.date ? 2 : 1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dropDestination(for: String.self) { items, _ in
            guard !cell.isPast, let id = items.first.flatMap(UUID.init(uuidString:)) else { return false }
            return onDrop(id, cell.date)
        } isTargeted: { over in
            if over, !cell.isPast { dropTarget = cell.date } else if dropTarget == cell.date { dropTarget = nil }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PlanDay.cellLabel(cell, meals: mealTimes(cell.date)))
        .accessibilityHint("Shows this day's meals")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("plan.day.\(index)")
    }

    /// One dot per planned meal (at most four, one per meal time); an empty day keeps the row's height.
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
}
