import SwiftUI

/// "Serves 8 − +" on the facts line: the stepper changes this cook's servings (amounts scale), not the recipe's base.
struct RecipeServingsStepper: View {
    @Binding var recipe: RecipeModel

    var body: some View {
        HStack(spacing: AppTheme.spacing4) {
            Text(RecipeDetailCopy.serves(recipe.currentServings))
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .adaptiveForegroundColor()
                .lineLimit(1)
                .fixedSize()
                .accessibilityHidden(true)
            if let note = RecipeDetailCopy.scaleNote(current: recipe.currentServings, base: recipe.baseServings) {
                Text(note)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .adaptiveSecondaryForeground()
                    .fixedSize()
                    .accessibilityHidden(true)
            }

            stepButton(icon: "minus", label: "Decrease servings", isEnabled: recipe.currentServings > 1) {
                recipe.currentServings -= 1
            }
            stepButton(icon: "plus", label: "Increase servings", isEnabled: true) {
                recipe.currentServings += 1
            }
        }
        .accessibilityElement(children: .contain)
    }

    // Frosted, not filled: the page's one filled button is Cook (Screen rule 1). 36 pt to see, 44 pt to hit.
    private func stepButton(icon: String, label: String, isEnabled: Bool,
                            change: @escaping () -> Void) -> some View {
        Button {
            HapticManager.shared.light()
            withAnimation(.appSpring) { change() }
        } label: {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .adaptiveForegroundColor()
                .frame(width: AppTheme.height36, height: AppTheme.height36)
                .appCard(in: Circle())
                .frame(width: AppTheme.height44, height: AppTheme.height44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : AppTheme.glassLightOpacity)
        .accessibilityLabel(label)
        .accessibilityValue(RecipeDetailCopy.servesValue(current: recipe.currentServings, base: recipe.baseServings))
    }
}
