import SwiftUI

struct KitchenQuickAddSheet: View {
    @Environment(\.kitchen) private var kitchenManager

    var body: some View {
        QuickAddSheetView(
            isItemAdded: { ingredient in
                // `toggleItem`'s key, so a ✓ here means a tap takes that line out.
                kitchenManager.hasItem(ingredient)
            },
            onAdd: { ingredient in
                kitchenManager.toggleItem(ingredient, category: nil)
                HapticManager.shared.success()
            }
        )
    }
}
