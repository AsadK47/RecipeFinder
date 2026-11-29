import SwiftUI

/// A free night ahead in Plan's week: "Add dinner" with its +, one tap to the recipe picker. A missed night isn't a
/// tile at all — just its quiet date (`WeekDinnersView`, Screen rule 5).
struct WeekDinnerEmptyTile: View {
    let night: WeekDinners.Night
    let spokenDay: String
    let onPlan: (Date) -> Void

    var body: some View {
        Button {
            HapticManager.shared.light()
            onPlan(night.date)
        } label: {
            HStack(spacing: AppTheme.spacing12) {
                Text("Add dinner")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.adaptiveSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .adaptiveForegroundColor()
                    .frame(width: AppTheme.height44, height: AppTheme.height44)
                    .appCard(in: Circle())
            }
            .frame(maxWidth: .infinity, minHeight: AppTheme.height56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(spokenDay), no dinner planned")
        .accessibilityHint("Plans dinner for this night")
        .accessibilityAddTraits(.isButton)
    }
}
