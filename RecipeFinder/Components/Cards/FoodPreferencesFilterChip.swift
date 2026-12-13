import SwiftUI

/// Above the Discover feed while food preferences narrow it: what's left out ("Without: nuts, dairy") and a ✕ that
/// shows everything this time, with the reminder that a recipe's list isn't a safety promise.
struct FoodPreferencesFilterChip: View {
    /// `FoodPreferences.summary`.
    let summary: String
    let onShowEverything: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing4) {
            Button {
                HapticManager.shared.selection()
                onShowEverything()
            } label: {
                HStack(spacing: AppTheme.spacing6) {
                    Text(summary)
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(AppTheme.adaptiveEmphasis())
                .chipStyle(AppTheme.adaptiveFilterChip)
                .frame(minHeight: AppTheme.height44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Suggestions \(summary.lowercased())")
            .accessibilityHint("Shows every recipe this time")
            .accessibilityIdentifier("foodPreferences.chip")

            Text("Always check labels.")
                .font(.caption)
                .adaptiveSecondaryForeground()
                .accessibilityIdentifier("foodPreferences.checkLabels")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Recipes filter sheet's Fits you switch (owner #28), with what it leaves out and the labels reminder.
struct FitsYouToggleRow: View {
    /// `FoodPreferences.summary`.
    let summary: String
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                Text("Fits you")
                    .font(.headline)
                    .adaptiveForegroundColor()
                Text("\(summary). Always check labels.")
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(AppTheme.accentColor)
        .accessibilityIdentifier("filters.fitsYou")
    }
}

#Preview {
    FoodPreferencesFilterChip(summary: "Without: nuts, dairy", onShowEverything: {})
        .padding()
}
