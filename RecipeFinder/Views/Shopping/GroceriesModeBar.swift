import SwiftUI

/// Groceries' row under the header: the To buy | At home switch, the Shop pill and the side's ⋯ menu.
struct GroceriesModeBar<MenuContent: View>: View {
    @Binding var mode: GroceriesMode
    let offersShopMode: Bool
    let shopVariant: PrimaryButton.Variant
    let onShop: () -> Void
    @ViewBuilder let menu: () -> MenuContent

    var body: some View {
        HStack(spacing: AppTheme.spacing8) {
            Picker("Show", selection: $mode) {
                ForEach(GroceriesMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("groceries.mode")
            if offersShopMode {
                PrimaryButton("Shop", systemImage: "cart", fillHeight: true, size: .compact,
                              variant: shopVariant, action: onShop)
                    .fixedSize(horizontal: true, vertical: false)
                    .accessibilityHint("Big rows to tick, in the order you usually shop; the screen stays on")
                    .accessibilityIdentifier("groceries.shopMode")
            }
            // The side's actions end its own row, not the title row (owner 2026-12-03).
            CircleMenuButton(accessibilityLabel: "More options", content: menu)
                .accessibilityIdentifier("groceries.more")
        }
        // Rows share the segmented control's height, so the pill matches it whatever the system draws.
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, AppTheme.cardHorizontalPadding)
        .padding(.bottom, AppTheme.spacing8)
    }
}
