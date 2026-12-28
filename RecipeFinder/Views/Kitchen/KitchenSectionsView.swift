import SwiftUI

/// Kitchen inventory as bare `List` `Section`s (no own `List`/title) so Groceries can host it in one scroll below the shopping sections; collapse state driven by parent.
struct KitchenSectionsView: View {
    let today: Date
    @Binding var collapsedCategories: Set<String>
    @Binding var editingUseBy: UseByRequest?

    @Environment(\.kitchen) private var manager

    var body: some View {
        // The header field adds (design pass 2026-11-28: "Add More" and the "N ingredients" row repeated it).
        PantryAlertsSectionContent(today: today, manager: manager, collapsed: $collapsedCategories) { editingUseBy = $0 }

        // One pass for every row's label, not a scan of the inventory per row.
        let useByLabels = UseByDate.rowLabels(items: manager.items, inventory: manager.inventoryItems, now: today)
        ForEach(manager.groupedItems(), id: \.category) { group in
            Section {
                if !collapsedCategories.contains(group.category) {
                    ForEach(group.items) { item in
                        KitchenItemRow(
                            item: item,
                            useByLabel: useByLabels[item.id]
                        ) {
                            editingUseBy = UseByRequest(
                                subject: .atHome(item.id), name: item.name,
                                current: UseByDate.useBy(for: item, inventory: manager.inventoryItems)
                            )
                        }
                            .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 16))
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    withAnimation(.appSnappy) {
                                        manager.removeItem(item)
                                    }
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                                .tint(AppTheme.error)
                            }
                    }
                }
            } header: {
                GroceryCategoryHeader(
                    category: group.category, count: "(\(group.items.count))", collapsed: $collapsedCategories,
                    spokenCount: "\(group.items.count) item\(group.items.count == 1 ? "" : "s")"
                )
            }
        }
    }
}
