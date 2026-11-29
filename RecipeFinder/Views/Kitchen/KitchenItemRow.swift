import SwiftUI

/// Single kitchen inventory row: quantity steppers plus a menu to recategorise or remove; tap the name to set its
/// use-by date, shown under the name ("Use in about 5 days" until the cook sets one).
struct KitchenItemRow: View {
    let item: KitchenItem
    /// `UseByDate.rowLabel`, worked out by the list; nil = no date to show.
    var useByLabel: String?
    let onEditUseBy: () -> Void

    private var allCategoryChoices: [String] {
        let merged = Array(CategoryClassifier.knownCategories.union([item.category]))
        return merged.sorted { lhs, rhs in
            let lhsIndex = CategoryClassifier.categoryOrder.firstIndex(of: lhs)
            let rhsIndex = CategoryClassifier.categoryOrder.firstIndex(of: rhs)
            switch (lhsIndex, rhsIndex) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
            }
        }
    }

    private var quantityText: String {
        let value = item.quantity
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(format: "%.1f", value)
    }

    var body: some View {
        HStack(spacing: AppTheme.spacing12) {
            // A tap, not a Button, so the name stays text to VoiceOver and UI tests; the action and ⋯ › Use-by date
            // reach the same sheet. 36 pt to see, 44 pt to hit (Screen rule 2).
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .adaptiveForegroundColor()
                    .lineLimit(1)
                if let useByLabel {
                    Text(useByLabel)
                        .font(.caption)
                        .adaptiveSecondaryForeground()
                        .lineLimit(1)
                        .accessibilityIdentifier("kitchen.row.useBy")
                }
            }
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .contentShape(Rectangle().inset(by: -AppTheme.spacing4))
            .onTapGesture(perform: onEditUseBy)
            .accessibilityAction(named: "Use-by date", onEditUseBy)

            HStack(spacing: AppTheme.spacing8) {
                Button(
                    action: {
                        withAnimation(.appSnappy) {
                            KitchenInventoryManager.shared.updateQuantity(for: item, delta: -1)
                        }
                    },
                    label: {
                        Image(systemName: "minus")
                            .font(.system(size: AppTheme.fontSize12, weight: .bold))
                            .adaptiveForegroundColor()
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(.ultraThinMaterial))
                    }
                )
                .buttonStyle(.plain)
                .disabled(item.quantity <= 1)

                Text(quantityText)
                    .font(.subheadline.monospacedDigit())
                    .fontWeight(.semibold)
                    .adaptiveForegroundColor()
                    .frame(minWidth: 24)

                Button(
                    action: {
                        withAnimation(.appSnappy) {
                            KitchenInventoryManager.shared.updateQuantity(for: item, delta: 1)
                        }
                    },
                    label: {
                        Image(systemName: "plus")
                            .font(.system(size: AppTheme.fontSize12, weight: .bold))
                            .adaptiveForegroundColor()
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(.ultraThinMaterial))
                    }
                )
                .buttonStyle(.plain)
                .disabled(item.quantity >= 99)
            }

            Menu {
                Menu("Change Category") {
                    ForEach(allCategoryChoices, id: \.self) { category in
                        Button(action: {
                            withAnimation(.appSnappy) {
                                KitchenInventoryManager.shared.updateCategory(for: item, category: category)
                            }
                        }) {
                            if category == item.category {
                                Label(category, systemImage: "checkmark")
                            } else {
                                Label(category, systemImage: CategoryClassifier.categoryIcon(for: category))
                            }
                        }
                    }
                }

                Button(action: onEditUseBy) {
                    Label("Use-by date", systemImage: "calendar")
                }

                Divider()

                Button(role: .destructive, action: {
                    withAnimation(.appSnappy) {
                        KitchenInventoryManager.shared.removeItem(item)
                    }
                }) {
                    Label("Remove", systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.caption)
                    .adaptiveSecondaryForeground()
                    .frame(width: 18, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, AppTheme.spacing12)
        .padding(.vertical, AppTheme.spacing10)
        .appCard(elevated: true)
    }
}
