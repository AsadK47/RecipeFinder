import SwiftUI

/// The one skippable "Tailor your suggestions" card on the first Discover visit (vision reset: never asked at launch,
/// asked once after the food is on screen). "Not now" is remembered (`FoodPreferencesManaging.dismissSuggestionCard`);
/// the card also stops showing once anything is chosen. Show it while `offersSuggestionCard` is true.
struct FoodPreferencesCard: View {
    @Environment(\.foodPreferences) private var foodPreferences
    /// Opens `FoodPreferencesView`.
    let onTailor: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing12) {
            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                Text("Tailor your suggestions")
                    .font(.headline)
                    .adaptiveForegroundColor()
                Text("Tell us how you eat and what to skip, and Discover follows. Stays on your iPhone.")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: AppTheme.spacing12) {
                PrimaryButton("Tailor suggestions", size: .regular, action: onTailor)
                    .accessibilityIdentifier("foodPreferences.card.tailor")
                PrimaryButton("Not now", size: .regular, variant: .secondary) {
                    withAnimation { foodPreferences.dismissSuggestionCard() }
                }
                .accessibilityIdentifier("foodPreferences.card.dismiss")
            }
        }
        .padding(AppTheme.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foodPreferences.card")
    }
}

#Preview {
    FoodPreferencesCard(onTailor: {})
        .padding()
}
