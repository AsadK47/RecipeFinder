import SwiftUI

struct ShoppingQuickAddSheet: View {
    @Environment(\.shopping) private var shoppingManager
    /// The store the list behind is showing; nil for all.
    let store: String?

    var body: some View {
        QuickAddSheetView(
            isItemAdded: { ingredient in
                // The add check's key, which `addItem` merges by, so a ✓ here means a tap tops up that line.
                GroceriesMode.contains(ingredient, in: GroceriesMode.listedNames(shoppingManager.items, at: store))
            },
            onAdd: { ingredient in
                HapticManager.shared.added(shoppingManager.addItem(name: ingredient, at: store))
            }
        )
    }
}
