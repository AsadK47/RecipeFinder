import SwiftUI

/// Above the Discover feed while food preferences narrow it: what's left out ("Without: nuts, dairy · 12 hidden ›"),
/// which opens the hidden recipes (owner #30), a ✕ that shows everything this time, and the reminder that a recipe's
/// list isn't a safety promise.
struct FoodPreferencesFilterChip: View {
    /// `FoodPreferences.summary`.
    let summary: String
    /// `HiddenSuggestions.countLabel` / `spokenCountLabel`; nil when nothing is hidden (the chip then opens nothing).
    var hiddenLabel: String?
    var spokenHiddenLabel: String?
    var onShowHidden: () -> Void = {}
    let onShowEverything: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.spacing4) {
            HStack(spacing: AppTheme.spacing4) {
                if hiddenLabel != nil {
                    Button {
                        HapticManager.shared.selection()
                        onShowHidden()
                    } label: {
                        chipLabel
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(spokenSummary)
                    .accessibilityHint("Lists the recipes your food preferences leave out")
                    .accessibilityIdentifier("foodPreferences.chip")
                } else {
                    chipLabel
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(spokenSummary)
                        .accessibilityIdentifier("foodPreferences.chip")
                }
                Button {
                    HapticManager.shared.selection()
                    onShowEverything()
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(AppTheme.adaptiveEmphasis())
                        .frame(width: AppTheme.iconSize28, height: AppTheme.iconSize28)
                        .background(Circle().fill(AppTheme.adaptiveFilterChip))
                        .frame(width: AppTheme.height44, height: AppTheme.height44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show everything")
                .accessibilityHint("Shows every recipe this time; your food preferences stay saved")
                .accessibilityIdentifier("foodPreferences.showEverything")
            }

            Text("Always check labels.")
                .font(.caption)
                .adaptiveSecondaryForeground()
                .accessibilityIdentifier("foodPreferences.checkLabels")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var spokenSummary: String {
        ["Suggestions \(summary.lowercased())", spokenHiddenLabel].compactMap { $0 }.joined(separator: ", ")
    }

    private var chipLabel: some View {
        HStack(spacing: AppTheme.spacing6) {
            Text(summary)
                .font(.subheadline)
                .fontWeight(.semibold)
                .lineLimit(1)
            if let hiddenLabel {
                // The count never truncates; the summary gives way first.
                Text("· \(hiddenLabel)")
                    .font(.subheadline)
                    .lineLimit(1)
                    .fixedSize()
                    .layoutPriority(1)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .accessibilityHidden(true)
            }
        }
        .foregroundStyle(AppTheme.adaptiveEmphasis())
        .chipStyle(AppTheme.adaptiveFilterChip)
        .frame(minHeight: AppTheme.height44)
        .contentShape(Rectangle())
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
    FoodPreferencesFilterChip(
        summary: "Without: nuts, dairy", hiddenLabel: "12 hidden", spokenHiddenLabel: "12 recipes hidden",
        onShowEverything: {}
    )
        .padding()
}
