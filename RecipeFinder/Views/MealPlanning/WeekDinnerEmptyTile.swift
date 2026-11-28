import SwiftUI

/// A night ahead in Plan with no dinner: a tap plans one. A missed night isn't drawn at all (`PlanWeek.shown`,
/// Screen rule 5) — it used to be a dimmed "No dinner planned" tile, six of them on a Saturday.
struct WeekDinnerEmptyTile: View {
    let night: WeekDinners.Night
    let spokenDay: String
    let photoHeight: CGFloat
    let onPlan: (Date) -> Void

    var body: some View {
        Button {
            HapticManager.shared.light()
            onPlan(night.date)
        } label: {
            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                ZStack {
                    RoundedRectangle(cornerRadius: AppTheme.cornerRadius12)
                        .strokeBorder(AppTheme.subtleStroke, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    Image(systemName: "plus")
                        .font(.title2.weight(.semibold))
                        .adaptiveSecondaryForeground()
                }
                .frame(height: photoHeight)
                Text("Plan dinner")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.adaptiveSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spokenDay), no dinner planned")
        .accessibilityHint("Plans dinner for this night")
        .accessibilityAddTraits(.isButton)
    }
}
