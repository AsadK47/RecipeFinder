import SwiftUI

struct KitchenQuickAddSheet: View {
    @Environment(\.kitchen) private var kitchenManager

    var body: some View {
        QuickAddSheetView(
            isItemAdded: { ingredient in
                kitchenManager.items.contains { $0.name.nameKey == ingredient.nameKey }
            },
            onAdd: { ingredient in
                kitchenManager.toggleItem(ingredient, category: nil)
                HapticManager.shared.success()
            }
        )
    }
}
