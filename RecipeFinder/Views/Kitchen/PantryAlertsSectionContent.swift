import SwiftUI

/// At home's "Use soon" group: expired, going-off and low-stock items as a calm first group in the same list, with
/// the same header and rows as the aisles below (design pass 2026-11-28: was "Pantry Alerts", a warning icon, a count
/// and red/orange/yellow rows). Hidden when nothing needs using. Each item appears once.
struct PantryAlertsSectionContent: View {
    let manager: any KitchenInventoryManaging
    @Binding var collapsed: Set<String>

    static let title = "Use soon"

    private var expired: [KitchenInventoryModel] { manager.expiredItems() }
    private var expiringSoon: [KitchenInventoryModel] { manager.expiringSoonItems() }
    private var lowStockOnly: [KitchenInventoryModel] {
        manager.lowStockItems().filter { !$0.isExpired && !$0.isExpiringSoon }
    }
    private var hasItems: Bool { !expired.isEmpty || !expiringSoon.isEmpty || !lowStockOnly.isEmpty }

    var body: some View {
        if hasItems {
            Section {
                if !collapsed.contains(Self.title) {
                    // Status stays in words, in a neutral colour (Screen rule 7).
                    ForEach(expired + expiringSoon) { item in
                        row(item, status: item.expiryStatusText)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                deleteButton(item)
                            }
                    }
                    ForEach(lowStockOnly) { item in
                        row(item, status: "Low stock")
                    }
                }
            } header: {
                GroceryCategoryHeader(category: Self.title, count: "", collapsed: $collapsed, systemImage: "clock")
            }
            .listRowInsets(EdgeInsets(top: 2, leading: 16, bottom: 2, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
        }
    }

    /// `KitchenItemRow`'s look: name on the left, the value on the right, one elevated card.
    private func row(_ item: KitchenInventoryModel, status: String) -> some View {
        HStack(spacing: AppTheme.spacing12) {
            Text(item.name)
                .font(.subheadline)
                .fontWeight(.semibold)
                .adaptiveForegroundColor()
                .lineLimit(1)
            Spacer(minLength: 0)
            Text(status)
                .font(.subheadline)
                .adaptiveSecondaryForeground()
                .lineLimit(1)
        }
        // KitchenItemRow's ⋯ is 36 pt tall, so its rows are; match it.
        .frame(minHeight: 36)
        .padding(.horizontal, AppTheme.spacing12)
        .padding(.vertical, AppTheme.spacing10)
        .appCard(elevated: true)
    }

    private func deleteButton(_ item: KitchenInventoryModel) -> some View {
        Button(role: .destructive) {
            withAnimation(.appSnappy) {
                manager.removeInventoryItem(item)
            }
        } label: {
            Label("Remove", systemImage: "trash")
        }
        .tint(AppTheme.error)
    }
}
