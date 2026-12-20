import SwiftUI

/// Empty state for the meal planner's selected-day detail; add-meal action delegated via closure.
struct SelectedDayEmptyStateView: View {
    let selectedDateString: String
    let shortDateString: String
    let onAddMeal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing16) {
            HStack {
                Text("Meals for")
                    .font(.system(size: AppTheme.fontSize20, weight: .bold))
                    .adaptiveForegroundColor()
                
                Spacer()
                
                Text(selectedDateString)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.adaptive(light: Color.black.opacity(AppTheme.subduedEmphasisOpacity), dark: Color.white.opacity(AppTheme.subduedEmphasisOpacity)))
            }
            .padding(.horizontal, AppTheme.spacing4)
            
            // EmptyStateView pads its top; the card pads the other three sides to match.
            EmptyStateView(
                icon: "calendar.badge.plus",
                title: "Add a meal for \(shortDateString)",
                message: nil,
                actionTitle: "Add meal",
                onAction: onAddMeal,
                actionVariant: .secondary
            )
            .padding([.horizontal, .bottom], AppTheme.spacing40)
            .appCard()
        }
    }
}
