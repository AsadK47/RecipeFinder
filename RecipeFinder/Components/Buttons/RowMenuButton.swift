import SwiftUI

/// A list row's trailing ⋯ menu: the glyph is drawn 18 × 36 so rows keep their height, the tap target is 44 × 44
/// (Screen rule 2, SHIP_BAR F4) and VoiceOver reads it as "More for <item>". Negative padding lets the hit area
/// reach into the row's spacing and edge padding, so the row keeps its height and the name gives up 14 pt, not 26.
struct RowMenuButton<MenuContent: View>: View {
    /// Spoken and found by UI tests, e.g. "More for Lemons".
    let accessibilityLabel: String
    /// false for a row that already leaves the ⋯ its full 44 pt (Pantry alerts' edge-to-edge row buttons).
    var bleedsIntoPadding = true
    @ViewBuilder let content: () -> MenuContent

    var body: some View {
        Menu {
            content()
        } label: {
            Image(systemName: "ellipsis")
                .font(.caption)
                .adaptiveSecondaryForeground()
                .frame(width: 18, height: 36)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        // 44 − 2 × 4 = 36 tall in layout (the glyph's height); 44 − 4 − 8 = 32 wide. Only 4 pt into the 12 pt gap
        // before it: Groceries' In kitchen tag already reaches 8 pt into that gap.
        .padding(.vertical, bleedsIntoPadding ? -AppTheme.spacing4 : 0)
        .padding(.leading, bleedsIntoPadding ? -AppTheme.spacing4 : 0)
        .padding(.trailing, bleedsIntoPadding ? -AppTheme.spacing8 : 0)
    }
}

#Preview {
    HStack {
        Text("Lemons")
        Spacer()
        RowMenuButton(accessibilityLabel: "More for Lemons") {
            Button("Remove", role: .destructive) {}
        }
    }
    .padding()
}
