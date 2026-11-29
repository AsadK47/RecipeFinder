import SwiftUI

/// The one skippable "Tailor your suggestions" card on the first Discover visit (vision reset: never asked at launch,
/// asked once after the food is on screen). Shown on the first Discover visit only (`markSuggestionCardSeen` on
/// appear); "Not now" is remembered (`FoodPreferencesManaging.dismissSuggestionCard`);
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
                Text("Choose how you eat and what to skip, and Discover follows. Stays on your device.")
                    .font(.subheadline)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
            }
            // Secondary, not filled: Discover's one filled button belongs to the screen (Screen rule 1).
            HStack(spacing: AppTheme.spacing12) {
                PrimaryButton("Tailor suggestions", size: .regular, variant: .secondary, action: onTailor)
                    .accessibilityIdentifier("foodPreferences.card.tailor")
                Button("Not now") {
                    withAnimation { foodPreferences.dismissSuggestionCard() }
                }
                .font(.subheadline.weight(.semibold))
                .adaptiveForegroundColor(opacity: AppTheme.subduedEmphasisOpacity)
                .frame(minWidth: AppTheme.height44, minHeight: AppTheme.height44)
                .contentShape(Rectangle())
                .accessibilityIdentifier("foodPreferences.card.dismiss")
            }
        }
        .padding(AppTheme.spacing16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("foodPreferences.card")
        .onAppear { foodPreferences.markSuggestionCardSeen() }
    }
}

#Preview {
    FoodPreferencesCard(onTailor: {})
        .padding()
}
