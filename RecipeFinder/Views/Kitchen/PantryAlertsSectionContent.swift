import SwiftUI

/// At home's "Use soon" group: what's due within a few days or past its use-by (estimated or set, `UseByDate.rows`),
/// soonest first, then low-stock items, as a calm first group with the same header and rows as the aisles below
/// (design pass 2026-11-28). Past the date a row asks "still good?" instead of a standing "Expired". Tap a row to change
/// its date. Hidden when nothing needs using. Each item appears once. Remove is on each row's ⋯ as well as the swipe (F4).
struct PantryAlertsSectionContent: View {
    let manager: any KitchenInventoryManaging
    @Binding var collapsed: Set<String>
    let onEdit: (UseByRequest) -> Void

    static let title = "Use soon"

    private var rows: [UseByRow] {
        UseByDate.rows(items: manager.items, inventory: manager.inventoryItems, now: Date())
    }

    var body: some View {
        let rows = self.rows
        let shown = Set(rows.map(\.name.nameKey))
        let lowStockOnly = manager.lowStockItems().filter { !shown.contains($0.name.nameKey) }
        if !rows.isEmpty || !lowStockOnly.isEmpty {
            Section {
                if !collapsed.contains(Self.title) {
                    // Status stays in words, in a neutral colour (Screen rule 7).
                    ForEach(rows) { row in
                        useByRow(row)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                deleteButton { remove(row) }
                            }
                    }
                    ForEach(lowStockOnly) { item in
                        card(name: item.name, status: "Low stock", onRemove: { manager.removeInventoryItem(item) })
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                deleteButton { manager.removeInventoryItem(item) }
                            }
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

    @ViewBuilder
    private func useByRow(_ row: UseByRow) -> some View {
        if row.isPast {
            VStack(alignment: .leading, spacing: AppTheme.spacing8) {
                Button { onEdit(UseByRequest(row: row)) } label: {
                    VStack(alignment: .leading, spacing: AppTheme.spacing4) {
                        name(row.name)
                        Text(row.label)
                            .font(.subheadline)
                            .adaptiveSecondaryForeground()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("useBy.row")
                // Three equal answers, none destructive-primary (Screen rules 1, 2).
                HStack(spacing: AppTheme.spacing8) {
                    ForEach(UseByDate.PastAnswer.allCases, id: \.self) { answer in
                        PrimaryButton(answer.title, fillWidth: true, size: .compact, variant: .secondary) {
                            withAnimation(.appSnappy) { manager.answer(answer, for: row) }
                        }
                        .accessibilityIdentifier("useBy.answer.\(answer.title)")
                    }
                }
            }
            .padding(.horizontal, AppTheme.spacing12)
            .padding(.vertical, AppTheme.spacing10)
            .appCard(elevated: true)
        } else {
            card(name: row.name, status: row.label, onEdit: { onEdit(UseByRequest(row: row)) }, onRemove: { remove(row) })
        }
    }

    private func name(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .fontWeight(.semibold)
            .adaptiveForegroundColor()
            .lineLimit(1)
    }

    /// `KitchenItemRow`'s look: name on the left, the value on the right, then a ⋯ menu (Use-by date, Remove) so
    /// removing isn't swipe-only (SHIP_BAR F4), one elevated card. `onEdit` nil = the row has no use-by to change.
    private func card(name text: String, status: String, onEdit: (() -> Void)? = nil,
                      onRemove: @escaping () -> Void) -> some View {
        // Padding inside the row's button and a 44 pt ⋯, so the whole card takes the tap (Screen rule 2).
        HStack(spacing: 0) {
            if let onEdit {
                Button(action: onEdit) { summary(name: text, status: status) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("useBy.row")
                    .accessibilityHint("Changes the use-by date")
            } else {
                summary(name: text, status: status)
            }
            Menu {
                if let onEdit {
                    Button(action: onEdit) { Label("Use-by date", systemImage: "calendar") }
                    Divider()
                }
                Button(role: .destructive) {
                    withAnimation(.appSnappy) { onRemove() }
                } label: {
                    Label("Remove", systemImage: "trash")
                }
            } label: {
                // KitchenItemRow's ⋯: 18 × 36 to see, 44 × 44 to hit.
                Image(systemName: "ellipsis")
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .frame(width: 18, height: 36)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More for \(text)")
        }
        .appCard(elevated: true)
    }

    private func summary(name text: String, status: String) -> some View {
        HStack(spacing: AppTheme.spacing12) {
            name(text)
            Spacer(minLength: 0)
            Text(status)
                .font(.subheadline)
                .adaptiveSecondaryForeground()
                .lineLimit(1)
        }
        // KitchenItemRow's ⋯ is 36 pt tall, so its rows are; match it.
        .frame(minHeight: 36)
        .padding(.leading, AppTheme.spacing12)
        .padding(.trailing, AppTheme.spacing4)
        .padding(.vertical, AppTheme.spacing10)
        .contentShape(Rectangle())
    }

    private func remove(_ row: UseByRow) {
        switch row.subject {
        case .atHome(let item): manager.removeItem(item)
        case .tracked(let item): manager.removeInventoryItem(item)
        }
    }

    private func deleteButton(_ action: @escaping () -> Void) -> some View {
        Button(role: .destructive) {
            withAnimation(.appSnappy) { action() }
        } label: {
            Label("Remove", systemImage: "trash")
        }
        .tint(AppTheme.error)
    }
}
