import SwiftUI

/// An active filter; the whole chip is the button that removes it, because its ✕ alone is far under 44 pt (SHIP_BAR F8).
struct FilterChip: View {
    let label: String
    let icon: String
    let onRemove: () -> Void

    var body: some View {
        Button(action: onRemove) {
            HStack(spacing: AppTheme.spacing6) {
                Image(systemName: icon)
                    .font(.caption2)
                Text(label)
                    .font(.caption)
                    .fontWeight(.semibold)
                Image(systemName: "xmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(AppTheme.adaptiveHighEmphasis)
            }
            .foregroundStyle(AppTheme.adaptiveEmphasis())
            .chipStyle(AppTheme.adaptiveFilterChip)
            .frame(minHeight: AppTheme.height44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint("Removes this filter")
    }
}
