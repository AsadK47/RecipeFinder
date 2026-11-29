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

#Preview {
    FoodPreferencesFilterChip(summary: "Without: nuts, dairy", onShowEverything: {})
        .padding()
}
