import SwiftUI

struct ShoppingQuickAddSheet: View {
    @Environment(\.shopping) private var shoppingManager

    var body: some View {
        QuickAddSheetView(
            isItemAdded: { ingredient in
                // The add check's key, which `addItem` merges by, so a ✓ here means a tap tops up that line.
                GroceriesMode.contains(ingredient, in: shoppingManager.items.map { $0.name })
            },
            onAdd: { ingredient in
                shoppingManager.addItem(name: ingredient)
                HapticManager.shared.success()
            }
        )
    }
}
