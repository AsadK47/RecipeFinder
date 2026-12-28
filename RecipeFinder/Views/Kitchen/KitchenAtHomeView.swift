import SwiftUI

/// Groceries' *At home* side: what's in the kitchen, by category. It powers Tonight's
/// kitchen picks, Use it up and Discover's "Uses what you have", so it sits one tap from the shopping list rather than behind a menu.
struct KitchenAtHomeView: View {
    /// Start of today, from Groceries: a new day redraws the use-by labels.
    let today: Date
    @Binding var collapsed: Set<String>
    let onAddIngredient: () -> Void

    @Environment(\.kitchen) private var manager
    @State private var editingUseBy: UseByRequest?

    private var hasAlerts: Bool {
        !manager.expiredItems().isEmpty || !manager.expiringSoonItems().isEmpty || !manager.lowStockItems().isEmpty
    }

    var body: some View {
        // Use-by items show only as alerts (expired, going off, low); those still count, or Today's "Use it up" link
        // would land on "Your kitchen is empty" above the very items it's about.
        if manager.items.isEmpty && !hasAlerts {
            ScrollView {
                EmptyStateView(
                    icon: "refrigerator",
                    title: "Your kitchen is empty",
                    message: "Add what you have at home to find recipes that fit it.",
                    actionTitle: "Add ingredient",
                    onAction: onAddIngredient
                )
            }
            .accessibilityIdentifier("groceries.atHome")
        } else {
            List {
                KitchenSectionsView(today: today, collapsedCategories: $collapsed, editingUseBy: $editingUseBy)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color.clear)
            .environment(\.defaultMinListHeaderHeight, 0)
            .accessibilityIdentifier("groceries.atHome")
            .sheet(item: $editingUseBy) { UseBySheet(request: $0) }
        }
    }
}
