import SwiftUI

/// The recipe page's food card (owner #27): a warning first when the recipe clashes with the cook's food preferences
/// ("Has milk – you avoid this"), then "Contains: milk, egg" from the ingredients, then "Always check labels." Hidden
/// only when no allergen was found and the cook has nothing to check against.
struct RecipeDietCard: View {
    /// Built by `RecipeDetailView` when the recipe or preferences change, not in `body`.
    let notice: RecipeDietNotice

    var body: some View {
        if !notice.isEmpty {
            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                if let warning = notice.warning {
                    HStack(alignment: .firstTextBaseline, spacing: AppTheme.spacing8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(AppTheme.warning)
                            .accessibilityHidden(true)
                        Text(warning)
                            .font(.subheadline.weight(.semibold))
                            .adaptiveForegroundColor()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Warning: \(warning)")
                    .accessibilityIdentifier("recipe.diet.warning")
                }
                if let line = notice.containsLine {
                    Text(line)
                        .font(.subheadline)
                        .adaptiveForegroundColor()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recipe.diet.contains")
                }
                if let line = notice.noneSpottedLine {
                    Text(line)
                        .font(.subheadline)
                        .adaptiveForegroundColor()
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("Read from the ingredients. Always check labels.")
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(AppTheme.spacing16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appCard(elevated: true)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recipe.diet")
        }
    }
}
