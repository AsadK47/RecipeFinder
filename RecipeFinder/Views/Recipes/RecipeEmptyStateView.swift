import SwiftUI

// Empty state for no search/filter matches. Search alone gets a Clear Search button; with filters on, the chip bar's
// Clear All right above it is the way out.
struct RecipeEmptyStateView: View {
    /// From `RecipeFilterCriteria.clearActionTitle`; nil hides the button.
    let clearActionTitle: String?
    /// From `RecipeFilterCriteria.emptyStateMessage`.
    let message: String
    /// ✕ clears a search; "Show all" reveals hidden recipes, so it passes an eye instead (✕ there read as dismiss).
    var clearActionIcon = "xmark.circle.fill"
    let onClearFilters: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: AppTheme.spacing24) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: AppTheme.fontSize60))
                    .adaptiveForegroundColor(opacity: AppTheme.lowEmphasisOpacity)
                
                Text("No Recipes Found")
                    .font(.title2)
                    .fontWeight(.bold)
                    .adaptiveForegroundColor()
                
                Text(message)
                    .font(.subheadline)
                    .adaptiveForegroundColor(opacity: AppTheme.subduedEmphasisOpacity)
                
                if let clearActionTitle {
                    PrimaryButton(clearActionTitle, systemImage: clearActionIcon, variant: .secondary, action: onClearFilters)
                }
            }
            .padding(.top, AppTheme.spacing40)
        }
    }
}
