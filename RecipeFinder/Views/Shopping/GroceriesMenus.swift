import SwiftUI

/// To buy's ⋯ menu.
struct ToBuyMenu: View {
    let offersQuickAdd: Bool
    let isAllCollapsed: Bool
    let onQuickAdd: () -> Void
    let onStores: () -> Void
    let onShare: () -> Void
    let onToggleCollapseAll: () -> Void
    let onClear: () -> Void

    var body: some View {
        if offersQuickAdd {
            Button(action: onQuickAdd) { Label("Quick add", systemImage: "plus.circle") }
        }
        Button(action: onStores) { Label("Stores", systemImage: "storefront") }
        Button(action: onShare) { Label("Share Groceries", systemImage: "square.and.arrow.up") }
        Button(action: onToggleCollapseAll) {
            Label(isAllCollapsed ? "Expand All" : "Collapse All",
                  systemImage: isAllCollapsed ? "chevron.down" : "chevron.up")
        }
        Button(role: .destructive, action: onClear) { Label("Clear groceries", systemImage: "trash") }
    }
}

/// At home's ⋯ menu.
struct AtHomeMenu: View {
    let hasItems: Bool
    let onAddIngredient: () -> Void
    let onQuickAdd: () -> Void
    let onClear: () -> Void

    var body: some View {
        // Not a duplicate of the header field: the sheet browses foods by category.
        Button(action: onAddIngredient) { Label("Add ingredient", systemImage: "plus.circle") }
        Button(action: onQuickAdd) { Label("Quick add", systemImage: "bolt") }
        if hasItems {
            Divider()
            Button(role: .destructive, action: onClear) { Label("Clear kitchen", systemImage: "trash") }
        }
    }
}
