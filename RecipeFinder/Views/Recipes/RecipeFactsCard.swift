import SwiftUI

/// One neutral line under the recipe's actions: "10 + 50 min · Serves 8 − +". The times open Details to edit; the
/// stepper scales this cook. Difficulty and category are edited in Details; the cuisine has its chip under the title.
struct RecipeFactsCard: View {
    @Binding var recipe: RecipeModel
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: AppTheme.spacing8) {
            timesButton
            Spacer(minLength: AppTheme.spacing4)
            RecipeServingsStepper(recipe: $recipe)
        }
        .padding(.leading, AppTheme.spacing16)
        .padding(.trailing, AppTheme.spacing8)
        .padding(.vertical, AppTheme.spacing4)
        .appCard(elevated: true)
    }

    private var timesButton: some View {
        let prep = TimeExtractor.extractMinutes(from: recipe.prepTime)
        let cook = TimeExtractor.extractMinutes(from: recipe.cookingTime)
        let line = RecipeDetailCopy.timesLine(prepMinutes: prep, cookMinutes: cook)
        return Button(action: onEdit) {
            HStack(spacing: AppTheme.spacing6) {
                Image(systemName: "clock")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .accessibilityHidden(true)
                Text(line ?? "Add time")
                    .font(.subheadline.weight(.semibold))
                    .adaptiveForegroundColor()
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
            }
            .frame(minHeight: AppTheme.height44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(RecipeDetailCopy.timesAccessibilityLabel(prepMinutes: prep, cookMinutes: cook))
        .accessibilityHint("Edit times, difficulty, category and cuisine")
        .accessibilityIdentifier("recipe.card.time")
    }
}
