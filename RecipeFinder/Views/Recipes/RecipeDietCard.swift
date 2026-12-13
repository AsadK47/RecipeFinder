import SwiftUI

/// The recipe page's food line (owner #27): "Contains: milk, egg" from the ingredients, and a warning first when the
/// recipe clashes with the cook's food preferences ("Has milk – you avoid this"). Hidden when neither applies.
struct RecipeDietCard: View {
    @Environment(\.foodPreferences) private var foodPreferences
    let recipe: RecipeModel

    var body: some View {
        // Matcher lines are memoized, so this re-reads cached words when the recipe or preferences change.
        let notice = RecipeDietNotice(recipe: recipe, preferences: foodPreferences.preferences)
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
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("recipe.diet.warning")
                }
                if let line = notice.containsLine {
                    Text(line)
                        .font(.subheadline)
                        .adaptiveForegroundColor()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("recipe.diet.contains")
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
